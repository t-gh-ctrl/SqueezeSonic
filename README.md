# SqueezeSonic

[Lyrion](https://lyrion.org/) (Logitech Media Server) plugin for Subsonic API (>1.11.0) servers, e.g. [Navidrome](https://www.navidrome.org/), [Lightweight Music Server - LMS](https://github.com/epoupon/lms), [gonic](https://github.com/sentriz/gonic), ...

**Temporary fork** of [foobarjo/SqueezeSonic](https://github.com/foobarjo/SqueezeSonic), until foobarjo imports whatever they see fit. (Thanks foobarjo for the original plugin!).

Use of AI: the vast majority of changes here was done steering Claude (not letting it do whatever it saw fit!). I reviewed a large part of the changes, but not all, after witnessing that Claude wrote better code than I could (I'm not a perl expert) and becoming confident the changes would be OK.
I've done a bunch of manual testing, and then tasked Claude to do a stress test with concurrent users, players, and testing lots of edge cases - with Navidrome. The functionality was also checked with Lightweight Music Server and gonic.

## Installation

1. Remove any manually installed SqueezeSonic. No need to do anything if SqueezeSonic was installed from Lyrion's plugin page (the plugin should upgrade to the new version automatically after completing the step below).
2. Lyrion: Settings > Plugins > Additional Repositories. Add:
   `https://raw.githubusercontent.com/t-gh-ctrl/SqueezeSonic/main/repo.xml`
3. Enable SqueezeSonic, apply, restart.
4. Enter server and credentials in the plugin settings.

## Changes

### Added

- 'Albums (by Artist)' and 'Albums (by Name)' menus
  - Both menus list all albums and appear just below Search.
  - They are enabled by default (opt-out), disable the ones you don't want in the plugin settings.
- 'Subsonic favorites' menu
  - It appears just below Artists (in each library's menu when libraries are browsed separately), and has three entries: Artists, Albums and Tracks, listing what you starred on the server.
  - Albums and tracks come in the server's order (the last one starred first), artists in alphabetical order.
  - Servers that keep two lists (Subsonic and Airsonic have folder-based and tag-based favorites) are merged, without duplicates.
  - It is checked by default, uncheck "Show Subsonic favorites" in the plugin settings to hide it.
- Browse libraries separately
  - A new "Merge libraries" option is checked by default, which keeps the original behaviour.
  - When unchecked, the menu shows one entry for each library so that their albums are no longer mixed together.
- You can now tag albums as Lyrion favorites with the 'heart' icon on the album page, whereas the original plugin only allowed this for songs.
- Albums and songs can also be starred or unstarred as Subsonic/Navidrome favorites, either from the 'More' ('M') page or from the menu of the playing song. That menu also links to the song's album.
- 'More' page ('M' icon) for albums and songs
  - The page shows details such as the artist, album, year, duration and track number (or number of tracks).
  - From there an item can also be played, added to the queue or saved to favorites.
- A new option shows the track number to the left of each track name.
- A new option shows the year after each album name in the menus (album lists, and the second line of tracks). The queue and Now Playing are left alone, because the album name there is what Lyrion sends to Last.fm.
- Playback reporting (opt-in)
  - With "Report playback to the server" checked, Navidrome shows what is playing and counts a play after half the song or four minutes.
  - A second option stops Lyrion from also sending Subsonic tracks to Last.fm, for when the subsonic server already does that, to avoid duplicates.
- API key login, with no username or password, for servers that support it (OpenSubsonic), such as recent Navidrome versions and LMS (which accepts nothing else).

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
- 'Radio' (on genre and artist pages) and 'Refresh lists' never finished answering Lyrion
  - They did their work (start the radio, clear the cached lists), but never sent Lyrion the page to display afterwards, so the request was left open without an answer.
  - They now answer with a short line ('Radio', 'Lists refreshed').
  - Before, in the web interface, 'Refresh lists' opened a page that repeated 'Refresh lists' under a large icon; that page now only shows 'Lists refreshed'.
- A playlist with a comment was shown as "Name - " with nothing after the dash, and it now appears as "Name - comment".
- Cover art addresses changed on every request with token authentication, so the same pictures could be fetched again and again. They now stay the same (idea from [chiangww's fork](https://github.com/chiangww/SqueezeSonic-scrobble)).
- Safeguard Item IDs in requests
  - Album, artist, song, playlist and cover IDs were put into the request address without being encoded, so an ID containing `&`, `#` or a space broke the request.
  - Navidrome, LMS and gonic IDs are made of letters, digits and hyphens, so this was not an issue with them, but other servers may use such characters.
- Items without cover art were requested with an empty ID, and the server answered with an error instead of a picture. They now show Lyrion's 'unknown album' icon.
- Albums without art but with disc tags (disc number or subtitle) left blank thumbnails and a Lyrion timeout.
  - For such albums Navidrome gives each song a "disc cover" ID. If the album has art, the server answers it with the album's picture. If it has none, the server answers with its own placeholder image, in WebP format, which Lyrion's image proxy never manages to process: the request times out and the thumbnail stays blank.
  - The plugin no longer asks the server for pictures through a song's disc cover ID. It uses the album's cover instead, or Lyrion's 'unknown album' icon if the album has none.
  - On an album page the album's cover is known. Anywhere else (search, playlists, favorites, Radio, the 'M' page, the queue after a restart) the plugin first looks up the albums of the songs, once for each album, to know whether they have art. If that lookup fails, the song shows the 'unknown album' icon, so a cover that the server cannot supply is never requested.
- Songs without a cover of their own use the cover of their album.

- Songs played in a format other than the one the server sends
  - Servers do not always answer in the requested format: no transcoder is installed, there is no profile for the format (ogg), or the transcoder always answers in its own format (Ampache sends mp3). Lyrion picks its decoder from the song's format before the stream is opened, so a mismatch played silence without any error.
  - The plugin now asks the server for the headers of the stream first. If the format differs, a warning is logged and the song is played as what the server really sends.
  - The bitrate shown is worked out from the size the server announces, instead of that of the original file (a FLAC transcoded to mp3 showed the FLAC's bitrate). Servers that send no size keep the old value.
  - A warning is logged when the server does not know a song (it used to stop without a trace).
- Radio on servers that fail or have no similar songs
  - Before, the queue was cleared and nothing played; now the queue is left alone and the page says "Radio could not be started" (with the server's message) or "The server has no songs for this radio".
- Streams no longer ask for ICY metadata
  - Lyrion adds `Icy-MetaData: 1` to every remote stream request, but the titles come from the API here, so the plugin now sends `Icy-MetaData: 0`.
  - With Airsonic-Advanced and Subsonic, once a stream had been stopped before its end, the next stream requests hung until Lyrion gave up ("stream failed to open"), and each abandoned request left a thread spinning in the server (Airsonic's CPU reached about 95% after four attempts). Navidrome and gonic ignore the header.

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

## Servers used for testing

| Server | Version | Login used in the tests |
|---|---|---|
| Navidrome | 0.65.0 | username + password (token); also an API key |
| Airsonic-Advanced | 11.0.0-SNAPSHOT | username + password (token) |
| gonic | 0.23.0 | username + password (token) |
| Subsonic | 6.1.6 | username + password (token) |
| Ampache | 8.5.0 | username + password (sent as password; no token); also an API key |
| Supysonic | 0.8.0 | username + password (sent as password; it has no token login) |
| Nextcloud 35.0.4 + Music app | 3.3.1 | username + "API password" created in the Music app (sent as password; tokens are refused, and the account password is not accepted); the same string also works as an API key |

Lyrion 9.1.x with Squeezelite players. "Token" and "password" are the plugin's authentication settings; "API key" sends only the key, with no username.

## (thorough) Testing

The plugin was run on Lyrion 9.1.2 with 60 simulated players against Navidrome 0.65 (~4,000 tracks), gonic 0.23.0 and LMS 3.83.1 (400 tracks each). Only Navidrome was stress tested; gonic and LMS got the functional checks listed under "Other servers".

### Stress tests (Navidrome and Lyrion)

- Browsing
  - Artists, albums and tracks always match what the server reports.
  - 60 clients browsing in parallel (about 26,000 requests done - ~430 per second): no errors nor wrong results.
- Authentication
  - Token, password, API key, and API key with a stored username and password all browse and play.
  - A wrong or missing login shows a clear message.
  - A revoked key lets the current song finish and fails at the next one; a changed password fails until it is updated in the plugin.
- Multiple clients changing settings at once (12 clients saved the settings page about 2,600 times): the credentials stayed intact.
- Favorites
  - 20 players starred and unstarred Navidrome favorites (10,000 times): the labels matched the server afterwards.
  - Several players adding the same song to Lyrion favorites at once creates duplicates - that is Lyrion's behavior, it's not the plugin's fault.
- Media deleted or the subsonic server becoming unavailable while playing/browsing:
  - Files deleted while playing, and albums deleted and restored during rescans: the song is skipped, and there were no errors in the plugin.
  - Navidrome killed, frozen and restarted: the plugin recovers by itself.
  - Proper error reporting (ie. no crash) with invalid HTML, JSON, empty, cut off, reset, various error codes, ...
  - A subsonic server that never answers gives an error after 15 seconds and Lyrion stays responsive.
- Not tested: long runs (memory growth), and testing with a real Last.fm account.

### Other servers

All passed OK except for those different behaviors:

| Check | gonic | LMS |
|---|---|---|
| Browse, search, menus, play an album | OK | OK |
| 'More' page, star and unstar | OK | OK |
| Cover art | OK | OK |
| Authentication | token and password | API key only |

- LMS has no token or password login for Subsonic clients, so we used the API key option.
- LMS refuses even a correct key for a few seconds after about 5 wrong attempts ("Login throttled").
- Playlists (listed, opened and played) work on both servers. Podcasts work on gonic (listed and played); LMS has none.

### Playback reporting

The plugin sends a "now playing" report when a song starts, and a play (with the start time) after half of the song or four minutes; songs under 30 seconds are not reported.

| Server | Song of 40 s played to 26 s | Song skipped after 8 s |
|---|---|---|
| Navidrome | 1 play (12 players and a synced pair playing the same album: 13 plays per song) | not reported as a play |
| LMS | 1 play | not counted |
| gonic | 2 plays | 1 play |

- gonic counts the "now playing" report as a play (checked by calling its `scrobble` call by hand), so every song is counted once more than it should be, including skipped ones.
- Lyrion: the reports are sent by the plugin from Lyrion, once per player; a player synced to another is ignored, so a group counts as one play (Lyrion's own Last.fm scrobbling was not tested).

## Branches

- `main`: all the changes in one place (install from here). Same code as `feat/7-favorites-menu`, plus the missing string and typo of [#10](https://github.com/foobarjo/SqueezeSonic/pull/10).
- `master`: same as original.
- `pr-12-flac-format` ([#12](https://github.com/foobarjo/SqueezeSonic/pull/12)): the base of the branches below.

Fixes, as pull requests to foobarjo/SqueezeSonic (`pr/2` is on `pr/1`, `pr/7` is on `pr/2`; the others are independent):

- `pr/1-fix-saved-tracks` ([#13](https://github.com/foobarjo/SqueezeSonic/pull/13)): saved favorites and playlists keep the track details after cache expiry.
- `pr/2-fix-playback` ([#16](https://github.com/foobarjo/SqueezeSonic/pull/16)): fix the bitrate limit and playback errors. Includes `pr/1`.
- `pr/3-fix-api` ([#14](https://github.com/foobarjo/SqueezeSonic/pull/14)): do not cache errors, encode request values, make cache keys unique.
- `pr/4-fix-menus` ([#18](https://github.com/foobarjo/SqueezeSonic/pull/18)): fix global search, track menu, Radio, Refresh, playlist names.
- `pr/5-fix-covers` ([#19](https://github.com/foobarjo/SqueezeSonic/pull/19)): fix changing cover art addresses, requests for items without cover art, the timeout for albums without art but with disc tags, songs without a cover of their own.
- `pr/6-fix-icy-metadata` ([#15](https://github.com/foobarjo/SqueezeSonic/pull/15)): do not ask servers for ICY metadata in streams.
- `pr/7-fix-format-mismatch` ([#17](https://github.com/foobarjo/SqueezeSonic/pull/17)): play what the server sends when it does not send the requested format. Includes `pr/1` and `pr/2`.

Other changes on top of `pr-12-flac-format`:

- `pr/9-api-key` ([#20](https://github.com/foobarjo/SqueezeSonic/pull/20)): login with an API key.

Features, one per branch, to be merged in this order (each branch includes the ones before it, on top of the fixes `pr/1` to `pr/7` and `pr/9`):

1. `feat/1-track-numbers` ([#21](https://github.com/foobarjo/SqueezeSonic/pull/21)): optional track numbers.
2. `feat/2-album-year` ([#22](https://github.com/foobarjo/SqueezeSonic/pull/22)): optional year after album names.
3. `feat/3-albums-menu` ([#23](https://github.com/foobarjo/SqueezeSonic/pull/23)): optional Albums (by Artist) and Albums (by Name) menus.
4. `feat/4-libraries` (WIP): optional browsing per library ("Merge libraries" setting).
5. `feat/5-playback-report` (WIP): optional playback reporting to the server, optionally leaving Last.fm to it.
6. `feat/6-more-page` (WIP): albums as Lyrion favorites ('heart' icon on the album page), and the "M" page with star/unstar as Subsonic favorites.
7. `feat/7-favorites-menu` (WIP): 'Subsonic favorites' menu below Artists (in each library's menu), with a setting to hide it.
