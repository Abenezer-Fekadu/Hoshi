# Write an extension

An extension is a folder in `extensions/` with two files. `tsukimi` is a
complete example that covers anime and manga in about 120 lines. `archive` uses
a JSON API, and `peppercarrot` a site that publishes its comic for reuse.

## 1. manifest.json

```json
{
  "id": "example",
  "name": "Example",
  "version": 1,
  "apiVersion": 1,
  "language": "en",
  "types": ["manga"],
  "hosts": ["example.com", "*.example-cdn.com"],
  "minRequestIntervalMs": 500
}
```

- `id` must match the folder name and never change: libraries refer to it.
- `hosts` lists the sites the script may contact. People see it before
  installing.
- `types` can hold `"anime"`, `"manga"` or both.
- `settings` (optional) declares options that the app shows as a form. Types
  are `text`, `url`, `toggle` and `select`; see `tsukimi/manifest.json`.

## 2. main.js

```js
/// <reference path="../hoshi.d.ts" />

registerSource({
  async browse({ listing, type, page }) {
    const response = await http.get('https://example.com/manga', { query: { page } });
    const document = response.document();
    return {
      entries: document.select('.card').map((card) => ({
        id: card.selectOne('a').attr('href'),
        type,
        title: card.selectOne('h3').text,
        cover: card.selectOne('img').absUrl('src'),
      })),
      hasNextPage: document.selectOne('a.next') !== null,
    };
  },
  async search({ query, type, page }) { /* same shape as browse */ },
  async details({ id, type }) { /* title, description, units… */ },
  async pages({ id }) { /* [{ url, headers }] for a chapter */ },
  async streams({ id }) { /* [{ url, label, headers, subtitles }] for an episode */ },
});
```

`extensions/hoshi.d.ts` describes everything you can use, and most editors read
it for completion. There is no `fetch`, `document` or `window`.

## 3. Publish it

```bash
dart run extension_cli:build_index
```

This checks every manifest and writes `extensions/index.json`. Run it after
each change, because the index holds a checksum of the script. To release an
update, raise `version` as well; the app offers it to everyone who has the
extension.

While `practice_site:serve` runs, the repository is at
`http://localhost:8080/extensions/index.json`. On GitHub, use the raw address of
`index.json` (the repository has to be public).

## Obstacles, and how the example handles them

| What you see | What to do |
| --- | --- |
| Images are blank placeholders | Loaded lazily: read `data-src`, not `src` |
| Images or video fail with 403 | Send the header the site expects, usually `Referer`, in `headers` |
| The video address is not in the HTML | Find it in a `<script>` using `rawText` and a regular expression |
| Chapters come newest first | Reverse them; the app expects reading order |
| The page is empty | It is filled in by JavaScript. Look in the browser's Network tab for the JSON request, and call that |

Keep in mind:

- Ids can be anything you can turn back into a request. Paths are a good choice,
  as they survive a change of domain.
- Elements are valid only during the call that produced them. Keep text, not
  elements.
- Selectors are standard CSS, without jQuery extras such as `:contains`.
- `throw new Error('…')` with a clear sentence: people see exactly that text.
- `log(…)` prints to the console of `flutter run`.
