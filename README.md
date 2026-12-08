# SqueezeSonic

Lyrion (Logitech Media Server) plugin for Subsonic API (>1.11.0) servers, e.g. Navidrome.

**Temporary fork** of [foobarjo/SqueezeSonic](https://github.com/foobarjo/SqueezeSonic), until foobarjo imports whatever they see fit. Thanks, foobarjo, for the plugin.

## Added

- Albums (by Artist), Albums (by Name) menus. Opt-in.
- Browse libraries separately. Uncheck "Merge libraries".
- Albums as Lyrion favorites.
- "M" page for albums and songs.
- Add/remove Subsonic favorites, also from the playing song.
- Track numbers. Opt-in.
- Fix: saved favorites keep track details after cache expiry.
- Fix: FLAC stream format ([PR #12](https://github.com/foobarjo/SqueezeSonic/pull/12), Damian Dibbets).
- Missing string, typo ([PR #10](https://github.com/foobarjo/SqueezeSonic/pull/10), getzze).

## Install

1. Remove any manually installed SqueezeSonic.
2. Lyrion: Settings > Plugins > Additional Repositories. Add:
   `https://raw.githubusercontent.com/t-gh-ctrl/SqueezeSonic/main/repo.xml`
3. Enable SqueezeSonic, apply, restart.
4. Enter server and credentials in the plugin settings.

## Branches

- `main`: everything. Install from here.
- `master`: same as original.
- Others: one change each. `library-browsing` needs `albums-menu`; `info-menu` needs `album-favorites`.
