# How it fits together

```
apps/hoshi ──► packages/extension_engine ──► packages/source_api
     │                                              ▲
     └───────► packages/tracker_api ────────────────┘
```

Arrows mean "depends on". `source_api` depends on nothing, so everything else
can change without touching the contract.

## Titles from one place, episodes from another

`tracker_api` has two contracts:

- `Catalogue` knows about titles: shelves, search, details. No account needed.
- `Tracker` keeps somebody's list: status, progress and score.

`AniList` is both; `MyAnimeList` is only a `Tracker`. The app reaches them through `catalogueProvider` and
`trackersProvider`, in `core/tracking`. For somebody without an account, `DeviceList` is a
`Tracker` as well: it keeps the list in the `ListedTitles` table.

An extension has never heard of AniList, so opening a title goes like this:

1. `sourceTitleProvider` looks in the `Links` table for a title that this
   extension was matched with before.
2. If there is none, `findAtSource` searches the extension for each name of the
   title and compares the results. Numbers have to agree, so season 2 is never
   taken for season 1, and a doubtful match counts as none.
3. The match is saved. "Wrong title?" replaces it with the person's choice.

## Keeping the list up to date

1. The library reports a finished episode or chapter to `ProgressSync`.
2. It writes the number to the `PendingUpdates` table, then tries to send it.
   Without a connection the row stays, and is tried again when the app opens or
   comes back.
3. Before sending, it asks the tracker where the list is now. `advance` in
   `progress_rules.dart` decides what to change. It only ever moves forward, so
   rewatching an old episode does not undo anything.

Sign-ins are kept in the system's keychain, not in the database. An AniList
sign-in lasts a year and cannot be renewed; after that Hoshi asks again. One at
MyAnimeList lasts up to a month, and `SignInNotifier.withToken` renews it when
it is over. Requests at the same time share one renewal.

What somebody sets by hand ends at what is out: `CatalogMedia.lastAt` says how far
that is, and `isOutAt` whether a title can be completed. When nobody says what is
out, as with most manga, nothing is held back. `ReleaseProgress` turns the same
numbers into what posters, the title's page and the list window show. Watching or
reading something in the app is proof that it exists, so `ProgressSync` has no
such limit.

## Searching

`SearchFilters` in `tracker_api` is everything that can be asked for. To add a
filter, add a field there, its argument in `searchArguments`, a control in
`filter_sheet.dart` and its words in `filter_words.dart`. AniList takes a null as
"has no value", so filters that are not used are left out of the request.

## More than one tracker

`mainTrackerProvider` is the one whose lists are shown: the one chosen in
Settings, or the first that is connected. The others are kept in step:

- `ProgressSync` tells every connected tracker what was watched and read.
- `OtherLists` carries over what the person changes by hand. `carryOver` in
  `progress_rules.dart` decides what: a list that is further along is never set
  back.
- A title that is private on AniList is not sent to MyAnimeList, which would
  show it to everybody.

AniList identifies every title in the app, so titles it does not have are left out
of a MyAnimeList list.

Two lists that differ to begin with are only brought together when the person asks
for it. `ListTransfer` first compares them (`TransferPlan`), and then sends one
title after the other at the tracker's `pace`. `catchUp` in `progress_rules.dart`
decides about each: a list only gets what it does not have or moves forward. That
is also why doing it again continues one that was cut short. `TransferChoices` is
what the person picked in `transfer_sheet.dart`: kinds, statuses, titles, fields, and
whether a title on both lists moves forward, is overwritten or is left alone. `ListFile` reads and
writes the same as MyAnimeList's XML.

## Adding another tracker

1. Implement `Tracker` in `packages/tracker_api`, next to `src/anilist` and
   `src/myanimelist`. Pass the token along with each request; the app stores it.
2. `idOf` returns the tracker's own number for a title. AniList supplies
   MyAnimeList numbers too, in `MediaIds.mal`. For others, add a field there and
   to the `Links` table. Numbers always go with a `MediaType`, as some trackers
   count anime and manga separately.
