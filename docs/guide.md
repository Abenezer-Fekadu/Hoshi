# Guide

How the parts of Hoshi work, for everyone who uses it. The **ⓘ** button on a page of the app
leads to its part here.

- [Home](#home)
- [Extensions](#extensions)
- [Local sources](#local-sources)
- [Servers](#servers)
- [Tracking](#tracking)
- [Downloads](#downloads)
- [Incognito and privacy](#incognito-and-privacy)
- [Backups and storage](#backups-and-storage)
- [Shortcuts in the bar](#shortcuts-in-the-bar)

## Home

Home has what you are in the middle of, and your lists. The button beside *Anime* and *Manga*
opens **Your Home**:

| Tab | What you can do |
| --- | --- |
| Parts | Drag the parts into your order, switch off the rest, show lists as rows or tabs, make categories |
| Titles | Sort your lists, and leave out what has nothing new or has ended |
| Look | Where names are, how many posters are in a row, what is drawn on them |

While something is left out, a chip above your lists says so. Tap its cross to see everything.

## Extensions

Hoshi comes without any sites. An **extension** connects it to one, and a **repository** is a
list of extensions at an address.

1. Open **Extensions → Repositories** and add an address.
2. Tap the globe beside an extension to look at its site first.
3. Tap **Install**. Hoshi shows which sites it may contact. It cannot contact others.

Hold an installed extension for more:

- **Use this extension:** off, Hoshi does not look for titles there.
- **Use on title pages:** off, it is not offered or asked for episodes and chapters on the page of
  a title. You can still look in it directly.
- **Pin to the top:** listed and asked before the others.
- **Always incognito:** what you open there leaves no trace.

### Labels

| Label | What it means |
| --- | --- |
| Needs update | A newer version is there |
| Outdated | The site changed, and some things may not work, or you removed its repository |
| Not working | Its makers say that it does not work at the moment |
| Obsolete | Nobody works on it any more, or its repository dropped it |
| Needs newer Hoshi | It was made for another version of the app |
| Mixed | Most titles are for everyone, some are 18+ |
| 18+ | Only for adults. Shown when you allow that in **Settings → Extensions** |

If an extension does not say who its titles are for, you can set that on its page.

### Searching in all of them

- **Pinned** asks only the extensions you pinned. **All** asks every one.
- **Has results** hides those that found nothing. Switch it off to see which ones that are, and
  which did not answer.
- **Close matches** hides titles that do not have all of your words.

To make an extension yourself, read [Write an extension](writing-extensions.md).

## Local sources

Watch and read files that are already on your device. Choose the folder you keep them in under
**Extensions → Local sources**:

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

- **Manga:** CBZ, ZIP, CBR, RAR, EPUB, CB7, 7Z, CBT, TAR, or folders with pictures.
- **Changes:** Hoshi looks for them when it opens. **Scan again** does it right away.
- **Your list:** link a title to AniList from its page, and finished chapters count there.
- **Privacy:** the files never leave your device. Their names are used to look for covers and
  facts at AniList.

To reach your files from every device, make [a server of your own](your-own-server.md).

## Servers

A site often has the same episode on several servers. **Settings → Servers** decides which one
Hoshi tries first:

- **Order:** drag the ones that work well for you to the top.
- **Switched off:** never tried, neither for playing nor for downloads.
- **Look first for:** subtitled or dubbed.
- **DNS over HTTPS** helps when your provider does not let you find a site. The video player
  makes its own connections and does not use it.

A server appears in the list once an episode offered it. When one does not answer, the next one
is tried.

## Tracking

Connect AniList, MyAnimeList or both under **Settings → Tracking**. When you finish an episode or
chapter, Hoshi updates your list. Without a connection, that happens later.

- **Ask me for each title first:** you decide once for each title.
- **Further along:** a list that is ahead is never set back.
- **Nothing is updated?** Look whether incognito mode is on, and whether something still waits to
  be sent. The same page shows both.

## Downloads

- **Where they are:** in the folder under **Settings → Downloads**, each title in its own.
- **Start in the middle:** hold an episode or chapter and choose *Download from here*.
- **Another app** can download episodes for you. They are then not listed in Hoshi and do not
  play offline there.
- **Offline mode** shows only what is on this device.

## Incognito and privacy

While incognito mode is on, a coloured bar is at the top of every page. Tap it to end it.
It is not in the player and the reader, so that nothing covers what you watch or read.

What you watch and read is then not added to your history and not counted on your list. Changes
you make by hand still are. **The sites you visit can see you as always.**

An extension can also be *always incognito*, while the rest of Hoshi is not.

Under **Settings → Security and privacy** you can lock Hoshi with a PIN or the lock of your
device. Nobody can tell you a forgotten PIN.

## Backups and storage

**Settings → Data and storage** saves your history, lists, settings and extensions to a file, and
restores them. Hoshi also keeps backups by itself.

- Extensions are programs, so only restore a backup you made yourself.
- Sign-ins, the PIN and downloads are not in a backup.
- The same page shows what takes up space, and clears it.

## Shortcuts in the bar

Tap the button of the page you are on again. First it goes back to its first screen, then to the
top, and from there:

| Button | What it does |
| --- | --- |
| Home | Switches between anime and manga |
| Discover | Opens the search |
| History | Goes on with the last title, right where you stopped |
| Extensions | Looks in all extensions |
| Settings | Switches incognito mode |

You can turn this off under **Settings → Appearance → Getting around**.
