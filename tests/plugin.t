use strict;
use warnings;
use Test::More;
BEGIN {
    $::noweb = 1;
    package Slim::Plugin::Base; sub initPlugin {} $INC{'Slim/Plugin/Base.pm'} = 1;
    package Slim::Utils::Prefs;
    sub import { no strict 'refs'; *{caller().'::preferences'} = sub { bless {}, 'TestPrefs' } }
    $INC{'Slim/Utils/Prefs.pm'} = 1;
    package TestPrefs; sub client { $_[1] } 
    package Slim::Utils::Log; our $category; sub addLogCategory { $category = $_[1]; bless {}, 'TestLog' } $INC{'Slim/Utils/Log.pm'} = 1;
    package TestLog; our (@info, @debug); sub info { push @info, $_[1] } sub debug { push @debug, $_[1] }
    package Slim::Utils::PluginManager; our $enabled = 0; sub isEnabled { $enabled } $INC{'Slim/Utils/PluginManager.pm'} = 1;
    package Slim::Control::Request; our $callback; our $filter; sub subscribe { ($callback,$filter)=@_ } sub unsubscribe { undef $callback } $INC{'Slim/Control/Request.pm'} = 1;
    package Slim::Player::Source; sub playmode { $_[0]->{mode} } sub songTime { $_[0]->{time} } sub gototime { push @{$_[0]->{seeks}}, $_[1] } $INC{'Slim/Player/Source.pm'} = 1;
    package Slim::Utils::Timers; our @timers; sub setTimer { push @timers, [@_] } sub killTimers { my ($obj,$cb)=@_; @timers = grep { $_->[0] != $obj || $_->[2] != $cb } @timers } sub fire { my $timer = shift @timers; $timer->[2]->($timer->[0]) if $timer } $INC{'Slim/Utils/Timers.pm'} = 1;
    package TestClient; sub id { $_[0]->{id} } sub name { $_[0]->{id} } sub modelName { $_[0]->{model} } sub get { $_[0]->{enabled} } sub playingSong { $_[0] } sub currentTrack { $_[0] } sub url { $_[0]->{url} } sub canSeek { $_[0]->{seekable} } sub volume { my ($c,@args)=@_; push @{$c->{volumes}}, @args if @args; 45 }
    package TestRequest; sub client { $_[0]->{client} } sub getRequestString { 'pause' }
    package Plugins::RaopBridgeExtras::ResumeSeekRecovery; require './RaopBridgeExtras/ResumeSeekRecovery.pm'; $INC{'Plugins/RaopBridgeExtras/ResumeSeekRecovery.pm'} = 1;
}
require './RaopBridgeExtras/Plugin.pm';
my $plugin = 'Plugins::RaopBridgeExtras::Plugin';
is($Slim::Utils::Log::category->{defaultLevel}, 'WARN', 'default log level is WARN');
$plugin->initPlugin;
$plugin->postinitPlugin;
ok(!defined $Slim::Control::Request::callback, 'does not subscribe without official bridge');
$Slim::Utils::PluginManager::enabled = 1;
$plugin->postinitPlugin;
is_deeply($Slim::Control::Request::filter, [['pause','stop']], 'original event filter retained');
sub client { bless { id=>$_[0], model=>$_[1] // 'RaopBridge', enabled=>$_[2] // 1, mode=>'pause', time=>42.5, url=>'file:///a', seekable=>1, seeks=>[], volumes=>[] }, 'TestClient' }
sub event { my ($c,$mode)=@_; $c->{mode}=$mode; $Slim::Control::Request::callback->(bless {client=>$c},'TestRequest') }
sub drain { Slim::Utils::Timers::fire() while @Slim::Utils::Timers::timers }
my $a = client('a'); my $b=client('b','RaopBridge',0); my $c=client('c','Other');
event($a,'pause'); event($a,'play'); event($a,'play');
like($TestLog::debug[0], qr/observed pause in pause mode; setting enabled/, 'event observation logged at DEBUG');
ok(!grep(/observed /, @TestLog::info), 'event observations not logged at INFO');
ok(grep(/rebuilding seekable source/, @TestLog::info), 'actual recovery remains at INFO');
is(scalar @Slim::Utils::Timers::timers,1,'duplicate resume does not create second timer');
drain(); is_deeply($a->{seeks},[42.5],'seek to captured position'); is_deeply($a->{volumes},[45],'volume restored');
event($b,'pause'); event($b,'play'); event($c,'pause'); event($c,'play'); drain(); is_deeply($b->{seeks},[],'disabled receiver untouched'); is_deeply($c->{seeks},[],'other player untouched');
event($a,'pause'); event($a,'play'); event($a,'stop'); drain(); is_deeply($a->{seeks},[42.5],'stop cancels pending recovery');
event($a,'pause'); event($a,'play'); $a->{url}='file:///b'; drain(); is_deeply($a->{seeks},[42.5],'changed track cancels pending recovery');
$a->{seekable}=0; event($a,'pause'); event($a,'play'); drain(); is_deeply($a->{seeks},[42.5],'radio not seeked');
$a->{seekable}=1; event($a,'pause'); event($a,'play'); $a->{enabled}=0; drain(); is_deeply($a->{seeks},[42.5],'disabling before timer prevents seek');
$a->{enabled}=1; event($a,'pause'); event($a,'play'); Slim::Utils::Timers::fire(); event($a,'stop'); drain(); is_deeply($a->{volumes},[45],'stop cancels volume restoration');
event($a,'pause'); event($a,'play'); $plugin->shutdownPlugin; is(scalar @Slim::Utils::Timers::timers,0,'shutdown cancels timers'); ok(!defined $Slim::Control::Request::callback,'shutdown unsubscribes');
done_testing;
