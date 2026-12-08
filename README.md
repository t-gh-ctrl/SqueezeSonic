# SqueezeSonic

Lyrion (Logitech Media Server) plugin for Subsonic API (>1.11.0) servers, e.g. Navidrome.

**Temporary fork** of [foobarjo/SqueezeSonic](https://github.com/foobarjo/SqueezeSonic), until foobarjo imports whatever they see fit. (Thanks foobarjo for the original plugin!).

## Changes

Click an item for details.

### Added

<details>
<summary>'Albums (by Artist)' and 'Albums (by Name)' menus (opt-in)</summary>

- Lists all albums, below Search.
- Enable each one in the plugin settings.

</details>
<details>
<summary>Browse libraries separately</summary>

- Uncheck "Merge libraries" (checked by default, as in the original).
- One menu entry per server music folder.
- Playlists and podcasts stay common.

</details>
<details>
<summary>Albums as Lyrion favorites</summary>

- Original: songs only.
- Heart on the album page, to add or remove.

</details>
<details>
<summary>Albums/songs as Subsonic/Navidrome favorites</summary>

- Star/unstar on the server.
- From the "M" page, or the menu of the playing song.

</details>
<details>
<summary>"M" (More) page for albums and songs</summary>

- Artist, album, year, track number or count, duration.
- Play, add, save to favorites.

</details>
<details>
<summary>Track numbers (opt-in)</summary>

- Number shown left of the track name.
- Saved favorites keep the name without it.

</details>

### Fixes

<details>
<summary>Saved favorites keep track details</summary>

- Before: title, artist, cover lost once the cache expired.
- Now: fetched again from the server.

</details>
<details>
<summary>Max bitrate setting</summary>

- Before: any limit broke playback (setting name ended up in the song address).
- Before: limit ignored for "Disabled (raw)" or songs already in the chosen format.
- Now: songs above the limit are converted; lossless ones to MP3.
- Favorites or queue entries saved with a limit set before: save them again.

</details>
<details>
<summary>Song IDs containing hyphens</summary>

- Before: bitrate misread from the song address.

</details>
<details>
<summary>Playback errors</summary>

- Before: failed song lookup counted as success.
- Now: Lyrion reports it.

</details>
<details>
<summary>Server errors cached</summary>

- Before: a brief outage left empty lists until the cache expired.
- Cache now also separate per server, user and request.

</details>
<details>
<summary>Special characters</summary>

- Before: genres such as "R&B" failed; so did some usernames and passwords.

</details>
<details>
<summary>Global search</summary>

- Before: SqueezeSonic part failed.

</details>
<details>
<summary>"More on Subsonic"</summary>

- Before: shown on every track, local files included.

</details>
<details>
<summary>Radio, Refresh lists</summary>

- Before: no reply to the menu.

</details>
<details>
<summary>Playlist comments</summary>

- Before: name ended in " - ", comment missing.

</details>
<details>
<summary>FLAC stream format (<a href="https://github.com/foobarjo/SqueezeSonic/pull/12">PR #12</a>)</summary>

- Server was asked for "flc" instead of "flac".
- By Damian Dibbets.

</details>
<details>
<summary>Missing string, typo (<a href="https://github.com/foobarjo/SqueezeSonic/pull/10">PR #10</a>)</summary>

- By getzze.

</details>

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
