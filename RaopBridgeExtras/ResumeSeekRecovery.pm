package Plugins::RaopBridgeExtras::ResumeSeekRecovery;
use strict;
use warnings;
sub new { bless { paused_positions => {} }, shift }
sub same_source {
    my ($self, $expected, $actual) = @_;
    return defined $expected && defined $actual && $expected eq $actual;
}
sub remember_pause {
    my ($self, $id, $url, $position, $seekable, $enabled) = @_;
    $self->clear($id);
    return unless $enabled && $seekable && defined $url && defined $position && $position >= 0;
    $self->{paused_positions}{$id} = { source => $url, position => $position };
    return 1;
}
sub take_resume_position {
    my ($self, $id, $url, $seekable) = @_;
    my $saved = delete $self->{paused_positions}{$id};
    return unless $seekable && $saved && $self->same_source($saved->{source}, $url);
    return $saved->{position};
}
sub clear { delete $_[0]->{paused_positions}{$_[1]} }
1;
