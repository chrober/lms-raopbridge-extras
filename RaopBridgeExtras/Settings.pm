package Plugins::RaopBridgeExtras::Settings;
use strict;
use warnings;
use base qw(Slim::Web::Settings);
use Slim::Utils::Prefs;
use Plugins::RaopBridgeExtras::Plugin;
my $prefs = preferences('plugin.raopbridgeextras');
sub name { 'PLUGIN_RAOPBRIDGEEXTRAS_NAME' }
sub page { 'plugins/RaopBridgeExtras/settings/player.html' }
sub needsClient { 1 }
sub validFor { Plugins::RaopBridgeExtras::Plugin::isRaopPlayer($_[1]) }
sub prefs {
    my ($class, $client) = @_;
    return unless $client;
    return ($prefs->client($client), 'resume_seek_recovery');
}
sub handler {
    my ($class, $client, $params, @rest) = @_;
    if ($client && $class->validFor($client) && $params->{saveSettings}) {
        $params->{pref_resume_seek_recovery} = ($params->{pref_resume_seek_recovery} || '') eq '1' ? 1 : 0;
    }
    return $class->SUPER::handler($client, $params, @rest);
}
1;