3. Add it to `trackersProvider`. It then appears in Settings.
4. Add its client ID to `_builtInClientIds`, `hoshi://<id>` to
   `AndroidManifest.xml`, and how to register to `_ClientIdForm`.

## Signing in

1. `SignInReturn.begin` stores which tracker was asked, when, and a secret made
   up for this sign-in, and opens the tracker in the browser.
2. The browser is sent to `hoshi://anilist#access_token=…` or
   `hoshi://myanimelist?code=…`. Android and iOS open the app with that link,
   and `router.dart` hands it to `SignInReturn` without keeping it.
3. `SignInReturn` only accepts it if the person asked to sign in to that tracker
   shortly before. Any web page can open such a link, and would otherwise sign
   people in to an account that is not theirs.
4. `Tracker.signIn` turns it into credentials. MyAnimeList only does so for
   whoever knows the secret (PKCE).

## Profiles and stories

What people do is not part of `Tracker`, as not every service has it: `Profiles` and
`Community` in `tracker_api` are for those that do. AniList has both, MyAnimeList only
the first. `core/tracking/stories.dart` groups activities by person and remembers, on this
device, which were seen.

## Home and lists

`homePartsProvider` in `core/home_sections.dart` gives the parts of Home in the
person's order: what they are in the middle of, the tracker's lists, what is
saved, and categories of their own. `titlesOf` finds the titles of any of them. Lists
of their own are the `Categories` table. A title in one also gets a row in
`Titles`, so that it can be shown without its extension or a connection. Titles
of the catalogue have `catalogueId` as their source.

## Opening a chapter, step by step

1. `ReaderPage` watches `pagesProvider`, which asks `sourceProvider` for a
   `MediaSource`.
2. `sourceProvider` reads the installed extension from the database and starts
   a `JsMediaSource` with its own QuickJS runtime. It stays running.
3. `JsMediaSource.pages()` calls `pages({ id })` in the script.
4. The script calls `http.get(...)`. That goes to `HttpBridge` in Dart, which
   checks the address, waits its turn, and returns the text.
5. The script queries the HTML through `HtmlBridge` and returns plain objects.
6. The JSON is checked field by field and becomes `RemoteFile`s for the reader.

Any failure arrives as a `SourceException` with a message fit to show.

Zooming a strip is `StripZoom`: it gives the list as much room as can be seen of it, so that the
list itself goes on scrolling to its ends. `PageColors` is one filter over all pages, and
`EditedImage` the base of whatever changes a page itself (cropped, cut in two).

The reader keeps a list of chapters, puts a `ChapterJoin` between them, and adds the next
or the one before while the person comes near. It drops those far away.

## Playing an episode

Lumen Player does the playing; Hoshi tells it what to play and remembers how far
you got. All of that is in `features/player`:

- `episode_playlist.dart` gives Lumen every episode of a title by name only.
  Lumen asks for the actual video just before it plays one, and the extension is
  called then, because such links often expire.
- `player_page.dart` sets Lumen's colours and options, adds servers, qualities and
  versions as `LumenMenu`s, goes on to another server when one fails, and saves progress to the library.
- `desktop_engine.dart` lets Lumen run on Linux and Windows, on mpv. Elsewhere
  Lumen uses the system's own player.

The version of Lumen is fixed by `ref` in `apps/hoshi/pubspec.yaml`. To use a
newer one, change it to that commit. To work on both projects at once, put this
in a file named `pubspec_overrides.yaml` in the top folder:

```yaml
dependency_overrides:
  lumen_player:
    path: ../lumen-player/packages/flutter
```

"Find subtitles online" is Lumen's. It sends the title to two public services of
Stremio, and only when someone opens that search.

