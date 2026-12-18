package Plugins::SqueezeSonic::Plugin;

use strict;
use version;
use base qw(Slim::Plugin::OPMLBased);

use Slim::Formats::RemoteMetadata;
use Slim::Player::ProtocolHandlers;

use Slim::Utils::Strings qw(string cstring);
use Digest::MD5 qw(md5_hex);
use URI::Escape qw(uri_escape_utf8);

use Slim::Utils::Log;
use Slim::Utils::Prefs;

use Plugins::SqueezeSonic::API;
use Plugins::SqueezeSonic::HTTP;
use Plugins::SqueezeSonic::HTTPS;
use Plugins::SqueezeSonic::Scrobble;
use Plugins::SqueezeSonic::AlbumHandler;
use Plugins::SqueezeSonic::InfoMenu;

my $prefs = preferences('plugin.squeezesonic');

my $log = Slim::Utils::Log->addLogCategory( {
	category     => 'plugin.squeezesonic',
	defaultLevel => 'ERROR',
	description  => 'PLUGIN_SQUEEZESONIC',
} );

sub initPlugin {
	my $class = shift;
	
	if (main::WEBUI){
		require Plugins::SqueezeSonic::Settings;
		Plugins::SqueezeSonic::Settings->new();
	};
	
	Slim::Player::ProtocolHandlers->registerHandler(
		sonic => 'Plugins::SqueezeSonic::HTTP'
	);

	Slim::Player::ProtocolHandlers->registerHandler(
		sonics => 'Plugins::SqueezeSonic::HTTPS'
	);

	Slim::Player::ProtocolHandlers->registerHandler(
		sonicalbum => 'Plugins::SqueezeSonic::AlbumHandler'
	);
	
	Plugins::SqueezeSonic::InfoMenu::init();

	Slim::Menu::TrackInfo->registerInfoProvider( squeezesonic => (
		func  => \&songPlus,
	) );

	Slim::Menu::GlobalSearch->registerInfoProvider( squeezesonic => (
		func => \&globalSearch,
	) );
	
	Plugins::SqueezeSonic::Scrobble::init();

	$class->SUPER::initPlugin(
		feed   => \&handleFeed,
		tag    => 'squeezesonic',
		menu   => 'radios',
		is_app => 1,
		weight => 1,
	);
}

sub getDisplayName { 'PLUGIN_SQUEEZESONIC' }

sub handleFeed {
	my ($client, $cb, $args) = @_;
	
	my $params = $args->{params};

	my $items = [];

	my $credentials = ($prefs->get('auth') || '') eq 'apikey'
		? $prefs->get('apikey')
		: $prefs->get('username') && $prefs->get('password');

	if ($credentials && $prefs->get('suburl') && $prefs->get('asize')) {
		Plugins::SqueezeSonic::API->submitQuery(sub {
			my $ping = shift;
			my $status = $ping->{'subsonic-response'}->{status};
			my $version = $ping->{'subsonic-response'}->{version};
			if ($status eq 'ok' && version->parse($version) >= version->parse('1.11.0')) {
				my @common = ({
						name  => cstring($client, 'PLUGIN_SQUEEZESONIC_PLAYLISTS'),
						url  => \&playlistsList,
						image => 'html/images/playlists.png',
				},{
						name  => cstring($client, 'PLUGIN_SQUEEZESONIC_PODCASTS'),
						url  => \&podcastsList,
						image => 'plugins/SqueezeSonic/html/images/podcasts.png',
				},{
						name  => cstring($client, 'PLUGIN_SQUEEZESONIC_REFRESH'),
						url  => \&cleanup,
						image => 'plugins/SqueezeSonic/html/images/refresh.png',
				});

				# merged is the default, also when the setting was never saved
				if ($prefs->get('mergeLibraries') // 1) {
					push @$items, _browseItems($client, $params), @common;
				} else {
					Plugins::SqueezeSonic::API->get(sub {
						my $folders = shift;

						foreach my $folder ( @{$folders->{'subsonic-response'}->{musicFolders}->{musicFolder}} ) {
							push @$items, {
								name  => $folder->{name},
								icon  => 'html/images/albums.png',
								url   => \&library,
								passthrough => [{
									folder => $folder->{id},
								}],
							};
						}
						$cb->({
							items => [ @$items, @common ]
						});
					}, 'getMusicFolders', 'All', $prefs->get('tlists'), '');
					return;
				}
			} elsif ($status eq 'ok' && version->parse($version) < version->parse('1.11.0')) {
				push @$items, {
						name => cstring($client, 'PLUGIN_SQUEEZESONIC_MINIMUM_VERSION') . " " . $version,
						type => 'textarea',
				};
			} else {
				push @$items, {
						# add what the server says, e.g. that it refuses the API key
						name => join(' - ', grep { $_ } cstring($client, 'PLUGIN_SQUEEZESONIC_SOMETHING_WRONG'),
							$ping->{'subsonic-response'}->{error}->{message}),
						type => 'textarea',
				};
			}
			$cb->({
				items => $items
			});
		},'ping?');
	} else {
		push @$items, {
				name => cstring($client, 'PLUGIN_SQUEEZESONIC_REQUIRES_CREDENTIALS'),
				type => 'textarea',
		};
		$cb->({
			items => $items
		});

	}

}

