package Plugins::SqueezeSonic::AlbumHandler;

# Handles sonicalbum://<album id>, the address under which an album is saved as a favorite

use strict;

use Plugins::SqueezeSonic::Plugin;

# called by LMS to play or to browse such an address
sub explodePlaylist {
	my ($class, $client, $url, $cb) = @_;

	my ($id) = $url =~ m{^sonicalbum://(.+)$};

	Plugins::SqueezeSonic::Plugin::album($client, $cb, {}, { album_id => $id });
}

1;