`core/sources/episode_facts.dart` knows where openings, endings and recaps are (AniSkip)
and which episodes are filler (the pages of MyAnimeList), by the number at MyAnimeList. Answers are kept
for a week. `openUnit` leaves out what the person does not want, so the player, the
television and downloads all pass over the same episodes.

`core/sources/episode_notes.dart` knows what each episode is about: what the extension
says (`image`, `description` and `minutes` of a unit), then ani.zip, then the pictures and
names at AniList. The list of episodes and the player show it, and neither waits for it:
`player_page.dart` hands it to Lumen with `describe` while the video plays.

## On a television

`core/cast/tv.dart` is all that the rest of the app knows about televisions; behind it
is `dart_cast`, which speaks Chromecast and DLNA. A television cannot send the headers
that many sites ask for, so the video goes through this device, which has to stay on
and in the same Wi-Fi. `CastController` finds the video as the player does, with the
same order of servers, and saves progress. While a television is linked, `PlayerPage`
shows `TvPage`, a remote control, instead of Lumen. On Android, `CastKeeper.kt` keeps
the app running meanwhile.

## Servers and names of sites

`ServerChoice` in `core/sources/video_choice.dart` puts the servers of an episode in the
person's order and leaves out what they switched off, by name, for every extension.
Names are learned from episodes that were opened.

`SiteNames` in `core/net/names.dart` finds the address of a site over HTTPS, always or
only when the usual way fails. Everything that uses `newClient` goes through it. The
players make connections of their own and do not.

## The person's own files

`LocalSource` in `core/local` is a `MediaSource` like an extension, with the id
`@files`, so the screens treat both alike. Behind it:

1. `Folders` lists what is in the chosen folders. On Android, that is the system's
   own folder dialog and `Folders.kt`, and the app can read nothing else.
2. `indexFiles` makes manga and chapters out of the names, and `indexVideos` in
   `episode_index.dart` anime and episodes. It touches no files, so
   every naming habit it knows has a test. A file for a whole volume has no chapter
   number, so that reading it does not count as one chapter.
3. `LocalLibraryNotifier` stores that index, looks for changes when the app needs
   it, and takes out covers. `OriginalCovers` then looks for the published ones in
   the catalogue by the name of the folder, and keeps them as files. It only believes
   a very similar name, or a link the person made.
4. `Unpacker` takes pages out of an archive in an isolate, one after the other. The
   reader starts with the first and waits for the rest through `ArrivingImage`.

A title is identified by the name of its folder and a chapter by its path below the
chosen one, so progress survives moving the folder. Anime have `anime/` before that name,
because a manga and its anime often share one. Of several seasons in a folder only the
first has episode numbers: on a list, the others are titles of their own.

`matchNames` in `list_match.dart` finds which title of the tracker's list a folder is,
if only one has that name. Chapters and volumes that are read there are then shown as
read (`isTracked`), without writing anything to the history.

Solid RAR files larger than their dictionary (often 32 MB) and files with a
password cannot be opened. On macOS, the folder has to be chosen again after a
restart. On iPhones, files go into Hoshi's folder in the Files app.

## New episodes and chapters

`core/releases` looks for them:

1. While the app is open, `ReleaseKeeper` copies what the person follows
   from their list to the `Follows` table.
2. `ReleaseCheck` asks the catalogue about broadcasts, 50 titles at a time, and
   extensions about chapters, those that waited longest first. It compares with
   `ReleaseMarks`. The first look at a title takes note, and writes down what came out
   in the last two weeks as something that was seen.
3. What is new goes to `Releases`, which Updates shows, and to
   `Notifications`. Somebody who asks for a check gets one for everything they follow,
   but notifications only for what they want to be told about.

`NoticeBoard` in `tracker_api` is what a tracker has to tell; AniList has one.
MyAnimeList does not offer notifications to apps, so `MyAnimeListNews` reads its public
news. `checkForNotices` runs in the same round and keeps what it found in `Notices`.
Something older than the setting is listed, but not announced.