# what a library (or all of them, when merged) offers
sub _browseItems {
	my ($client, $params, $folder) = @_;

	return ({
						name  => cstring($client, 'SEARCH'),
						image => 'html/images/search.png',
						type => 'search',
						url => \&search,
						passthrough => [{
							search => lc($params->{search}),
							folder => $folder,
						}]
				}, ($prefs->get('albumsByArtist') // 1 ? {
						name  => cstring($client, 'PLUGIN_SQUEEZESONIC_ALBUMS_BY_ARTIST'),
						url  => \&allAlbumsList,
						image => 'html/images/albums.png',
						passthrough => [{
							mode => 'alphabeticalByArtist',
							folder => $folder,
						}]
				} : ()), ($prefs->get('albumsByName') // 1 ? {
						name  => cstring($client, 'PLUGIN_SQUEEZESONIC_ALBUMS_BY_NAME'),
						url  => \&allAlbumsList,
						image => 'html/images/albums.png',
						passthrough => [{
							mode => 'alphabeticalByName',
							folder => $folder,
						}]
				} : ()), {
						name => cstring($client, 'PLUGIN_SQUEEZESONIC_RANDOM'),
						url  => \&albumList,
						image => 'plugins/SqueezeSonic/html/images/random.png',
						passthrough => [{
							mode => 'random',
							folder => $folder,
						}]
				},{
						name => cstring($client, 'PLUGIN_SQUEEZESONIC_RECENTLY_ADDED'),
						url  => \&albumList,
						image => 'html/images/newmusic.png',
						passthrough => [{
							mode => 'newest',
							folder => $folder,
						}]
				},{
						name  => cstring($client, 'PLUGIN_SQUEEZESONIC_GENRES'),
						url  => \&genresList,
						image => 'html/images/genres.png',
						passthrough => [{ folder => $folder }],
				},{
						name => cstring($client, 'PLUGIN_SQUEEZESONIC_INDEX'),
						url  => \&artistsList,
						image => 'html/images/artists.png',
						passthrough => [{ folder => $folder }],
				}, ($prefs->get('showFavorites') // 1 ? {
						name  => cstring($client, 'PLUGIN_SQUEEZESONIC_FAVORITES'),
						url   => \&favoritesMenu,
						image => 'html/images/favorites.png',
						passthrough => [{ folder => $folder }],
				} : ()));
}

sub library {
	my ($client, $cb, $params, $args) = @_;

	$cb->({
		items => [ _browseItems($client, $params, $args->{folder}) ]
	});
}

# query parameter and cache key suffix for a library; both empty when merged
sub _folderParam {
	my ($folder) = @_;
	return defined $folder ? "&musicFolderId=" . uri_escape_utf8($folder) : '';
}

sub _folderKey {
	my ($folder) = @_;
	return defined $folder ? ":$folder" : '';
}

