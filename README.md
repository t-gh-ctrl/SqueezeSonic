# SqueezeSonic

Lyrion (Logitech Media Server) plugin for Subsonic API (>1.11.0) servers, e.g. Navidrome.

**Temporary fork** of [foobarjo/SqueezeSonic](https://github.com/foobarjo/SqueezeSonic), until foobarjo imports whatever they see fit. (Thanks foobarjo for the original plugin!).

## Changes

### Added

- <details>
  <summary>'Albums (by Artist)' and 'Albums (by Name)' menus</summary>

  - Both menus list all your albums and appear just below Search.
  - They are opt-in, so you need to enable the ones you want in the plugin settings.

  </details>
- <details>
  <summary>Browse libraries separately</summary>

  - A new "Merge libraries" option is checked by default, which keeps the original behaviour.
  - When you uncheck it, the menu shows one entry for each library so that their albums are no longer mixed together.

  </details>
- You can now tag albums as Lyrion favorites with the 'heart' icon on the album page, whereas the original plugin only allowed this for songs.
- Albums and songs can also be starred or unstarred as Subsonic/Navidrome favorites, either from the 'More' ('M') page or from the menu of the playing song. That menu also links to the song's album.
- <details>
  <summary>'More' page ('M' icon) for albums and songs</summary>

  - The page shows details such as the artist, album, year, duration and track number (or number of tracks).
  - From there you can also play the item, add it to the queue or save it to your favorites.

  </details>
- A new option shows the track number to the left of each track name.

### Fixes

- <details>
  <summary>Saved favorites keep the track details after cache expiry</summary>

  - Before: the title, artist, cover were lost once the cache expired.
  - Cause: the details were stored in a temporary cache (filled while browsing); afterwards the server was asked for `<id>-<bitrate>.<format>` instead of `<id>`.
  - Now: real ID sent; the details are fetched again without blocking Lyrion.

  </details>
- <details>
  <summary>Max bitrate setting</summary>

  - The cause was that `"$prefs->get('transcodeBitrate')"` was written in quotes, and Perl does not call methods inside strings.
  - Song address got `...=HASH(0x...)->get('transcodeBitrate')` instead of `128`; the server asked for a wrong ID, so playback failed.
  - Also: `format=raw` (send original file) was used for "Disabled (raw)" or same format, so limit ignored.
  - Songs above the limit are now converted, with lossless files becoming MP3.
  - Favorites and queue entries that were saved while a limit was set are still broken, so you will need to save them again.

  </details>
- <details>
  <summary>Song address parsing</summary>

  - A song address looks like `sonic://<id>-<bitrate>.<format>`, but the plugin looked for the bitrate after the first `-` and for the format after the first `.`, which gave wrong values with IDs such as `tr-12`.
  - Both are now read from the end of the address.

  </details>
- <details>
  <summary>Playback errors</summary>

  - The error call was placed after a `return` and could never run, so a failed song lookup was treated as a success.
  - Lyrion now reports "Failed to get next track" when this happens.

  </details>
- <details>
  <summary>Server errors cached</summary>

  - Every reply from the server was cached, including failures, which meant that a brief outage could leave you with empty lists until the cache expired.
  - Only successful replies are cached now.

  </details>
- <details>
  <summary>Cache keys</summary>

  - The cache did not take the server, the user or the request parameters into account, so you could still see old data after changing the server, the user or the list size.
  - For the same reason, a genre named `random` or `newest` could get mixed up with the lists of random or recent albums.

  </details>
- <details>
  <summary>URL encoding</summary>

  - The genre, username and password were put into the request address without being encoded, so characters such as `&`, `#`, `+` or `%` cut off or altered the value, and a genre like "R&B" or some logins would fail.
  - With token authentication, a password containing non-Latin characters could also cause a crash, which is avoided by encoding it as UTF-8 before hashing.

  </details>
- <details>
  <summary>Global search</summary>

  - Lyrion's global search expects the plugin to hand back a menu entry, but it was given the plugin's own search function, which works differently and therefore failed.
  - It now gets a "SqueezeSonic" entry that runs the search when you open it.

  </details>
- <details>
  <summary>"More on Subsonic"</summary>

  - This menu appeared on every track, including local files and tracks from other services, where it could offer meaningless entries such as `Search ''`.
  - It is now only shown for Subsonic tracks.

  </details>
- Radio and Refresh lists did their job but never replied to the menu, which could leave an app waiting.
- A playlist with a comment was shown as "Name - " with nothing after the dash, and it now appears as "Name - comment".

### Upstream PRs included

- FLAC stream format (https://github.com/foobarjo/SqueezeSonic/pull/12)
- Missing string, typo (https://github.com/foobarjo/SqueezeSonic/pull/10)

## Installation

1. Remove any manually installed SqueezeSonic.
2. Lyrion: Settings > Plugins > Additional Repositories. Add:
   `https://raw.githubusercontent.com/t-gh-ctrl/SqueezeSonic/main/repo.xml`
3. Enable SqueezeSonic, apply, restart.
4. Enter server and credentials in the plugin settings.

## Branches

- `main`: all the changes in one place (Install from here).
- `master`: same as original.
- `fix-playback`: fix bitrate limit, playback errors. Includes changes of branch `fix-saved-tracks`.
  - `fix-saved-tracks`: saved favorites and playlists keep the track details after cache expiry.
- `fix-api`: fix error caching, special characters, cache keys.
- `fix-menus`: fix global search, track menu, Radio, Refresh, playlist names.
- `track-numbers`: optional track numbers.
- `library-browsing`: optional browsing per library. Includes changes of branch `albums-menu`;
  - `albums-menu`: optional Albums (by Artist) and Albums (by Name) menus.
- `info-menu`: "M" page, Subsonic favorites. Includes changes of branch `album-favorites`;
  - `album-favorites`: albums as Lyrion favorites, 'heart' icon on album page.
- `pr-12-flac-format`: https://github.com/foobarjo/SqueezeSonic/pull/12