`CalendarView` is both the calendar of its own and the one in Updates. It (`calendar.dart`) asks AniList for broadcasts. Nobody announces chapters,
so `expectedNext` works out the next one from the dates of the last ones, which
extensions are asked for once in some hours.

What was seen is marked in one place. `NewUnitsPage` calls `markAllSeen`, and `MarksSeen`
in the router calls `markTitleSeen` for whatever shows one title. Both also take back the
notifications of the system.

On Android, WorkManager starts `releaseWorker` for this without a screen, in an
isolate with a database connection of its own. Elsewhere, and while the app is open,
`ReleaseKeeper` does it. Whoever comes second finds nothing left to announce.

## The list of a title

`UnitList` shows what `unit_outline.dart` works out without any widgets: filters, the
order, numbers that are missing, and when to expect the next chapter. `UnitView` is how
the person wants it: for a title if they changed it there, or else for all of its kind. `UnitActions` is what
can be done with one of them, by sliding, holding or a button.

## About a title

`core/tracking/title_extras.dart` finds the other parts of a series at AniList, in the order
they came out, and songs and news with `MyAnimeListPages`, which reads
the pages of the site: its interface for apps does not have them, and Jikan, which had,
closed in 2026. If the site changes, `myanimelist_pages_test.dart` shows what is expected. Each part of the page is a `Fold`, which
builds and asks for what is in it only once it is open.

`title_pictures.dart` finds pictures for titles that were stored without one, such as in the
history.

## Categories and notes

`TitleShelf` shows both on the page of a title. `NoteRepository` keeps one note for a
title, whichever page it was written on: under the number of the catalogue if the title
is linked to it, or else under the extension. `markdown_edit.dart` has what the buttons
of the editor do, without widgets. Pictures in a note only come from https addresses.

## Web pages

`openWebPage` shows a page inside the app where `webview_flutter` works, and otherwise in
the browser. Sites may send it to an address without HTTPS, so
`network_security_config.xml` allows those; the page shows an open lock. Such a page cannot open other apps, and extensions never see its cookies.

## The log

`AppLog` has the last thousand lines in memory: `debugPrint`, errors that nobody
caught, and requests if the person wants them. It writes to files only when asked, and
nothing sends them anywhere. `withoutSecrets` takes out what gives access to an
account; requests are written down without their query.

## Downloads

`core/downloads` keeps one row for each episode or chapter, and the queue is
those rows in order. `DownloadService` works through it, continues half-finished
videos where the site allows it, and picks up again after a restart. The player
and the reader ask for a finished download before they ask the extension.
Downloads stop while the app is closed.

`hls.dart` reads streams that come in pieces (`.m3u8`): which qualities there are, and
which pieces. A download of one is those pieces and a small playlist of its own that
names them. Live and protected streams are refused. `versions` asks for the qualities
of an episode, and `showQualitySheet` lets the person choose.

What "the next" ones are is up to `unitsToDownload`, which begins at `placeIn`, like the
large button of a title. Both need the units in reading order, so `inReadingOrder` turns
the lists of extensions around that begin with the newest, by numbers it reads from the
names where there are none. The cover of a title is saved
as `cover.jpg` next to its chapters and goes with the last of them.

`places.dart` knows the folders to choose from. `DownloadService.moveTo` copies everything
first, then changes the rows and deletes the old files, so stopping halfway loses nothing.
`other_app.dart` gives the link of an episode to a download manager instead; the
names of those apps are in the Android manifest too, or Android would hide them.

## Without a connection

`offlineProvider` says whether the app is offline, and whether the person chose that.
Every request goes through `newClient`, and its `OfflineGuard` refuses them all while
offline, so no feature can forget to ask. Pages of titles are then put together from
what was downloaded.

## Pictures

`core/widgets/image_store.dart` has one store for covers and one for pages, so a
slow chapter does not hold up the covers. A request without an answer is given
up after 15 seconds and tried again.

