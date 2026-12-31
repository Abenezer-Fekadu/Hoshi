# Hoshi

An AniList client that also plays anime and opens manga, in the spirit of Mihon
and Saikou.

**[Website, download and guide](https://lumen-hoshi-web.vercel.app/hoshi/)**

- **AniList** supplies the titles and keeps your list. Finish an episode or a
  chapter and your list is updated, or later if you are offline.
- **Extensions** supply the episodes and chapters. Each one is a small
  JavaScript file for one website, installed from inside the app. Hoshi comes
  with none, and offers three.
- **Local sources**, your own files: CBZ, ZIP, CBR, RAR, EPUB, CB7, 7Z, CBT, TAR and folders of pictures
  for manga, and videos with their subtitles for anime. What your list says you finished is greyed out.
- **Servers in your order**, switched on and off, with languages and DNS over HTTPS.
- **Updates**: what came out lately, a calendar of the week or month, and the news.
- **Play on a TV** with Chromecast or DLNA, and use the phone as the remote.
- **Notifications** for new episodes and chapters, announcements and downloads, also
  while the app is closed on Android.
- **Bookmarks, filters, sorting and auto scroll** for long series.
- **MyAnimeList** as well, or instead. Copy a list from one to the other, or
  export and import it as a file, and choose what goes along.
- **Your list by hand**, too: status, progress, score, dates, notes and more.
- **Search with filters** for genres, themes, years, seasons, length and more,
  and keep the searches you use often.
- **Categories and notes in Markdown** for any title, with a Home you arrange.
- **Characters, voices, staff, trailers and scores** on the page of a title.
- **Favourites**: titles, characters and people, also on your AniList profile.
- **Profiles and stories**: what the people you follow at AniList watch and read.
- **Downloads** in a folder you choose, or with your download manager, and an offline mode.
- **Skips openings, endings, recaps and filler**, where volunteers know them.
- **A PIN or your screen lock, statistics, backups and incognito mode**, for everything or
  for one extension.
- **Eight themes**, each in light and dark, with cards, corners, text, effects and
  vibration to your liking.
- **Storage and permissions** that show what Hoshi keeps and may do, and why.

| Home | Discover | A title |
| --- | --- | --- |
| ![Home](docs/screenshots/home.png) | ![Discover](docs/screenshots/discover.png) | ![A title](docs/screenshots/title.png) |

Built with Flutter as a project for learning how such apps work. Anime plays in
[Lumen Player](https://github.com/Abenezer-Fekadu/lumen-player).

| Platform | State |
| --- | --- |
| Linux | Built and used during development |
| Android | Tried in an emulator, not yet on a phone |
| iOS, macOS, Windows | Set up, never built |

## Try it

You need [Flutter](https://docs.flutter.dev/get-started/install) with Dart 3.13 or
newer.
On Linux, also run `sudo apt install libmpv-dev mpv libsecret-1-dev`.

```bash
flutter pub get
```

Start the practice site, a small website with original art, made to be scraped:

```bash
dart run practice_site:serve
```

In a second terminal, start the app:

```bash
cd apps/hoshi && flutter run
```

Then, in the app: **Extensions → Add repository → Use the practice site on this
computer → Add**, and install **Tsukimi**. In a release build, choose **Add
Hoshi's own extensions** instead. The practice site is only offered in debug
builds.

The practice site also stands in for AniList, with a small list of its own. To
use that instead of the real one, start the app like this and sign in with the
code `practice-token`:

```bash
cd apps/hoshi && flutter run --dart-define=ANILIST_URL=http://localhost:8080/anilist
```

On an Android phone or emulator, run this first so that `localhost` reaches
your computer:

```bash
adb reverse tcp:8080 tcp:8080
```

## Connect AniList

Browsing, categories and notes work without an account. To connect one, people tap
**Connect AniList**, say yes on AniList's page and are back in the app.

For that, the app has to be registered with AniList. Whoever publishes it does
that once, for everybody:

1. Open [AniList's developer settings](https://anilist.co/settings/developer)
   and choose **Create New Client**.
2. Use `hoshi://anilist` as the **Redirect URL**. It leads back into the app.
3. Build with the client ID: set `ANILIST_CLIENT_ID` for `tools/build_apk.sh`,
   and as a variable on GitHub for releases.

The ID is not a secret. AniList also shows a client secret; Hoshi does not use
it, so keep it out of the project.

A copy that was built without an ID asks for one when somebody connects.
Windows, Linux and macOS cannot be led back into the app yet. There, use a
client of your own with `https://anilist.co/api/v2/oauth/pin` as its Redirect
URL. AniList then shows a code to paste.

## Connect MyAnimeList

People can connect MyAnimeList as well as AniList, or instead of it, under
**Settings → Tracking**. With both, Hoshi keeps them up to date together and
shows the list they choose.

Register the app once, as for AniList:

1. Open [MyAnimeList's API page](https://myanimelist.net/apiconfig) and choose
   **Create ID**.
2. Choose **Android** as the **App Type**. "Web" does not work: it needs a
   secret, which an app cannot keep.
3. Use `hoshi://myanimelist` as the **App Redirect URL**, and no other.
4. Build with the client ID: set `MAL_CLIENT_ID` for `tools/build_apk.sh`, and
   as a secret on GitHub for releases. MyAnimeList asks not to disclose it, so
   keep it out of the project.

On Windows, Linux and macOS, use a client of your own with
`http://localhost/hoshi` as its redirect URL. The browser then ends on a page
that does not open; copy its address into Hoshi.

## Extensions

| Extension | What it brings |
| --- | --- |
| Internet Archive | Early cartoons and comics |
| Pepper&Carrot | A free comic by David Revoy (CC BY) |
| Komga | The comics on your own [Komga](https://komga.org) server |
| My server | Your own manga and videos, from [any place that holds files](docs/your-own-server.md) |
| Tsukimi | The practice site, for development |

Most sites need no code: an extension describes where things are in a
`site.json`. It can offer several languages, servers and qualities. Hoshi tells
people about updates, and they decide whether to install them. See
[Write an extension](docs/writing-extensions.md).

Extensions made for Mihon, such as those of Keiyoushi, cannot be installed. They
are Android programs written against Mihon's own code; Hoshi runs scripts, so
that the same extension works on every platform.

## Read and watch your own files

Go to **Extensions → Local sources** and choose the folder you keep them in:

```
My files/
├── One Title/
│   ├── cover.jpg            optional
│   ├── One Title c001.cbz   an archive for each chapter or volume
│   └── Chapter 2/           or a folder with pictures
├── Another Title v01.cbz    loose files belong together by name
└── An Anime/                videos make it an anime
    ├── Season 1/
    │   ├── An Anime - 01.mkv
    │   └── An Anime - 01.en.srt   subtitles of the same name
    └── Season 2/
```

Hoshi looks for changes when it opens; **Scan again** does it right away. Files
never leave your device. Link a title to AniList from its page, or open it from
there, and finished chapters count on your list.

To reach them from every device, put them on
[a server of your own](docs/your-own-server.md).

## Open AniList and MyAnimeList links in Hoshi

On Android, share a title's link to **Open in Hoshi**. To have links open by
themselves, go to **Settings → Tracking → Links** and allow `anilist.co` and
`myanimelist.net` there: Android leaves that choice to you.

## Install and update

Download the APK from the
[latest release](https://github.com/Abenezer-Fekadu/Hoshi/releases/latest) on an
Android phone and open it. `hoshi-<version>.apk` works on every phone. The one with
`arm64-v8a` in its name is a third of the size and right for nearly all current
phones; you can go from one to the other at any time. After that Hoshi looks for new versions itself, shows
what changed since yours, and installs them once you agree, now or later. The notes of every
version are under **Settings → Release notes**.

### Publish a version

1. Raise `version` in `apps/hoshi/pubspec.yaml`. Use three numbers, like `0.2.0`.
2. Describe it under a heading with that number in [CHANGELOG.md](CHANGELOG.md).
   That text is what people see in the app.
3. Push both to `main`.
4. Open [the Release page under Actions](https://github.com/Abenezer-Fekadu/Hoshi/actions/workflows/release.yml),
   choose **Run workflow** and confirm. Pushing a tag such as `v0.2.0` does the
   same. To try it first, switch off **Publish it for everyone**: the APKs are then
   only attached to the run.

GitHub then runs the tests, builds the signed APKs and publishes them with the
notes. It needs these once, under **Settings → Secrets and variables →
Actions**:

| Name | Kind | Value |
| --- | --- | --- |
| `HOSHI_KEYSTORE_BASE64` | Secret | The signing key, as base64 |
| `HOSHI_KEYSTORE_PASSWORD` | Secret | Its password |
| `ANILIST_CLIENT_ID` | Variable | See [Connect AniList](#connect-anilist) |
| `MAL_CLIENT_ID` | Secret | See [Connect MyAnimeList](#connect-myanimelist). Optional |

Keep a copy of the signing key somewhere safe and private. Android only installs
an update signed with the same key, so without it nobody can update.

## Where things are

| Folder | What it is |
| --- | --- |
| `apps/hoshi` | The app: screens, lists, history, settings, extension manager |
| `packages/tracker_api` | What a catalogue and a tracker are, and the ones for AniList and MyAnimeList. Pure Dart |
| `packages/source_api` | The contract every source fulfils. Pure Dart |
| `packages/extension_engine` | Runs extensions in a sandbox, and installs them |
| `extensions` | The extensions in `sources`, what they share in `lib` and `templates`, and what the app downloads: `index.json` and `built` |
| `tools/practice_site` | The website the Tsukimi extension scrapes, and a stand-in for AniList and MyAnimeList |
| `tools/extension_cli` | Starts extensions, checks them and builds the index |
| `tools/server_kit` | Makes a server of a folder with your own files |

- [How it fits together](docs/architecture.md)
- [Write an extension](docs/writing-extensions.md)
- [Your own server](docs/your-own-server.md)

## Tests

```bash
cd apps/hoshi && flutter test
```

```bash
cd packages/tracker_api && dart test
```

```bash
tools/engine_test.sh
```

The last one runs the extensions: Tsukimi against the practice site, the others
against recorded answers. It needs
CMake, a C compiler and Python 3, and works on Linux and macOS.

After changing a table in `apps/hoshi/lib/core/database`, run
`dart run build_runner build` in `apps/hoshi`.

## Using it responsibly

Write extensions for sites that allow it, or whose content you may use: your
own server, public-domain archives, and creators who publish under open
licences. Check a site's terms first, and keep `minRequestIntervalMs` generous.
