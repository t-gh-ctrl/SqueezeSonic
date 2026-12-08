# SqueezeSonic

Lyrion (Logitech Media Server) plugin for Subsonic API (>1.11.0) servers, e.g. Navidrome.

**Temporary fork** of [foobarjo/SqueezeSonic](https://github.com/foobarjo/SqueezeSonic), until foobarjo imports whatever they see fit. (Thanks foobarjo for the original plugin!).

## Changes

### Added

<details>
<summary>'Albums (by Artist)' and 'Albums (by Name)' menus</summary>

- Lists all albums, below Search.
- New option: enable in the plugin settings (opt-in).

</details>
<details>
<summary>Browse libraries separately</summary>

- New option: "Merge libraries" (checked by default, same behaviour as originally).
- unchecked, there will be a menu entry for each library

</details>
<details>
<summary>Tag albums as Lyrion favorites</summary>

- The original plugin allowed tagging only for songs; add support for albums ('heart' icon on the album page, to add/remove).

</details>
<details>
<summary>Tag Albums and songs as Subsonic/Navidrome favorites</summary>

- Star/unstar on the server, from the 'More' ('M' icon) page, or from the menu of the playing song.

</details>
<details>
<summary>'More' page ('M' icon) for albums and songs</summary>

- Show Artist, album, year, track number or count, duration.
- Support to play, add, save to favorites.

</details>
<details>
<summary>Show track numbers</summary>

- New option: show track numbers, to show number shown left of the track name.

</details>

### Fixes

<details>
<summary>Saved favorites keep the track details after cache expiry</summary>

- Originally: the title, artist, cover were lost once the cache expired.
- Cause: details only in a temporary cache, filled while browsing; afterwards server was asked for `<id>-<bitrate>.<format>` instead of `<id>`.
- Now: real ID sent; details fetched again, without blocking Lyrion.

</details>
<details>
<summary>Max bitrate setting</summary>

- Input: `"$prefs->get('transcodeBitrate')"` in quotes. Perl does not call methods inside strings.
- Song address got `...=HASH(0x...)->get('transcodeBitrate')` instead of `128`; server asked for a wrong ID. Playback failed.
- Also: `format=raw` (send original file) used for "Disabled (raw)" or same format, so limit ignored.
- Now: songs above the limit are converted; lossless ones to MP3.
- Favorites or queue entries saved with a limit set before: save them again.

</details>
<details>
<summary>Song address parsing</summary>

- Format: `sonic://<id>-<bitrate>.<format>`.
- Before: bitrate read from the first `-`, format from the first `.`. Wrong with IDs such as `tr-12`.
- Now: both read from the end.

</details>
<details>
<summary>Playback errors</summary>

- Before: error call placed after `return`, never reached. Failed lookup counted as success.
- Now: Lyrion reports "Failed to get next track".

</details>
<details>
<summary>Server errors cached</summary>

- Before: any reply cached, failures included. A brief outage left empty lists for up to the cache timeout.
- Now: only successful replies cached.

</details>
<details>
<summary>Cache keys</summary>

- Before: key ignored server, user and request parameters.
- Changing server, user or list size showed old data. Genre named `random` or `newest` mixed with those lists.

</details>
<details>
<summary>URL encoding</summary>

- Genre, username, password put into the request URL as is.
- `&`, `#`, `+`, `%` cut or altered the value: genre "R&B" failed, so did some logins.
- Token login: password now hashed as UTF-8; non-Latin characters could crash it.

</details>
<details>
<summary>Global search</summary>

- Before: Lyrion passes `(client, tags)` and expects a menu entry; plugin gave it the search function, which expects a callback.
- Now: returns a "SqueezeSonic" entry running the search.

</details>
<details>
<summary>"More on Subsonic"</summary>

- Before: track URL not checked. Shown on local and other services' tracks too, e.g. `Search ''`.
- Now: Subsonic tracks only.

</details>
<details>
<summary>Radio, Refresh lists</summary>

- Before: action done, but menu callback never called; apps could be left waiting.

</details>
<details>
<summary>Playlist comments</summary>

- Before: " - " appended to the name, comment itself left out.

</details>

### Upstream PRs included

- FLAC stream format ([PR #12](https://github.com/foobarjo/SqueezeSonic/pull/12), Damian Dibbets).
- Missing string, typo ([PR #10](https://github.com/foobarjo/SqueezeSonic/pull/10), getzze).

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