`core/cache` measures what is kept only to be quicker, clears it, and keeps to the
person's limits: `Caches.trim` runs shortly after the app opens or comes back. Another
kind of cache gets a value in `CacheKind`.

## Favourites

`FavouriteSync` keeps them in the `Favourites` table and in step with a tracker that is
a `FavouriteKeeper`. A change is written down first (`adding`, `removing`) and sent
after, so it also works without a connection. AniList can only turn a favourite around,
so `setFavourite` asks how it is before. Without such a tracker, or when the person does
not want to share them, they stay `here`.

## Statistics

`core/statistics.dart` does the sums, without any widgets, so that they can be
tested. Totals come from the tracker's list; activity comes from the progress
stored on this device, by the day each episode or chapter was last open.

## The history

The history is the `Progress` table, by when something was last open. Clearing it can
keep what is finished: such rows get the time zero, which the history and the
statistics by day leave out.

## Backup and privacy

A backup (`core/backup`) is a file with the library, lists, history and
settings, or the `BackupPart`s that were chosen. It leaves out accounts and downloads.
`KeptBackups` makes one by itself every week or day and before each restore, and keeps
five in the app's own folder. While incognito is on, playing
and reading leave nothing in the history or on the tracker; changes made by hand
still count. `AppPreferences.isPrivate` says so for a source, because people can have that
for single extensions too. A PIN is kept in the keystore as a salted hash (`pin.dart`), which also counts
wrong tries. Hiding the content and the lock are in
`core/privacy` and, on Android, in `MainActivity`.

## Permissions

`core/permissions` asks Android what it allows (`Permissions.kt`) and opens the page where
that is changed. The app works without any of it.

## Links

`app/links.dart` turns an address of anilist.co or myanimelist.net into a page of
the app. `MalLinkPage` asks AniList which title a MyAnimeList number is. Android
delivers shared text and opened links as the same kind of address.

## Updating the app

`core/updates` asks GitHub for the project's releases when the app opens or comes
back, at most every six hours. A new version is announced once, and stays marked
on the Settings tab. After an update, the notes since the version that ran before
are shown.

Each version has one APK for every phone and a small one for each kind of processor.
`Release.parse` picks the small one that fits. All of them have the same version code
(`tools/build_apk.sh`), so people can go from one to another. Hoshi 0.16 and older take
the first APK that GitHub lists, so the one for every phone has to stay first.

`InstallNotifier` downloads it, goes on where it was interrupted, and keeps it in the
app's own folder until it is installed or deleted. Meanwhile a notification shows how far
it is; on Android that notification belongs to a service, or the system would stop the
download in the background. The service ends with the app.

The APK must match the SHA-256 that GitHub lists for it. `MainActivity` then
opens Android's own installer, which asks the person and refuses anything not
signed with the same key. On other systems the button opens the download page.

## Look and motion

One dock floats over every main screen, and covers colour the page behind them.
To keep it consistent, use what is there:

| Need | Use |
| --- | --- |
| Something to tap | `Pressable` |
| A surface that floats | `FloatingPanel`, `FloatingIconButton` |
| A choice of two or three | `PillSwitch` |
| A question or short form | `showFloatingSheet` |
| A page about one title | `TitleScaffold` |
| A cover that flies to the next page | `CoverFlight` |
| Content arriving | `Entrance`, or `Skeleton` while it loads |
| A duration or curve | `Motion`, which also respects "reduce motion" |

`CardStyle` is a theme extension with the shape of cards and the effects that are on. Ask
it with `CardStyle.of(context)`, and use `context.corner(20)` for corners. Everything that
can be felt goes through `Haptics`.

## Why JavaScript

Flutter apps are compiled ahead of time, so they cannot load new Dart code.
Mihon can install Android packages, but only on Android. A script in an
embedded engine works the same on every platform.

## What an extension is made of

What people download is one script and a manifest. The script is put together by
`extension_cli:build_index`:

