# Write an extension

An extension tells Hoshi how to read one site. Most need no code: you describe
the site in a file, and Hoshi's shared reader does the rest. It covers anime and
manga, sites made of HTML pages and sites with a JSON API.

## Start

```bash
dart run extension_cli:create example https://example.com manga
```

This makes a folder with two files:

| File | What it says |
| --- | --- |
| `extensions/sources/example/manifest.json` | What the extension is: name, version, languages, the sites it may contact |
| `extensions/sources/example/icon.png` | Its picture, square, best 128 pixels wide and at most 30 kB. `build_index` puts it into `index.json`; where that is missing, the app looks for this file next to the index. Without one, it shows the `icon` letter on a colour |
| `extensions/sources/example/site.json` | Where on the site everything is |

Editors such as VS Code complete and check both, because each names its schema
at the top. A third file, `main.js`, is only for what a description cannot say.

See what the app would get, from the real site, as often as you like:

```bash
tools/try_extension.sh example "words to search for"
```

## site.json

```json
{
  "$schema": "../../schema/site.schema.json",
  "baseUrl": "https://example.com",
  "headers": { "Referer": "{base}/" },
  "browse": {
    "url": { "popular": "/manga?sort=views&page={page}", "latest": "/manga?page={page}" },
    "items": ".card",
    "title": "h3",
    "next": "a.next"
  },
  "search": { "url": "/search?q={query}&page={page}" },
  "details": {
    "title": "h1",
    "cover": ".cover img@src",
    "description": ".synopsis",
    "status": ".status",
    "genres": ".genres a",
    "units": { "items": ".chapters li", "date": "time@datetime" }
  },
  "pages": { "items": ".reader img" }
}
```

| Part | For |
| --- | --- |
| `browse` | The popular and the latest titles |
| `search` | Takes over from `browse` whatever it does not say itself |
| `details` | The page of a title. `units` are its episodes or chapters, the first one first. A list with the newest first is turned around |
| `pages` | The images of a chapter |
| `servers` | The places an episode can be watched, if there are several |
| `streams` | The videos of an episode: qualities and subtitles |

`browse`, `search` and `details` can say what is different for one type:
`"browse": { "items": ".card", "anime": { "url": "/shows" }, "manga": { "url": "/comics" } }`.

### Finding a value

On a page, a value is a CSS selector, an optional attribute, and what to do with
it: `"a.title@href | regex:/manga/(\\d+)"`. In JSON it is a path:
`"attributes.title.en"`.

- Without an attribute you get the text. `@href` and `@src` become complete
  addresses. `@raw` and `@html` give the text as written, and the HTML.
- `""` or `"@href"` means the item itself.
- A list is tried in order: `["title.en", "title.ja"]`.
- `"=text"` is that text.

After a `|`, with spaces around it:

| Filter | Does |
| --- | --- |
| `regex:PATTERN` | Keeps the first group, or the match |
| `replace:PATTERN=>TEXT` | Replaces every match |
| `format:/read/{value}` | Puts the value into a text |
| `default:TEXT` | Is used when nothing was found |
| `date:dd/MM/yyyy`, `number` | Reads a date or a number |
| `base64`, `decode`, `html` | Undoes base64 or `%20`, or removes HTML tags |
| `lower`, `upper`, `trim`, `path`, `absolute` | What they say |

You can leave out what is usual. The link is found by itself, and so are images
that load late, the number in "Vol. 2 Ch. 10.5", dates such as "3 days ago" and
"Apr 30, 2026", the words for ongoing and completed, and whether the newest
chapter comes first.

### Asking the site

These work in every part:

| Name | Does |
| --- | --- |
| `url` | The address. `{page}`, `{query}`, `{type}`, `{language}`, `{id}`, `{server}`, `{offset}` and `{settings.name}` are filled in. Default: `{id}` |
| `form`, `json` | Sends a form or JSON, with POST |
| `headers` | Headers for this request |
| `read: "json"` | The answer is JSON. Can also stand at the top, for the whole site |
| `script` | A regular expression. Its first group is JSON inside the page |
| `follow` | Goes on to another page first, such as `"iframe@src"` |

Cookies are kept between requests while the extension is in use.

### Servers and qualities

```json
"servers": {
  "items": ".servers button",
  "id": "@data-player",
  "name": "",
  "audio": "@data-audio",
  "language": "@data-lang"
},
"streams": {
  "url": "{server}",
  "script": "sources = (\\[.*?\\]);",
  "items": "",
  "file": "file",
  "label": "label"
}
```