sub songPlus {
	my ( $client, $url, $track, $remoteMeta, $tags ) = @_;

	# nothing to offer for local files or other services
	return unless $url =~ m{^sonics?://};

	my $items;
	
	if ($remoteMeta->{artistId}){
		push @$items, {
                	name => $remoteMeta->{artist},
                        url  => \&artist,
                        passthrough => [{
                        	artistId => $remoteMeta->{artistId},
                        }]
		}
	}
	
	push @$items, {
                        name => cstring($client, 'PLUGIN_SQUEEZESONIC_SEARCH', $remoteMeta->{artist}),
                        url  => \&search,
                        passthrough => [{
                                q => $remoteMeta->{artist},
                        }]
        },{
                        name => cstring($client, 'PLUGIN_SQUEEZESONIC_SEARCH', $remoteMeta->{album}),
                        url  => \&search,
                        passthrough => [{
                                q => $remoteMeta->{album},
                        }]
        },{
                        name => cstring($client, 'PLUGIN_SQUEEZESONIC_SEARCH', $remoteMeta->{title}),
                        url  => \&search,
                        passthrough => [{
                                q => $remoteMeta->{title},
                        }]
        };
	
	# add to / remove from the server's favorites, for our own tracks
	if (my ($key) = $url =~ m{^sonics?://(.+)$}) {
		unshift @$items, Plugins::SqueezeSonic::InfoMenu::favoriteItem($client, $key),
			$remoteMeta->{albumId} ? (
				Plugins::SqueezeSonic::InfoMenu::favoriteAlbumItem($client, $remoteMeta->{albumId}),
				_albumLink($client, $remoteMeta),
			) : ();
	}

        my $info = [{
                        name  => cstring($client, 'PLUGIN_SQUEEZESONIC_PLUS'),
                        items => $items
        }];
	return $info;

}

# entry in the global search results: Lyrion wants an item back, not a callback
sub globalSearch {
	my ($client, $tags) = @_;

	return unless $tags->{search} && $prefs->get('suburl');

	return {
		name => cstring($client, 'PLUGIN_SQUEEZESONIC'),
		url  => \&search,
		passthrough => [{ q => $tags->{search} }],
	};
}

# "Album: name" in the track menu, opening the album of the song
sub _albumLink {
	my ($client, $meta) = @_;

	my $item = _formatAlbum({ id => $meta->{albumId}, name => $meta->{album}, artist => $meta->{artist} });
	delete @$item{qw(image line1 type itemActions)};
	$item->{favorites_title} = $item->{name};
	$item->{name} = cstring($client, 'ALBUM') . ": $meta->{album}";
	$item->{url} = sub {
		# only now: an image on the line itself would put placeholders on all the others
		$item->{image} = $meta->{cover};
		album(@_);
	};

	return $item;
}

sub search {
	my ($client, $cb, $params, $args) = @_;
	
	$args ||= {};
	$params->{search} ||= $args->{q};
	my $search = uri_escape_utf8(lc($params->{search}));

        my $query = "search3?query=$search&artistCount=" . $prefs->get('slists') . "&albumCount=" . $prefs->get('slists') . "&songCount=" . $prefs->get('slists') . _folderParam($args->{folder});

	Plugins::SqueezeSonic::API->submitQuery(_afterAlbumCovers(sub { shift->{'subsonic-response'}->{searchResult3}->{song} }, sub {
		my $results = shift;
		
		if (!$results) {
			$cb->();
		}
		
		my $albums = [];
		foreach my $album ( @{$results->{'subsonic-response'}->{searchResult3}->{album}} ) {
			$album->{image} = _getImage($album->{coverArt});
			push @$albums, _formatAlbum($album);
		}

		my $artists = [];
		for my $artist ( @{$results->{'subsonic-response'}->{searchResult3}->{artist}} ) {
			$artist->{image} = _getImage($artist->{coverArt});
                        push @$artists, _formatArtist($artist, $args->{folder});
		}

		my $tracks = [];
                foreach my $track ( @{$results->{'subsonic-response'}->{searchResult3}->{song}}) {
                        push @$tracks, _formatTrack(_cacheTrack($track));
		}
		
		my $items = [];
		
		push @$items, {
			name  => cstring($client, 'ALBUMS'),
			items => $albums,
			image => 'html/images/albums.png',
		} if scalar @$albums;

		push @$items, {
			name  => cstring($client, 'ARTISTS'),
			items => $artists,
			image => 'html/images/artists.png',
		} if scalar @$artists;

		push @$items, {
			name  => cstring($client, 'SONGS'),
			items => $tracks,
			image => 'html/images/playlists.png',
		} if scalar @$tracks;

		if (scalar @$items == 1) {
			$items = $items->[0]->{items};
		}

		$cb->( { 
			items => $items
		} );
	}), $query);
}

sub podcastsList {
        my ($client, $cb, $params, $args) = @_;

	my $query = "getPodcasts?includeEpisodes=false";
	Plugins::SqueezeSonic::API->get(sub {
       		my $podcastList = shift;
		my $podcasts = [];
		
		foreach my $podcast ( @{$podcastList->{'subsonic-response'}->{podcasts}->{channel}} ) {
			$podcast->{image} = _getImage($podcast->{coverArt});
			push @$podcasts, _formatPodcast($podcast);
		}
		$cb->({
			items => $podcasts
		});
	},'getPodcasts','All',$prefs->get('tlists'));
}

sub _formatPodcast {
	my ($podcast) = @_;

	my $formated = {
			name  => $podcast->{title}, 
			image => $podcast->{image},
			line1 => $podcast->{description},
			type  => 'playlist',
			url   => \&podcast,
			passthrough => [{
              			podcast_id => $podcast->{id},
                		}],
			};
	return $formated;
}

sub podcast {
	my ($client, $cb, $params, $args) = @_;

        Plugins::SqueezeSonic::API->get(sub {
                        my $podcast = shift;
                        my $episodes = [];

                	foreach my $episode ( @{$podcast->{'subsonic-response'}->{podcasts}->{channel}->[0]->{episode}} ) {
        	                        push @$episodes, _formatTrack(_cacheTrack($episode)) if $episode->{status} eq 'completed';
			}
			$cb->({
				items => $episodes
			});

        }, 'getPodcasts',$args->{podcast_id},$prefs->get('tmusic'),"id=" . uri_escape_utf8($args->{podcast_id}) . "&includeEpisodes=true");
}

sub playlistsList {
        my ($client, $cb, $params, $args) = @_;

	Plugins::SqueezeSonic::API->get(sub {
       		my $playlistsList = shift;
		my $playlists = [];

		foreach my $playlist ( @{$playlistsList->{'subsonic-response'}->{playlists}->{playlist}} ) {
			$playlist->{image} = _getImage($playlist->{coverArt});
			push @$playlists, _formatPlaylist($playlist);
		}
		$cb->({
			items => $playlists
		});
	}, 'getPlaylists','All',$prefs->get('tlists'));
}

sub _formatPlaylist {
	my ($playlist) = @_;

	my $formated = {
			name  => $playlist->{name} . ($playlist->{comment} ? " - $playlist->{comment}" : ''),
			image => $playlist->{image},
			type  => 'playlist',
			url   => \&playlist,
			passthrough => [{
              			playlist_id => $playlist->{id},
                		}],
			};
	return $formated;
}

sub playlist {
	my ($client, $cb, $params, $args) = @_;
        Plugins::SqueezeSonic::API->get(_afterAlbumCovers(sub { shift->{'subsonic-response'}->{playlist}->{entry} }, sub {
                        my $playlist = shift;
                        my $tracks = [];

                        foreach my $track ( @{$playlist->{'subsonic-response'}->{playlist}->{entry}} ) {
                                push @$tracks, _formatTrack(_cacheTrack($track));
                        }
                        $cb->({
                                items => $tracks
                        });
        }), 'getPlaylist',$args->{playlist_id},$prefs->get('tmusic'),"id=" . uri_escape_utf8($args->{playlist_id}));
}

sub albumList {
        my ($client, $cb, $params, $args) = @_;
 	my $id;
        my $pa;
	my $img = 'html/images/newmusic.png';

	if ($args->{mode} eq "byGenre") {
        	$id = $args->{genre};
               	$pa = "type=byGenre&genre=" . uri_escape_utf8($args->{genre}) . "&size=" . $prefs->get('slists');
		$img = 'html/images/albums.png';
        } else { 
	        $id = $args->{mode};
        	$pa = "type=" .  $args->{mode} . "&size=" . $prefs->get('slists');
		$img = 'plugins/SqueezeSonic/html/images/random.png' if ($args->{mode} eq "random");
	} 

	$id .= _folderKey($args->{folder});
	$pa .= _folderParam($args->{folder});

	Plugins::SqueezeSonic::API->get(sub {
       		my $albumList = shift;
		my $albums = [];

		foreach my $album ( @{$albumList->{'subsonic-response'}->{albumList2}->{album}} ) {
			$album->{image} = _getImage($album->{coverArt});
			push @$albums, _formatAlbum($album);
		}
		$cb->({
			items => $albums
		});
	}, 'getAlbumList2',$id,$prefs->get('tlists'),$pa);
}

# " (1998)" after an album name, if the option is checked.
# Only for what is displayed in the menus: the queue is left alone, because the album name there
# is what Lyrion sends to Last.fm
sub _yearSuffix {
	my ($name, $year) = @_;
	return $name && $year && $prefs->get('showAlbumYear') ? " ($year)" : '';
}

sub allAlbumsList {
	my ($client, $cb, $params, $args) = @_;

	_fetchAllAlbums($args->{mode}, $args->{folder}, sub {
		my $albums = [];

		foreach my $album ( @{ shift() } ) {
			$album->{image} = _getImage($album->{coverArt});
			my $item = _formatAlbum($album);
			# also show the artist where only line1/line2 are displayed
			$item->{line2} = $album->{artist};
			push @$albums, $item;
		}
		$cb->({
			items => $albums
		});
	});
}

# getAlbumList2 returns at most 500 albums, so page until a short page
sub _fetchAllAlbums {
	my ($mode, $folder, $done, $offset, $albums) = @_;
	$offset ||= 0;
	$albums ||= [];
	my $size = 500;

	Plugins::SqueezeSonic::API->get(sub {
		my $albumList = shift;
		my $page = $albumList->{'subsonic-response'}->{albumList2}->{album} || [];
		push @$albums, @$page;

		if (@$page == $size) {
			_fetchAllAlbums($mode, $folder, $done, $offset + $size, $albums);
		} else {
			$done->($albums);
		}
	}, 'getAlbumList2', "$mode$offset" . _folderKey($folder), $prefs->get('tlists'), "type=$mode&size=$size&offset=$offset" . _folderParam($folder));
}

# for requests that cannot take musicFolderId: hands over a test of whether an album is in the library
sub _libraryFilter {
	my ($folder, $done) = @_;

	return $done->(sub { 1 }) unless defined $folder;

	_fetchAllAlbums('alphabeticalByName', $folder, sub {
		my %ids = map { $_->{id} => 1 } @{ shift() };
		$done->(sub { $ids{ $_[0] } });
	});
}

sub _formatAlbum {
	my ($album) = @_;

	_rememberAlbumCover($album);

	my $formated = {
			name  => $album->{artist} . ($album->{artist} && $album->{name} ? ' - ' : '') . $album->{name},
			image => $album->{image},
			line1 => $album->{name},
			type  => 'playlist',
			url   => \&album,
			favorites_url => 'sonicalbum://' . $album->{id},
			# for the "M" icon in the header of the album page
			hasMetadata => 'album',
			album       => $album->{name},
			albumInfo   => _infoAction('album', $album->{id}),
			itemActions => {
				%{ _infoAction('album', $album->{id}) },
				# LMS only shows the "M" icon on rows which have their own play links
				map { $_ => { command => [ 'playlist', $_, 'sonicalbum://' . $album->{id} ] } } qw(play add insert),
			},
			passthrough => [{
              			album_id => $album->{id},
                		}],
			};
	if ($prefs->get('showAlbumYear') && $album->{year}) {
		# saved favorites keep the name without the year
		$formated->{favorites_title} = $formated->{name};
		$formated->{$_} .= " ($album->{year})" for qw(name line1);
	}
	return $formated;
}

# Navidrome gives the songs of an album with disc tags the id of a disc cover. For an album with art the
# server answers it with the picture of the album, for one without art with its own placeholder (see _getImage).
# So the cover of the album decides: it is remembered whenever an album is seen (id => cover id, '' for none).
my %albumCover;

sub _rememberAlbumCover {
	my ($album) = @_;
	return unless $album && defined $album->{id} && defined $album->{songCount};
	%albumCover = () if keys %albumCover > 5000;
	$albumCover{$album->{id}} = $album->{coverArt} // '';
}

sub _discCoverAlbum {
	my ($track) = @_;
	return ($track->{coverArt} // '') =~ /^dc-(.+):\d+$/ ? $1 : undef;
}

# the cover id to use for a song. For an album that is not known (its lookup failed) there is none: the
# unknown album icon is better than a request that may never be answered.
sub _trackCover {
	my ($track) = @_;
	my $albumId = _discCoverAlbum($track);
	return $track->{coverArt} unless defined $albumId;
	return $albumCover{$albumId} // '';
}

# calls back once the album of a song with a disc cover is known (one request, kept like any album)
sub _withAlbumCover {
	my ($track, $cb) = @_;
	my $albumId = _discCoverAlbum($track);
	return $cb->() if !defined $albumId || defined $albumCover{$albumId};

	Plugins::SqueezeSonic::API->get(sub {
		_rememberAlbumCover(shift->{'subsonic-response'}->{album});
		$cb->();
	}, 'getAlbum', $albumId, $prefs->get('tmusic'), "id=" . uri_escape_utf8($albumId));
}

# the same for a list of songs, before it is made: calls back once all their albums are known
sub _withAlbumCovers {
	my ($songs, $cb) = @_;
	my %unknown = map { $_ => 1 } grep { defined $_ && !defined $albumCover{$_} } map { _discCoverAlbum($_) } @{ $songs || [] };
	my $pending = keys %unknown;
	return $cb->() unless $pending;

	_withAlbumCover({ coverArt => "dc-$_:1" }, sub { $cb->() unless --$pending }) for keys %unknown;
}

# wraps what is done with a server answer, so that the albums of the songs in it are looked up first
sub _afterAlbumCovers {
	my ($songs, $cb) = @_;
	return sub {
		my $answer = shift;
		_withAlbumCovers($songs->($answer), sub { $cb->($answer) });
	};
}

sub album {
	my ($client, $cb, $params, $args) = @_;
        Plugins::SqueezeSonic::API->get(sub {
                        my $album = shift;
                        my $tracks = [];

                        _rememberAlbumCover($album->{'subsonic-response'}->{album});
                        foreach my $track ( @{$album->{'subsonic-response'}->{album}->{song}} ) {
                                # a song without a picture of its own gets the one of the album. The same for
                                # a disc cover ("dc-"): Navidrome gives those to songs of albums without any art
                                $track->{coverArt} = $album->{'subsonic-response'}->{album}->{coverArt}
                                        if !$track->{coverArt} || $track->{coverArt} =~ /^dc-/;
                                push @$tracks, _formatTrack(_cacheTrack($track));
                        }
                        $cb->({
                                items => $tracks,
				# the same again for when this is the page itself, as reached through an "Album:" link
				hasMetadata => 'album',
				album       => $album->{'subsonic-response'}->{album}->{name},
				albumInfo   => _infoAction('album', $args->{album_id}),
				# makes LMS show the album header, with its favorite state
				albumData => [{
					type  => 'text',
					label => 'ALBUM',
					name  => $album->{'subsonic-response'}->{album}->{name},
				}],
                        });
        }, 'getAlbum',$args->{album_id},$prefs->get('tmusic'),"id=" . uri_escape_utf8($args->{album_id}));
}

sub _formatTrack {
        my ($track) = @_;

	my $formated = {
        	        name  => $track->{title} . ($track->{artist} ? " - $track->{artist}" : ''),
                	line1 => $track->{title},
                	line2 => $track->{artist} . ($track->{artist} && $track->{album} ? ' - ' : '') . $track->{album} . _yearSuffix($track->{album}, $track->{year}),
                	image => $track->{image},
                	play  => $track->{play},
                	on_select => 'play',
                	playall   => 1,
        };
	if ($prefs->get('showTrackNumber') && $track->{track}) {
		# saved favorites keep the name without the number
		$formated->{favorites_title} = $formated->{name};
		$formated->{$_} = "$track->{track}. $formated->{$_}" for qw(name line1);
	}
	$formated->{itemActions} = _infoAction('song', $track->{id}) if $track->{type} ne 'podcast';
	return $formated;
}

# what the "More" (M) icon opens
sub _infoAction {
	my ($type, $id) = @_;

	return {
		info => {
			command     => ['sonic_info', 'items'],
			fixedParams => { type => $type, id => $id },
		},
	};
}

sub _cacheTrack {
	my ($track) = @_;

	$track->{image} = _getImage(_trackCover($track));

	my $format = $track->{suffix};
	if ($prefs->get('transcodeFormat') eq 'auto') {
		if ($track->{transcodedSuffix}) {
			$format = $track->{transcodedSuffix};
		} else {
			$log->is_error && $log->error( 'PLUGIN_SQUEEZESONIC_TRANSCODE_AUTO_NOT_DETERMINED' );
		}
	} elsif ($prefs->get('transcodeFormat') ne 'raw') {
		$format = $prefs->get('transcodeFormat');
	}
	if ($format =~ /^flac$/) {
		$format =~ s/flac/flc/;
	}
	my $bitrate = "raw";
	if ($prefs->get('transcodeBitrate') ne 'raw') {
		$bitrate = $prefs->get('transcodeBitrate');
		$track->{bitrate} = $bitrate;
	}
	# above the limit the song has to be re-encoded, which only a lossy format can do
	if ($bitrate ne 'raw' && $track->{bitRate} > $bitrate && $format !~ /^(?:mp3|ogg|oga|opus|aac)$/) {
		$format = 'mp3';
	}
	my $tid = $track->{id} . "-" . $bitrate . "." . $format;

	if ($prefs->get('suburl') =~ m/^https/){
		$track->{play}='sonics://' . $tid;
	} else {
		$track->{play}='sonic://' . $tid;
	}
	Plugins::SqueezeSonic::API->cacheSet("getSong" . $tid,$track,$prefs->get('tmusic'));
	return $track;
}

sub artistsList {
        my ($client, $cb, $params, $args) = @_;

	Plugins::SqueezeSonic::API->get(sub {
       		my $artistList = shift;
		my $artists = [];
		my $alphabet = [];

		foreach my $letter ( @{$artistList->{'subsonic-response'}->{artists}->{index}} ) {
			foreach my $artist ( @{$letter->{artist}} ) {
				$artist->{image} = _getImage($artist->{coverArt});
				push @$alphabet, _formatArtist($artist, $args->{folder});
			}
			push @$artists, {
                        	name  => $letter->{name},
                        	items => $alphabet,
                	} if scalar $alphabet;
			$alphabet = [];
		}
		$cb->({
			items => $artists
		});
	}, 'getArtists','All' . _folderKey($args->{folder}),$prefs->get('tlists'), _folderParam($args->{folder}));
}

sub genresList {
        my ($client, $cb, $params, $args) = @_;

	Plugins::SqueezeSonic::API->get(sub {
       		my $genreList = shift;
		my $genres = [];

		foreach my $genre ( @{$genreList->{'subsonic-response'}->{genres}->{genre}} ) {
			push @$genres, {
                        	name  => $genre->{value},
				url => \&genre,
				passthrough => [{
					genre => $genre->{value},
					folder => $args->{folder},
                        	}],
			}
		}
		$cb->({
			items => $genres
		});
	}, 'getGenres','All',$prefs->get('tmusic'));
}

sub genre {
        my ($client, $cb, $params, $args) = @_;

        my $items = [{
        	name  => cstring($client, 'ALBUMS'),
                url   => \&albumList,
                image => 'html/images/albums.png',
                passthrough => [{
                	mode => 'byGenre',
			genre => $args->{genre},
			folder => $args->{folder},
                }]
	},{
                name => cstring($client, 'PLUGIN_SQUEEZESONIC_STARTRADIO'),
                url => \&startRadioGenre,
               	image => 'html/images/playlists.png',
                passthrough => [{
                	genre => $args->{genre},
                	folder => $args->{folder},
                }]
        }];
        $cb->( {
        	items => $items
        });
}

# Starts a radio from the server's answer. When the server fails, or has no songs, the queue is left alone
# (playing an empty list would clear it) and the page says why.
sub _playRadio {
	my ($client, $cb, $radio, $key) = @_;

	my $answer = $radio->{'subsonic-response'} || {};
	if (($answer->{status} || '') ne 'ok') {
		my $message = $answer->{error}->{message} || $radio->{error};
		return $cb->({ items => [{
			name => join(' - ', grep { $_ } cstring($client, 'PLUGIN_SQUEEZESONIC_RADIO_FAILED'), $message),
			type => 'textarea',
		}] });
	}

	my @songs = @{ $answer->{$key}->{song} || [] };
	return $cb->({ items => [{ name => cstring($client, 'PLUGIN_SQUEEZESONIC_RADIO_EMPTY'), type => 'text' }] }) unless @songs;

	my $tracks = [ map { _cacheTrack($_)->{play} } @songs ];
	$client->execute( ["playlist", "playtracks", "listref", $tracks] );
	$cb->({ items => [{ name => cstring($client, 'PLUGIN_SQUEEZESONIC_STARTRADIO'), type => 'text' }] });
}

sub startRadioGenre {
        my ($client, $cb, $params, $args) = @_;
	
        Plugins::SqueezeSonic::API->get(_afterAlbumCovers(sub { shift->{'subsonic-response'}->{songsByGenre}->{song} }, sub {
                _playRadio($client, $cb, shift, 'songsByGenre');
        }),'getSongsByGenre',$args->{genre} . _folderKey($args->{folder}),$prefs->get('tmusic'),"genre=" . uri_escape_utf8($args->{genre}) . "&count=" . $prefs->get('slists') . _folderParam($args->{folder}));
}

sub artist {
	my ($client, $cb, $params, $args) = @_;

	Plugins::SqueezeSonic::API->get(sub {
		my $artistInfo2 = shift;
		
		my $items = [{
			name  => cstring($client, 'ALBUMS'),
			url   => \&artistAlbums,
			image => 'html/images/albums.png',
			passthrough => [{
				artistId => $args->{artistId}, 
				folder => $args->{folder},
			}]
		},{
			name => cstring($client, 'PLUGIN_SQUEEZESONIC_STARTRADIO'),
			url => \&startRadioArtist,
			image => 'html/images/playlists.png',
			passthrough => [{
                                artistId => $args->{artistId},
                                folder => $args->{folder},
                        }]
		}];

		my $imageLarge = $artistInfo2->{'subsonic-response'}->{artistInfo2}->{largeImageUrl} || '';		
		my $imageMedium = $artistInfo2->{'subsonic-response'}->{artistInfo2}->{mediumImageUrl} || '';		
		my $imageSmall = $artistInfo2->{'subsonic-response'}->{artistInfo2}->{smallImageUrl} || '';		

		my $img = $imageLarge || $imageMedium || $imageSmall || 'html/images/artists.png';
		my $bio = $artistInfo2->{'subsonic-response'}->{artistInfo2}->{biography};
		if ($bio) {
			push @$items, {
				name  => cstring($client, 'PLUGIN_SQUEEZESONIC_BIOGRAPHY'),
				image => "$img",
				url => \&artistBio,
				passthrough => [{
                                	artistId => $args->{artistId},
                                	folder => $args->{folder},
                        	}]
			}
		}
		$cb->( {
			items => $items
		} );
	}, 'getArtistInfo2', $args->{artistId}, $prefs->get('tmusic'), "id=" . uri_escape_utf8($args->{artistId}));
}

sub _formatArtist {
        my ($artist, $folder) = @_;

        my $formated = {
                name  => $artist->{name},
		image => $artist->{image},
                	url   => \&artist,
                	passthrough => [{
                        	artistId  => $artist->{id},
				folder    => $folder,
                	}],
        };
	return $formated;
}

sub startRadioArtist {
        my ($client, $cb, $params, $args) = @_;

        my $id = $args->{artistId};

        Plugins::SqueezeSonic::API->get(sub {
                my $radio = shift;

                _libraryFilter($args->{folder}, sub {
                        my $inLibrary = shift;

                        # a copy: the answer is the cached one
                        my $similar = $radio->{'subsonic-response'}->{similarSongs2};
                        $radio = { 'subsonic-response' => { %{ $radio->{'subsonic-response'} },
                                similarSongs2 => { %$similar, song => [ grep { $inLibrary->($_->{albumId}) } @{ $similar->{song} || [] } ] } } } if $similar;

                        _afterAlbumCovers(sub { shift->{'subsonic-response'}->{similarSongs2}->{song} }, sub {
                                _playRadio($client, $cb, shift, 'similarSongs2');
                        })->($radio);
                });
        },'getSimilarSongs2',$args->{artistId},$prefs->get('tmusic'),"id=" . uri_escape_utf8($args->{artistId}) . "&count=" . $prefs->get('slists'));
}

sub artistBio {
	my ($client, $cb, $params, $args) = @_;

	my $id = $args->{artistId};

	Plugins::SqueezeSonic::API->get(sub {
                my $artistInfo2 = shift;

                my $items = [{
				name => $artistInfo2->{'subsonic-response'}->{artistInfo2}->{biography},
                                type => 'textarea',
		},{
				name => cstring($client, 'PLUGIN_SQUEEZESONIC_SIMILAR_ARTISTS'),
				image => 'html/images/artists.png',
				type => 'text',
		}];

		foreach my $similar ( @{$artistInfo2->{'subsonic-response'}->{artistInfo2}->{similarArtist}} ){
			$similar->{image} = _getImage($similar->{coverArt});
			push @$items, _formatArtist($similar, $args->{folder});
		}
		$cb->({
                        items => $items
                });
	}, 'getArtistInfo2', $args->{artistId}, $prefs->get('tmusic'), "id=" . uri_escape_utf8($args->{artistId}));
}

sub artistAlbums {
        my ($client, $cb, $params, $args) = @_;

        my $id = $args->{artistId};

        Plugins::SqueezeSonic::API->get(sub {
		my $list = shift;
		my $albums =[];

		_libraryFilter($args->{folder}, sub {
			my $inLibrary = shift;

			foreach my $album ( @{$list->{'subsonic-response'}->{artist}->{album}} ) {
				next unless $inLibrary->($album->{id});
				$album->{image}=_getImage($album->{coverArt});
				push @$albums, _formatAlbum($album);
			}
			$cb->({
				items => $albums
			});
		});
	},'getArtist',$args->{artistId},$prefs->get('tmusic'),"id=" . uri_escape_utf8($args->{artistId}));
}

sub _getImage {
	my ($imageId)= @_;
	# some servers have no cover art for an item: Lyrion's own "unknown album" picture
	return 'html/images/cover.png' unless defined $imageId && length $imageId;

	# A disc cover ("dc-") is not asked for as such: for an album without art, Navidrome answers with its own
	# picture, as WebP, and Lyrion's image proxy never finishes with it (the thumbnail stays blank and the
	# request times out). Songs go through _trackCover, which replaces it with the cover of the album.
	return 'html/images/cover.png' if $imageId =~ /^dc-/;
	my $auth = Plugins::SqueezeSonic::API::coverAuth();

	my $art = $prefs->get('suburl') . "/rest/getCoverArt?id=" . uri_escape_utf8($imageId) . "&size=" . $prefs->get('asize') . "&$auth";
	return $art;
}

# What the server has starred (Subsonic favorites): artists, albums and tracks.
# These lists are never cached, they change whenever something is starred.
sub favoritesMenu {
	my ($client, $cb) = @_;

	$cb->({ items => [{
		name  => cstring($client, 'ARTISTS'),
		url   => \&favoriteArtists,
		image => 'html/images/artists.png',
	},{
		name  => cstring($client, 'ALBUMS'),
		url   => \&favoriteAlbums,
		image => 'html/images/albums.png',
	},{
		name  => cstring($client, 'PLUGIN_SQUEEZESONIC_FAVORITE_TRACKS'),
		url   => \&favoriteTracks,
		image => 'html/images/playlists.png',
	}] });
}

# Subsonic servers keep two kinds of favorites. What its web interface and older apps star are folders,
# and only getStarred answers for them (with folder ids, which other calls do not understand). What
# ID3 based apps star is answered by getStarred2. Servers that keep one kind answer both calls alike.
# So both are asked and merged: songs by id, folders turned into the album or artist they hold.
sub _starred {
	my ($client, $cb, $key, $format, $sort) = @_;

	my %answer;
	my $pending = 2;

	for my $call ('getStarred2', 'getStarred') {
		Plugins::SqueezeSonic::API->submitQuery(sub {
			my $response = shift->{'subsonic-response'};
			$answer{$call} = $response->{$call eq 'getStarred2' ? 'starred2' : 'starred'} || {}
				if $response && ($response->{status} || '') eq 'ok';

			return if --$pending;

			if (!%answer) {
				return $cb->({ items => [{ type => 'text', name => cstring($client, 'PLUGIN_SQUEEZESONIC_SOMETHING_WRONG') }] });
			}

			my @list = @{ $answer{getStarred2}->{$key} || [] };
			my %seen = map { $_->{id} => 1 } @list;

			# a folder id can be the id of another album or artist (Subsonic numbers them alike), so
			# a folder is only the same item when the name agrees too. Songs have one id for both.
			my %same = map { $_->{id} . "\0" . ($_->{name} // $_->{title} // '') => 1 } @list;
			my @more = grep { $key eq 'song' ? !$seen{$_->{id}} : !$same{$_->{id} . "\0" . ($_->{name} // $_->{title} // '')} }
				@{ $answer{getStarred}->{$key} || [] };

			_asId3($key, \@more, sub {
				for my $item (@_) {
					push @list, $item if !$seen{$item->{id}}++;
				}

				@list = sort { lc($a->{name} // '') cmp lc($b->{name} // '') } @list if $sort;

				my $items = [ map { $format->($_) } @list ];
				$items = [{ type => 'text', name => cstring($client, 'PLUGIN_SQUEEZESONIC_NO_FAVORITES') }] if !@$items;
				$cb->({ items => $items });
			});
		}, "$call?");
	}
}

# folders from getStarred as the albums and artists the other calls know. Songs are the same in both.
sub _asId3 {
	my ($key, $items, $cb) = @_;

	return $cb->(@$items) if $key eq 'song' || !@$items;

	my @found;
	my $pending = @$items;
	for my $item (@$items) {
		_folderToId3($key, $item, sub {
			push @found, shift;
			$cb->(grep { $_ } @found) unless --$pending;
		});
	}
}

# the album, or the artist, that a folder holds; nothing when it holds no songs or is not one of them
sub _folderToId3 {
	my ($key, $item, $cb) = @_;

	_firstSong($item->{id}, 3, sub {
		my $song = shift;
		return $cb->() unless $song;

		if ($key eq 'album') {
			Plugins::SqueezeSonic::API->submitQuery(sub {
				$cb->(shift->{'subsonic-response'}->{album});
			}, 'getAlbum?id=' . uri_escape_utf8($song->{albumId}));
		}
		else {
			# a folder of several artists (a genre, a decade) is not an artist
			return $cb->() unless $song->{artistId} && lc($song->{artist} // '') eq lc($item->{name} // '');

			Plugins::SqueezeSonic::API->submitQuery(sub {
				$cb->(shift->{'subsonic-response'}->{artist});
			}, 'getArtist?id=' . uri_escape_utf8($song->{artistId}));
		}
	});
}

sub _firstSong {
	my ($id, $depth, $cb) = @_;

	Plugins::SqueezeSonic::API->submitQuery(sub {
		my $children = shift->{'subsonic-response'}->{directory}->{child} || [];

		my ($song) = grep { !$_->{isDir} && $_->{albumId} } @$children;
		return $cb->($song) if $song || $depth <= 1;

		my ($dir) = grep { $_->{isDir} } @$children;
		return $cb->() unless $dir;

		_firstSong($dir->{id}, $depth - 1, $cb);
	}, 'getMusicDirectory?id=' . uri_escape_utf8($id));
}

# in alphabetical order: servers do not agree on the order of artists (albums and tracks come newest first)
sub favoriteArtists {
	my ($client, $cb) = @_;

	_starred($client, $cb, 'artist', sub {
		my $artist = shift;
		$artist->{image} = _getImage($artist->{coverArt}) if $artist->{coverArt};
		return _formatArtist($artist);
	}, 1);
}

sub favoriteAlbums {
	my ($client, $cb) = @_;

	_starred($client, $cb, 'album', sub {
		my $album = shift;
		$album->{image} = _getImage($album->{coverArt}) if $album->{coverArt};
		my $item = _formatAlbum($album);
		$item->{line2} = $album->{artist};
		return $item;
	});
}

sub favoriteTracks {
	my ($client, $cb) = @_;

	_starred($client, $cb, 'song', sub { _formatTrack(_cacheTrack(shift)) });
}

sub cleanup {
	my ($client, $cb) = @_;

	Plugins::SqueezeSonic::API->cacheClear;
	# the transparent image replaces the big refresh icon, which the web interface would show on top
	$cb->({
		image => 'html/images/spacer.gif',
		items => [{ name => cstring($client, 'PLUGIN_SQUEEZESONIC_REFRESHED'), type => 'text' }],
	});
}
1;