```
extensions/lib/site.js            reads any site from a description of it
extensions/templates/<name>.json  what sites of one kind have in common
extensions/sources/<id>/site.json the site itself, on top of its template
extensions/sources/<id>/main.js   code, for what is left
        └──► extensions/built/<id>.js and extensions/index.json
```

So the app needs to know nothing about descriptions, and an extension keeps
working as it was tested until its next version. Since a change in the shared
parts changes every extension, `build_index` insists on a higher version for
each one that came out different.

Languages, servers and qualities are part of the contract and not settings that
an extension declares, so that the app can offer them the same way everywhere.
`PlayingSettings` offers them for one extension too: `ServerChoice.of`,
`qualityFor` and `audioFor` put that before what is set for all. An app
from before 0.4.0 can run these extensions too: it takes the first server and
English.

Filters are the extension's own, because every site has others. `filters()` says
what there is, the app draws it, and the choices go back into `search()`.
`LinkFinder` asks an extension about a pasted link only if the link's host is one
that the extension may contact.

A new kind of setting must not be a new `SettingType`: apps before 0.12.0 refuse a
whole repository over one. That is why a key is a `text` that is marked `secret`.
`BackupService` leaves those out, along with covers that need them.

`orderedExtensionsProvider` has the extensions for anime or for manga in the person's order for
those, the pinned ones first. It decides who is asked first. `ExtensionCache` remembers which
sites each has its pictures from, to clear only those. `ContentRating` is what an extension says about its titles: those for adults
are listed only for whoever wants them, and mixed ones carry a mark.

An update is never forced. `newUpdatesProvider` leaves out versions the person
has turned down, and `announceExtensionUpdates` mentions each only once.

## What an extension cannot do

- Contact a host that is not in its manifest or its settings. Redirects are
  checked as well.
- Read files, or see other extensions.
- Run for more than 3 seconds without a pause, or use more than 64 MB.
- Be replaced by a repository other than the one it came from.

Downloads must match the SHA-256 in the index, and indexes must use HTTPS
unless they are on your own network.

Two limits worth knowing: the app itself loads images and videos, from whatever
address the extension returns; and the checksum comes from the repository, so
it proves the file is intact, not that its author is trustworthy.

## Inside the app

```
lib/app        theme, routes, navigation frame
lib/core       database, preferences, sources, tracking, shared widgets
lib/features   one folder per screen
```

A feature may use `core`. State is in Riverpod providers; the database (Drift)
is the only store, and screens watch it, so a change appears everywhere.

## Common changes

| To… | Change |
| --- | --- |
| Add a setting | `core/preferences/settings.dart`, then `features/settings` |
| Add a theme | `Look` in `app/theme.dart`: four colours for light, four for dark. `theme_test.dart` checks that text stays readable |
| Store something new | `core/database/database.dart`: add it, raise `schemaVersion`, write a migration |
| Add a field to titles | `source_api/lib/src/media.dart` and `extensions/hoshi.d.ts` |
| Teach every site description something new | `extensions/lib/site.js`, `extensions/schema/site.schema.json` and `site_reader_test.dart` |
| Give extensions a new function | `prelude.dart`, `JsMediaSource._start` and `hoshi.d.ts` |
| Break the contract | Raise `sourceApiVersion`. Old extensions are then refused with a clear message |

## Not done yet

- Extensions run on the UI thread. Very large pages could cause a stutter; the
  fix is to run `JsMediaSource` in an isolate.
- Videos in the player do not use DNS over HTTPS.
- Another download manager was never tried on a real phone, and neither was the shared
  Downloads folder on Android 11 and later.
- Casting was only tried with a stand-in for a DLNA television.
- Cookies are not kept between requests, so sites with a login do not work.
- On desktops, the code of a tracker has to be pasted: the app cannot
  receive it by itself yet.
- No downloads while the app is closed. Notifications come while it is closed on
  Android only.