The app lists the servers and qualities in the player. It remembers the choice
for the next episode, passes over servers that do not answer, and uses the same
order for downloads. So keep `name` the same between episodes, and leave picking
a quality to the app. With an empty `"streams": {}`, every `.m3u8` and `.mp4`
address on the page is taken. An `.m3u8` that lists several qualities needs only one
entry: the app reads them itself, for the player and for downloads.

### Release dates

People see them next to each chapter and episode. In a script, give `date` just as the
site writes it: "2026-04-30", "Apr 30, 2026", "30 April 2026", "3 days ago" and
"yesterday" are all understood. Where the day could be the month, as in "04/05/2026",
write it as "2026-05-04" yourself.

People can switch servers off, put them in an order and keep to some languages
in **Settings > Extensions > Servers**. The app knows a server by its `name` and lists it
there once it was met. `language` is the code of what is spoken or, with
subtitles, written. Leave it out when the site does not say; such servers are
always offered.

### Filters

What the site can be narrowed down by. The app draws it, and adds what was chosen
to the address of `search`:

```json
"filters": [
  {
    "key": "genre",
    "title": "Genres",
    "param": "genre[]",
    "excludeParam": "without[]",
    "options": { "url": "/browse", "items": ".genres input", "value": "@value", "label": "@title" }
  },
  { "key": "order", "title": "Order", "kind": "one", "options": [{ "value": "new", "label": "Newest" }] }
]
```

| Part | For |
| --- | --- |
| `kind` | `many` of the options, which is usual, `one`, a `toggle` or `text` |
| `options` | A list, or where they are on the site |
| `param` | The name in the address, if it is not the `key` |
| `excludeParam` | The name for what is left out. Without it, nothing can be |
| `join` | `","` gives `genre=a,b` instead of `genre=a&genre=b` |
| `type` | `"anime"` or `"manga"`, if it is only for one |

Search can be asked with filters and no words, so its address has to work with an
empty `{query}`. In a script, `filters()` says what there is, and `search()` gets
what was chosen. `sources/komga` does it that way.

### Links

```json
"links": { "manga": "^/manga/[\\w-]+" }
```

A regular expression for the address of a title, after the host. Its first group,
or else the match, has to be the `id` that the lists give. When somebody pastes a
link, the app opens the title. In a script, this is `locate()`.

### Languages

List them in the manifest, and use `{language}` in `site.json`:

```json
"language": "all",
"languages": ["en", "fr", "pt-br"]
```

The app asks which one when people install the extension, and lets them change it
later. If the site has other names for them, add
`"languageCodes": { "pt-br": "pt_BR" }`. If each has its own address, `baseUrl`
can be `{ "en": "https://…", "fr": "https://…" }`.

### Sites that are made alike

Many sites run on the same software. Describe that once in
`extensions/templates/name.json`; every site then only says what is different:

```json
{ "template": "name", "baseUrl": "https://another.example.com" }
```

`null` takes something out that the template has. A repair in the template
repairs all of them. `sources/tsukimi` is made this way, for both types, with
servers and three languages.

## main.js, for the rest

Beside a `site.json`, a script can replace one part and keep the others:

```js
/// <reference path="../../hoshi.d.ts" />

registerSource({
  ...site,
  async pages({ id }) {
    const response = await http.post('https://example.com/api', { json: { id } });
    return response.json().images.map((url) => ({ url }));
  },
});
```

Without a `site.json`, it does everything. `archive` and `peppercarrot` are
examples. `extensions/hoshi.d.ts` describes all you can use, and most editors
read it. There is no `fetch`, `document` or `window`.

## manifest.json

- `id` is the name of the folder. Never change it: libraries refer to it.
- `hosts` lists the only sites the extension may contact. People see it before
  they install.
- `types` can hold `"anime"`, `"manga"` or both.
- `settings` declares what people can set, and only the extensions that declare
  something have settings: `text`, `url`, `toggle` and `select`. Declare only what
  the site supports and your extension uses. Languages belong in `languages`, and
  see below for what every anime extension gets by itself. With
  `"secret": true`, a `text` is hidden while it is typed and left out of backups.
  Use that for keys and passwords.
- `"qualities": false` is for anime sites whose videos never come in several
  qualities. The app then has no setting for it.
