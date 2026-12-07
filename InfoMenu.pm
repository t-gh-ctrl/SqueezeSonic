package Plugins::SqueezeSonic::InfoMenu;

# The "More" (M) page of albums and songs, modelled on the one of the TIDAL plugin

use strict;

use Slim::Control::Request;
use Slim::Control::XMLBrowser;
use Slim::Utils::Strings qw(cstring);
use URI::Escape qw(uri_escape_utf8);

use Plugins::SqueezeSonic::API;

# Pages last built for each player. LMS comes back with an item_id when something on a page is
# selected: it must find the same page, or "add to favorites" could have turned into "remove".
my %pages;

sub init {
	Slim::Control::Request::addDispatch( [ 'sonic_favorite', '_set', '_id' ], [ 0, 0, 0, \&favoriteCommand ] );
	Slim::Control::Request::addDispatch( [ 'sonic_info', 'items', '_index', '_quantity' ],   [ 1, 1, 1, \&infoQuery ] );
	Slim::Control::Request::addDispatch( [ 'sonic_browse', 'items', '_index', '_quantity' ], [ 1, 1, 1, \&browseQuery ] );
}

# Entry for the track menu of LMS. $key is the part of the track URL after "://".
sub favoriteItem {
	my ($client, $key) = @_;
	my ($id) = $key =~ m{^(.*)-};

	# The menu has to be answered at once: use what we last heard about this song
	my $starred = Plugins::SqueezeSonic::API::cacheGet("starred$id");
	if (!defined $starred) {
		my $track = Plugins::SqueezeSonic::API::cacheGet("getSong$key");
		$starred = $track && $track->{starred};
	}

	# and ask the server again, for the next time (changes made in other players)
	Plugins::SqueezeSonic::API->submitQuery(sub {
		my $song = shift->{'subsonic-response'}->{song};
		_remember($id, $song->{starred}) if $song;
	}, "getSong?id=$id");

	# says what to do, rather than "toggle", so that asking twice does no harm
	my $set = $starred ? 'unstar' : 'star';

	return {
		name => cstring($client, 'PLUGIN_SQUEEZESONIC_' . uc($set)),
		type => 'text',
		# web pages: our own template, which changes the label where it is
		web  => { type => 'htmltemplate', value => 'plugins/SqueezeSonic/favoriteitem.html' },
		sonicId     => $id,
		sonicSet    => $set,
		starLabel   => cstring($client, 'PLUGIN_SQUEEZESONIC_STAR'),
		unstarLabel => cstring($client, 'PLUGIN_SQUEEZESONIC_UNSTAR'),
		# other interfaces: run the command and redraw the menu
		jive => {
			nextWindow => 'refresh',
			actions    => { go => { player => 0, cmd => [ 'sonic_favorite', $set, $id ] } },
		},
	};
}

sub favoriteCommand {
	my $request = shift;
	my $set = $request->getParam('_set');
	my $id  = $request->getParam('_id');

	return $request->setStatusBadParams() unless $set =~ /^(?:un)?star$/ && defined $id;

	$request->setStatusProcessing();
	Plugins::SqueezeSonic::API->submitQuery(sub {
		_remember($id, $set eq 'star') if shift->{'subsonic-response'}->{status} eq 'ok';
		$request->setStatusDone();
	}, "$set?id=" . uri_escape_utf8($id));
}

sub _remember {
	my ($id, $starred) = @_;
	Plugins::SqueezeSonic::API->cacheSet("starred$id", $starred ? 1 : 0, 3600);
}

sub infoQuery {
	my $request = shift;
	_query('sonic_info', $request, $request->getParam('type') eq 'album' ? \&_albumPage : \&_songPage);
}

sub browseQuery {
	my $request = shift;
	_query('sonic_browse', $request, \&_browsePage);
}

sub _query {
	my ($command, $request, $build) = @_;

	# the first part of item_id names our page; LMS wants at least 8 hex digits there
	my $itemId = $request->getParam('item_id');
	my ($key) = defined $itemId ? $itemId =~ /^([^\.]+)/ : ();

	if (!defined $key) {
		$key = $request->client->id =~ s/[^0-9a-f]//gir;
		$key = substr('00000000' . lc($key), -12);
		$request->addParam('item_id', $key);
	}
	elsif (my $page = $pages{"$command$key"}) {
		return Slim::Control::XMLBrowser::cliQuery($command, $page, $request) if $itemId ne $key;
	}

	my %params = (
		type => $request->getParam('type'),
		id   => $request->getParam('id'),
		menu => $request->getParam('menu'),
		controls => $request->getParam('useContextMenu') || $request->getParam('feedMode'),
	);

	Slim::Control::XMLBrowser::cliQuery($command, sub {
		my ($client, $cb) = @_;

		$build->($client, sub {
			my $page = shift;
			$pages{"$command$key"} = $page;
			$cb->($page);
		}, \%params);
	}, $request);
}

sub _browsePage {
	my ($client, $cb, $params) = @_;

	if ($params->{type} eq 'artist') {
		Plugins::SqueezeSonic::Plugin::artist($client, $cb, {}, { artistId => $params->{id} });
	} else {
		Plugins::SqueezeSonic::Plugin::album($client, $cb, {}, { album_id => $params->{id} });
	}
}

