package Plugins::SqueezeSonic::Scrobble;

# Tells the server what is being played ("scrobble"), the way the AudioScrobbler
# plugin of LMS does it for Last.fm

use strict;

use Slim::Control::Request;
use Slim::Player::Playlist;
use Slim::Player::Source;
use Slim::Player::Sync;
use Slim::Utils::Log;
use Slim::Utils::Prefs;
use Slim::Utils::Timers;
use URI::Escape qw(uri_escape_utf8);

use Plugins::SqueezeSonic::API;

my $prefs = preferences('plugin.squeezesonic');
my $log   = logger('plugin.squeezesonic');

# what each player is playing
my %playing;

sub init {
	Slim::Control::Request::subscribe(\&newSong, [ ['playlist'], ['newsong'] ]);
}

sub newSong {
	my $request = shift;
	my $client  = $request->client || return;

	# synced players play the same thing: count it once
	return if $client->isSynced && !Slim::Player::Sync::isMaster($client);

	my $url     = Slim::Player::Playlist::url($client);
	my $current = $playing{ $client->id };

	# seeking announces the same song again, further in; a repeat starts from the top
	return if $current && $current->{url} eq $url && Slim::Player::Source::songTime($client) > 5;

	Slim::Utils::Timers::killTimers($client, \&check);
	delete $playing{ $client->id };

	return unless $prefs->get('reportPlays');

	my ($id) = $url =~ m{^sonics?://(.+)-[^-.]+\.[^.]+$};
	return unless defined $id;

	my $song     = $client->playingSong;
	my $duration = $song && $song->duration;

	$playing{ $client->id } = { url => $url, id => $id, start => time() };
	_send($id, 'submission=false');

	# as for Last.fm: very short songs do not count, others after half or 4 minutes
	return if $duration && $duration < 30;
	my $needed = $duration && $duration < 480 ? $duration / 2 : 240;

	Slim::Utils::Timers::setTimer($client, time() + $needed, \&check, $needed);
}

sub check {
	my ($client, $needed) = @_;
	my $current = $playing{ $client->id } || return;

	return if $client->isStopped || Slim::Player::Playlist::url($client) ne $current->{url};

	# the position in the song, which does not advance while paused
	my $missing = $needed - Slim::Player::Source::songTime($client);

	if ($missing > 0) {
		Slim::Utils::Timers::setTimer($client, time() + ($missing > 5 ? $missing : 5), \&check, $needed);
		return;
	}

	_send($current->{id}, 'submission=true&time=' . $current->{start} . '000');
}

sub _send {
	my ($id, $params) = @_;

	Plugins::SqueezeSonic::API->submitQuery(sub {
		my $result = shift;
		my $status = $result->{'subsonic-response'}->{status} || '';
		$log->warn("Could not report playback of $id to the server") if $status ne 'ok';
	}, "scrobble?id=" . uri_escape_utf8($id) . "&$params");
}

1;
