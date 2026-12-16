package Plugins::RaopBridgeExtras::Plugin;
use strict;
use warnings;
use base qw(Slim::Plugin::Base);
use Slim::Utils::Prefs;
use Slim::Utils::Log;
use Slim::Utils::PluginManager;
use Slim::Control::Request;
use Slim::Player::Source;
use Slim::Utils::Timers;
use Time::HiRes ();
use Plugins::RaopBridgeExtras::ResumeSeekRecovery;

my $prefs = preferences('plugin.raopbridgeextras');
my $log = Slim::Utils::Log->addLogCategory({
    category => 'plugin.raopbridgeextras', defaultLevel => 'WARN',
    description => 'AirPlay Bridge Extras',
});
my $recovery = Plugins::RaopBridgeExtras::ResumeSeekRecovery->new;
my %pending;
my $subscribed;

sub initPlugin {
    my $class = shift;
    $class->SUPER::initPlugin(@_);
    if (!$::noweb) {
        require Plugins::RaopBridgeExtras::Settings;
        Plugins::RaopBridgeExtras::Settings->new;
    }
}

sub postinitPlugin {
    return if $subscribed;
    unless (Slim::Utils::PluginManager->isEnabled('Plugins::RaopBridge::Plugin')) {
        $log->info('RaopBridge unavailable; recovery inactive');
        return;
    }
    Slim::Control::Request::subscribe(\&resumeSeekRecovery, [['pause', 'stop']]);
    $subscribed = 1;
    $log->info('Resume seek recovery listener registered');
}

sub isRaopPlayer {
    my ($client) = @_;
    return $client && ($client->modelName || '') =~ /RaopBridge/ ? 1 : 0;
}

sub enabled {
    my ($client) = @_;
    return isRaopPlayer($client) && $prefs->client($client)->get('resume_seek_recovery') ? 1 : 0;
}

sub source {
    my ($client) = @_;
    my $song = $client->playingSong || return;
    my $track = $song->currentTrack || return;
    return ($track->url, $song->canSeek ? 1 : 0);
}

sub _cancel {
    my ($id) = @_;
    my $job = delete $pending{$id} || return;
    Slim::Utils::Timers::killTimers($job, \&_rebuild);
    Slim::Utils::Timers::killTimers($job, \&_restore_volume);
    Slim::Utils::Timers::killTimers($job, \&_checkpoint);
}

sub _still_valid {
    my ($job) = @_;
    my $client = $job->{client};
    return unless $subscribed && $pending{$client->id} && $pending{$client->id} == $job;
    return unless enabled($client) && Slim::Player::Source::playmode($client) eq 'play';
    my ($url, $seekable) = source($client);
    return $seekable && $recovery->same_source($job->{source}, $url);
}

sub resumeSeekRecovery {
    my ($request) = @_;
    my $client = $request->client || return;
    return unless isRaopPlayer($client);
    my $id = $client->id;
    my $enabled = enabled($client);
    my $mode = Slim::Player::Source::playmode($client);
    $log->debug(sprintf('Resume recovery for %s: observed %s in %s mode; setting %s',
        $client->name, $request->getRequestString, $mode, $enabled ? 'enabled' : 'disabled'));
    if (!$enabled || $mode eq 'stop') {
        _cancel($id);
        $recovery->clear($id);
        return;
    }
    if ($mode eq 'pause') {
        _cancel($id);
        my ($url, $seekable) = source($client);
        my $position = Slim::Player::Source::songTime($client);
        if ($recovery->remember_pause($id, $url, $position, $seekable, $enabled)) {
            $log->info(sprintf('Resume recovery for %s: captured pause position %.3fs', $client->name, $position));
        }
        return;
    }
    return unless $mode eq 'play';
    my ($url, $seekable) = source($client);
    my $position = $recovery->take_resume_position($id, $url, $seekable);
    return unless defined $position;
    _cancel($id);
    my $job = $pending{$id} = { client => $client, source => $url, position => $position };
    $log->info(sprintf('Resume recovery for %s: rebuilding seekable source at %.3fs', $client->name, $position));
    Slim::Utils::Timers::setTimer($job, Time::HiRes::time() + 0.05, \&_rebuild);
}

sub _rebuild {
    my ($job) = @_;
    my $client = $job->{client};
    unless (_still_valid($job)) {
        _cancel($client->id) if $pending{$client->id} && $pending{$client->id} == $job;
        return;
    }
    my $before = Slim::Player::Source::songTime($client);
    $log->info(sprintf('Resume recovery for %s: Lyrion position before rebuild %.3fs; seeking to %.3fs',
        $client->name, $before, $job->{position})) if defined $before;
    Slim::Player::Source::gototime($client, $job->{position});
    return unless _still_valid($job);
    Slim::Utils::Timers::setTimer($job, Time::HiRes::time() + 1.25, \&_restore_volume);
    Slim::Utils::Timers::setTimer($job, Time::HiRes::time() + 1.50, \&_checkpoint);
}

sub _restore_volume {
    my ($job) = @_;
    return unless _still_valid($job);
    my $client = $job->{client};
    my $volume = $client->volume;
    $client->volume($volume) if defined $volume;
}

sub _checkpoint {
    my ($job) = @_;
    my $client = $job->{client};
    if (_still_valid($job)) {
        my $position = Slim::Player::Source::songTime($client);
        $log->info(sprintf('Resume recovery for %s: rebuild checkpoint after %.2fs reports Lyrion position %.3fs (target %.3fs)',
            $client->name, 1.50, $position, $job->{position})) if defined $position;
    }
    delete $pending{$client->id} if $pending{$client->id} && $pending{$client->id} == $job;
}

sub shutdownPlugin {
    Slim::Control::Request::unsubscribe(\&resumeSeekRecovery) if $subscribed;
    $subscribed = 0;
    _cancel($_) for keys %pending;
    $recovery = Plugins::RaopBridgeExtras::ResumeSeekRecovery->new;
}
1;