# always asks the server, so that the favorite state is current
sub _fetch {
	my ($client, $cb, $type, $id, $render) = @_;

	Plugins::SqueezeSonic::API->submitQuery(sub {
		my $object = shift->{'subsonic-response'}->{$type};

		return $render->($object) if $object;

		$cb->({ items => [ { type => 'text', name => cstring($client, 'PLUGIN_SQUEEZESONIC_SOMETHING_WRONG') } ] });
	}, ($type eq 'album' ? 'getAlbum' : 'getSong') . "?id=" . $id);
}

sub _albumPage {
	my ($client, $cb, $params) = @_;
	my $id = $params->{id};

	_fetch($client, $cb, 'album', $id, sub {
		my $album = shift;
		$album->{image} = Plugins::SqueezeSonic::Plugin::_getImage($album->{coverArt});

		_page($client, $cb, $params, $album, Plugins::SqueezeSonic::Plugin::_formatAlbum($album), 'sonicalbum://' . $id, [
			_link('ARTIST', $album->{artist}, 'artist', $album->{artistId}),
			_text('YEAR', $album->{year}),
			$album->{songCount} ? { type => 'text', name => cstring($client, 'PLUGIN_SQUEEZESONIC_TRACKS') . ': ' . $album->{songCount} } : (),
			_text('LENGTH', _duration($album->{duration})),
		], "albumId=" . $id);
	});
}

sub _songPage {
	my ($client, $cb, $params) = @_;
	my $id = $params->{id};

	_fetch($client, $cb, 'song', $id, sub {
		my $song = Plugins::SqueezeSonic::Plugin::_cacheTrack(shift);
		_remember($id, $song->{starred});

		_page($client, $cb, $params, $song, Plugins::SqueezeSonic::Plugin::_formatTrack($song), $song->{play}, [
			_link('ARTIST', $song->{artist}, 'artist', $song->{artistId}),
			_link('ALBUM', $song->{album}, 'album', $song->{albumId}),
			_text('YEAR', $song->{year}),
			_text('TRACK_NUMBER', $song->{track}),
			_text('LENGTH', _duration($song->{duration})),
		], "id=" . $id);
	});
}

sub _page {
	my ($client, $cb, $params, $object, $entry, $url, $details, $starParam) = @_;

	my $favorites = Slim::Control::XMLBrowser::_favoritesParams($entry) || {};
	$favorites->{favorites_icon} = $favorites->{icon};

	my @controls = (
		_control($client, $params, 'add', 'ADD_TO_END', $url),
		_control($client, $params, 'insert', 'PLAY_NEXT', $url),
		_control($client, $params, 'play', 'PLAY', $url),
	) if $params->{controls};

	my $page = {
		type  => 'opml',
		%$favorites,
		name  => $entry->{name},
		image => $object->{image},
	};
	$page->{items} = [ @controls, @$details, _starItem($client, $page, $object->{starred}, $starParam, [ @controls, @$details ]) ];

	$cb->($page);
}

# Selecting this changes the favorite state and answers with the page as it is afterwards
sub _starItem {
	my ($client, $page, $starred, $starParam, $others) = @_;

	my $action = $starred ? 'unstar' : 'star';

	# no image here: LMS would then put a placeholder icon in front of every other line
	my $item = {
		type => 'link',
		name => cstring($client, 'PLUGIN_SQUEEZESONIC_' . uc($action)),
	};

	$item->{url} = sub {
		my ($client, $done) = @_;

		Plugins::SqueezeSonic::API->submitQuery(sub {
			if (shift->{'subsonic-response'}->{status} ne 'ok') {
				return $done->({
					forceRefresh => 1,
					items => [ { type => 'text', name => cstring($client, 'PLUGIN_SQUEEZESONIC_FAILED') } ],
				});
			}

			_remember($1, !$starred) if $starParam =~ /^id=(.*)/;

			# The updated page is this item opened: give it what the header needs,
			# the cover and the (LMS) favorite heart
			$item->{$_} = $page->{$_} for qw(image favorites_url favorites_title favorites_icon);
			$done->({
				# send the request again if this is selected again later
				forceRefresh => 1,
				items => [
					# copies, as LMS writes into the items it displays
					(map { +{ %$_ } } @$others),
					_starItem($client, $page, !$starred, $starParam, $others),
				],
			});
		}, "$action?$starParam");
	};

	return $item;
}

# play / add / play next, which skins show as buttons
sub _control {
	my ($client, $params, $command, $title, $url) = @_;

	my $action = { command => [ 'playlist', $command, $url ] };

	return {
		type        => $params->{menu} ? 'text' : 'link',
		name        => cstring($client, $title),
		playcontrol => $command,
		nextWindow  => $command eq 'play' ? 'nowPlaying' : 'parent',
		itemActions => { items => $action, play => $action, $command eq 'play' ? () : (add => $action) },
	};
}

sub _link {
	my ($label, $name, $type, $id) = @_;

	return () unless $name;
	return _text($label, $name) unless $id;

	return {
		type  => 'link',
		label => $label,
		name  => $name,
		itemActions => {
			items => {
				command     => [ 'sonic_browse', 'items' ],
				fixedParams => { type => $type, id => $id },
			},
		},
	};
}

sub _text {
	my ($label, $name) = @_;
	return $name ? { type => 'text', label => $label, name => $name } : ();
}

sub _duration {
	my $seconds = shift || return;
	return sprintf('%d:%02d', $seconds / 60, $seconds % 60);
}

1;
