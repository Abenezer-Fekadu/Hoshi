# Hoshi

An AniList client that also plays anime and opens manga, in the spirit of Mihon
and Saikou.

- **AniList** supplies the titles and keeps your list. Finish an episode or a
  chapter and your list is updated, or later if you are offline.
- **Extensions** supply the episodes and chapters. Each one is a small
  JavaScript file for one website, installed from inside the app. Hoshi comes
  with none.

| Home | Discover | A title |
| --- | --- | --- |
| ![Home](docs/screenshots/home.png) | ![Discover](docs/screenshots/discover.png) | ![A title](docs/screenshots/title.png) |

Built with Flutter as a project for learning how such apps work. Anime plays in
[Lumen Player](https://github.com/Abenezer-Fekadu/lumen-player).

| Platform | State |
| --- | --- |
| Linux | Built and used during development |
| Android | Builds. Not yet tried on a device |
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
computer → Add**, and install **Tsukimi**.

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

Browsing works without an account. Signing in needs a client ID, which is free:

1. Open [AniList's developer settings](https://anilist.co/settings/developer)
   and choose **Create New Client**.
2. Use `https://anilist.co/api/v2/oauth/pin` as the **Redirect URL**.
3. In Hoshi, choose **Connect AniList** and enter the client ID.

To build the ID in, so that nobody has to enter it:

```bash
flutter build apk --dart-define=ANILIST_CLIENT_ID=12345
```

The ID is not a secret. AniList also shows a client secret; Hoshi does not use
it, so keep it out of the project.

## Where things are

| Folder | What it is |
| --- | --- |
| `apps/hoshi` | The app: screens, lists, history, settings, extension manager |
| `packages/tracker_api` | What a catalogue and a tracker are, and the AniList one. Pure Dart |
| `packages/source_api` | The contract every source fulfils. Pure Dart |
| `packages/extension_engine` | Runs extensions in a sandbox, and installs them |
| `extensions` | The extensions, and the index that makes them a repository |
| `tools/practice_site` | The website the first extension scrapes, and a stand-in for AniList |
| `tools/extension_cli` | Checks extensions and builds `extensions/index.json` |

- [How it fits together](docs/architecture.md)
- [Write an extension](docs/writing-extensions.md)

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

The last one runs the real extension against the real practice site. It needs
CMake, a C compiler and Python 3, and works on Linux and macOS.

After changing a table in `apps/hoshi/lib/core/database`, run
`dart run build_runner build` in `apps/hoshi`.

## Using it responsibly

Write extensions for sites that allow it, or whose content you may use: your
own server, public-domain archives, and creators who publish under open
licences. Check a site's terms first, and keep `minRequestIntervalMs` generous.
