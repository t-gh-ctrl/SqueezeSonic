# SqueezeSonic

Lyrion (Logitech Media Server) plugin for Subsonic API (>1.11.0) servers, e.g. Navidrome.

**Temporary fork** of [foobarjo/SqueezeSonic](https://github.com/foobarjo/SqueezeSonic), until foobarjo imports whatever they see fit. (Thanks foobarjo for the original plugin!).

## Changes

Added:

- 'Albums (by Artist)' and 'Albums (by Name)' menus (opt-in option).
- Browse libraries separately ("Merge libraries" option - enabled by default to reflect the original plugin's behaviour).
- Support for tagging albums/songs as Lyrion favorites.
- Support for tagging albums/songs as Subsonic/Navidrome server favorites.
- "More" ('M' icon) added to albums and songs pages.
- Show track numbers (opt-in option).

Fixes:

- Fix: saved favorites keep track details after cache expiry.
- Fix: max bitrate setting (broke playback; ignored for songs already in the chosen format).
- Fix: playback errors reported.
- Fix: server errors no longer cached; special characters in genres, username, password.
- Fix: global search, "More on Subsonic" on non-Subsonic tracks, Radio, Refresh, playlist comments.
- Fix: FLAC stream format ([PR #12](https://github.com/foobarjo/SqueezeSonic/pull/12)).
- Missing string, typo ([PR #10](https://github.com/foobarjo/SqueezeSonic/pull/10)).

## Installation

1. Remove any manually installed SqueezeSonic.
2. Lyrion: Settings > Plugins > Additional Repositories. Add:
   `https://raw.githubusercontent.com/t-gh-ctrl/SqueezeSonic/main/repo.xml`
3. Enable SqueezeSonic, apply, restart.
4. Enter server and credentials in the plugin settings.

## Branches

- `main`: all the changes in one place (Install from here).
- `master`: same as original.
- `fix-saved-tracks`: saved favorites and playlists keep the track details after cache expiry.
- `fix-playback`: bitrate limit, playback errors. Includes changes of branch `fix-saved-tracks`.
- `fix-api`: error caching, special characters, cache keys.
- `fix-menus`: global search, track menu, Radio, Refresh, playlist names.
- `track-numbers`: optional track numbers.
- `library-browsing`: optional browsing per library. Includes changes of branch `albums-menu`;
  - `albums-menu`: optional Albums (by Artist) and Albums (by Name) menus.
- `info-menu`: "M" page, Subsonic favorites. Includes changes of branch `album-favorites`;
  - `album-favorites`: albums as Lyrion favorites, 'heart' icon on album page.
- `pr-12-flac-format`: https://github.com/foobarjo/SqueezeSonic/pull/12