- `status` puts a label on the extension: `"outdated"` when the site changed and something
  does not work until the next version, `"broken"` when it does not work, and `"obsolete"` when
  nobody works on it any more. `statusNote` says more, in a sentence. The app reads both from
  the repository, so they need no new `version`. Remove them when it works again. The app
  itself adds "Needs update", "Needs newer Hoshi" and, for one that its repository dropped,
  "Obsolete".
- `website` is the page that people can look at before they install it. Without one, the app opens
  the first of `hosts`. It has to begin with `https://`.
- `content` says who the titles are for: `"everyone"`, `"mixed"` when some are 18+, or
  `"adult"`. Only people who ask for the last kind see it. Add `"adult": true` to it for
  versions of Hoshi before 0.14.

### Settings that many sites need

In `manifest.json`:

```json
"settings": [
  { "key": "cleanTitles", "type": "toggle", "title": "Remove versions from titles",
    "description": "Such as (Official)", "default": false },
  { "key": "titlePattern", "type": "text", "format": "regex", "title": "Also remove from titles",
    "description": "A regular expression" },
  { "key": "quality", "type": "select", "title": "Image quality", "default": "high",
    "options": [{ "value": "high", "label": "Sharp" }, { "value": "low", "label": "Saves data" }] }
]
```

And what they do, in `site.json`:

```json
"cleanTitles": [
  { "setting": "cleanTitles", "pattern": "\\((Official|Doujinshi)\\)" },
  { "pattern": "{settings.titlePattern}" }
],
"pages": { "url": "{id}?quality={settings.quality}", "items": ".page img" }
```

`{settings.name}` works in every address, and in a field after `format:`. In a
script, use `settings.name`. A toggle is the text `"true"` or `"false"`.

A site with several addresses, and one that has its titles in several
languages:

```json
"settings": [
  { "key": "domain", "type": "select", "title": "Preferred domain", "default": "example.si",
    "options": [{ "value": "example.si", "label": "example.si" }, { "value": "example.org", "label": "example.org" }] },
  { "key": "titles", "type": "select", "title": "Titles in", "default": "romaji",
    "options": [{ "value": "romaji", "label": "Romaji" }, { "value": "english", "label": "English" }] }
]
```

```json
"baseUrl": "https://{settings.domain}",
"browse": { "items": ".card", "title": { "by": "titles", "use": { "romaji": "@data-jp", "english": ".name" } } }
```

Put every domain into `hosts`. `by` works for any field, also as one of a list.

### What anime extensions get by themselves

Do not declare these. The app shows them under "Playing" in the settings of the
extension, and uses them for the player, for downloads and on a TV:

| Setting | Is there when |
| --- | --- |
| Quality to begin with | Unless the manifest says `"qualities": false` |
| Look first for: subtitled, dubbed or original | There is `servers` |
| Kinds to use | There is `servers`. It goes by their `audio` |
| Servers: their order, and which are off | There is `servers`. They are listed once an episode was played |

Fillers are marked in every extension, and clearing cookies and cache is in the
menu of each. For what only your site has, such as HLS links or AV1, declare a
`toggle` and use it in `main.js`.

## Publish it

```bash
dart run extension_cli:build_index
```

This checks everything and writes `extensions/index.json` and
`extensions/built`, which the app downloads. When something changed that people
already have, it asks for a higher version. Give it one, for every extension that
needs it, with a line about what changed:

```bash
dart run extension_cli:build_index --bump "Search works again"
```

The app then tells people about the update and shows them that line. They choose
between updating and keeping what they have.

While `practice_site:serve` runs, the repository is at
`http://localhost:8080/extensions/index.json`. On GitHub, use the raw address of
`index.json`; the repository has to be public.

## Obstacles

| What you see | What to do |
| --- | --- |
| Images or video fail with 403 | Send the header the site expects, usually `Referer`, in `headers` |
| The video address is not in the HTML | It is in a script: use `script`, or an empty `streams` |
| The player is a page of its own | `"follow": "iframe@src"` |
| The page is empty | JavaScript fills it in. Find the JSON request in the browser's Network tab, and use that with `read: "json"` |
| A selector is refused | Only standard CSS works, without extras such as `:contains` |

In a script, elements are valid only during the call that produced them, and
`throw new Error('…')` shows people exactly that text. `log(…)` prints while you
try the extension.
