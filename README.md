# SqueezeSonic

Lyrion (Logitech Media Server) plugin for Subsonic API (>1.11.0) servers, e.g. Navidrome.

**Temporary fork** of [foobarjo/SqueezeSonic](https://github.com/foobarjo/SqueezeSonic), until foobarjo imports whatever they see fit. (Thanks foobarjo for the original plugin!).

## Installation

1. Remove any manually installed SqueezeSonic.
2. Lyrion: Settings > Plugins > Additional Repositories. Add:
   `https://raw.githubusercontent.com/t-gh-ctrl/SqueezeSonic/main/repo.xml`
3. Enable SqueezeSonic, apply, restart.
4. Enter server and credentials in the plugin settings.

## Changes

### Added

- 'Albums (by Artist)' and 'Albums (by Name)' menus
  - Both menus list all albums and appear just below Search.
  - They are opt-in, enable the ones you want in the plugin settings.
- Browse libraries separately
  - A new "Merge libraries" option is checked by default, which keeps the original behaviour.
  - When unchecked, the menu shows one entry for each library so that their albums are no longer mixed together.
- You can now tag albums as Lyrion favorites with the 'heart' icon on the album page, whereas the original plugin only allowed this for songs.
- Albums and songs can also be starred or unstarred as Subsonic/Navidrome favorites, either from the 'More' ('M') page or from the menu of the playing song. That menu also links to the song's album.
- 'More' page ('M' icon) for albums and songs
  - The page shows details such as the artist, album, year, duration and track number (or number of tracks).
  - From there an item can also be played, added to the queue or saved to favorites.
- A new option shows the track number to the left of each track name.
- Playback reporting (opt-in)
  - With "Report playback to the server" checked, Navidrome shows what is playing and counts a play after half the song or four minutes.
  - A second option stops Lyrion from also sending Subsonic tracks to Last.fm, for when the subsonic server already does that, to avoid duplicates.
- API key login, with no username or password, for servers that support it (OpenSubsonic), such as recent Navidrome versions.

### Fixes

- Saved favorites keep the track details after cache expiry
  - Before: the title, artist, cover were lost once the cache expired.
  - Cause: the details were stored in a temporary cache (filled while browsing); afterwards the server was asked for `<id>-<bitrate>.<format>` instead of `<id>`.
  - Now: real ID sent; the details are fetched again without blocking Lyrion.
- Max bitrate setting
  - The cause was that `"$prefs->get('transcodeBitrate')"` was written in quotes, and Perl does not call methods inside strings.
  - Song address got `...=HASH(0x...)->get('transcodeBitrate')` instead of `128`; the server asked for a wrong ID, so playback failed.
  - Also: `format=raw` (send original file) was used for "Disabled (raw)" or same format, so limit ignored.
  - Songs above the limit are now converted, with lossless files becoming MP3.
  - Favorites and queue entries that were saved while a limit was set are still broken, so you'd need to save them again.
- Song address parsing
  - A song address looks like `sonic://<id>-<bitrate>.<format>`, but the plugin looked for the bitrate after the first `-` and for the format after the first `.`, which gave wrong values with IDs such as `tr-12`.
  - Both are now read from the end of the address.
- Playback errors
  - The error call was placed after a `return` and could never run, so a failed song lookup was treated as a success.
  - Lyrion now reports "Failed to get next track" when this happens.
- Server errors cached
  - Every reply from the server was cached, including failures, which meant that a brief outage could result in empty lists until the cache expired.
  - Only successful replies are cached now.
- Cache keys
  - The cache did not take the server, the user, or the request parameters into account, so you'd still see old data after changing the server, the user or the list size.
  - For the same reason, a genre named `random` or `newest` could get mixed up with the lists of random or recent albums.
- URL encoding
  - The genre, username and password were put into the request address without being encoded, so characters such as `&`, `#`, `+` or `%` cut off or altered the value, and a genre like "R&B" or some logins would fail.
  - With token authentication, a password containing non-Latin characters could also cause a crash, which is avoided by encoding it as UTF-8 before hashing.
- Global search
  - Lyrion's global search expects the plugin to hand back a menu entry, but it was given the plugin's own search function, which works differently and therefore failed.
  - It now gets a "SqueezeSonic" entry that runs the search when you open it.
- "More on Subsonic"
  - This menu appeared on every track, including local files and tracks from other services, where it could offer meaningless entries such as `Search ''`.
  - It is now only shown for Subsonic tracks.
- Radio and Refresh lists did their job but never replied to the menu, which could leave an app waiting.
- A playlist with a comment was shown as "Name - " with nothing after the dash, and it now appears as "Name - comment".
- Cover art addresses changed on every request with token authentication, so the same pictures could be fetched again and again. They now stay the same (idea from [chiangww's fork](https://github.com/chiangww/SqueezeSonic-scrobble)).

### Upstream PRs included

- FLAC stream format (https://github.com/foobarjo/SqueezeSonic/pull/12)
- Missing string, typo (https://github.com/foobarjo/SqueezeSonic/pull/10)
- ~~Playback reporting from [chiangww's fork](https://github.com/chiangww/SqueezeSonic-scrobble) (fork)~~: considered for inclusion but had some issues (see below), so I re-implemented the feature from scratch.

  <details>
  <summary>Problems found</summary>

  (issues found with code analysis, not running it).

  | Problem | Effect |
  |---|---|
  | Play time is measured by the clock, not the player | A song paused for a while counts as played |
  | The same song starting again is treated as a resume | With repeat on one song, the plays are not counted separately |
  | A play is only sent when the song changes or stops | It arrives late, and is lost if Lyrion restarts first |
  | No handling of synced players | The same play may be counted more than once |
  | Every reply is logged as "OK" | Failures go unnoticed |
  | No "now playing" report | Navidrome does not show the current activity |
  | No setting to turn it off | Everyone reports, wanted or not |
  | Song ID is not URL-encoded, and there are leftover debug code and unreachable conditions | Fragile and harder to maintain |

  </details>

## Branches

- `main`: all the changes in one place (Install from here).
- `master`: same as original.
- `fix-playback`: fix bitrate limit, playback errors. Includes changes of branch `fix-saved-tracks`.
  - `fix-saved-tracks`: saved favorites and playlists keep the track details after cache expiry.
- `fix-api`: fix error caching, special characters, cache keys.
- `fix-menus`: fix global search, track menu, Radio, Refresh, playlist names.
- `fix-covers`: fix changing cover art addresses.
- `scrobbling`: optional playback reporting to the server.
- `api-key`: login with an API key.
- `track-numbers`: optional track numbers.
- `library-browsing`: optional browsing per library. Includes changes of branch `albums-menu`;
  - `albums-menu`: optional Albums (by Artist) and Albums (by Name) menus.
- `info-menu`: "M" page, Subsonic favorites. Includes changes of branch `album-favorites`;
  - `album-favorites`: albums as Lyrion favorites, 'heart' icon on album page.
- `pr-12-flac-format`: https://github.com/foobarjo/SqueezeSonic/pull/12
