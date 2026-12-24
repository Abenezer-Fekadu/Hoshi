/// <reference path="../hoshi.d.ts" />

// Tsukimi: one extension that offers both anime and manga.
//
// Ids are URL paths ("/manga/moth-hour"), so any page can be reopened from its
// id alone, even if the person changes the site address later.

const baseUrl = settings.baseUrl.replace(/\/+$/, '');

// Chapter images and videos are refused without this header.
const headers = { Referer: baseUrl + '/' };

async function open(path, query) {
  const response = await http.get(baseUrl + path, { query });
  return response.document();
}

function parseList(document, type) {
  return {
    entries: document.select('.grid .card').map((card) => ({
      id: card.selectOne('a').attr('href'),
      type,
      title: card.selectOne('.card-title').text,
      cover: card.selectOne('img').absUrl('src'),
    })),
    hasNextPage: document.selectOne('.pagination a.next') !== null,
  };
}

/** Reads <dt>Status</dt><dd>Ongoing</dd> style lists into an object. */
function parseFacts(list) {
  const names = list.select('dt');
  const values = list.select('dd');
  return Object.fromEntries(names.map((name, i) => [name.text, values[i].text]));
}

registerSource({
  async browse({ listing, type, page }) {
    return parseList(await open('/' + type, { sort: listing, page }), type);
  },

  async search({ query, type, page }) {
    return parseList(await open('/search', { q: query, type, page }), type);
  },

  async details({ id, type }) {
    const article = (await open(id)).selectOne('.detail');
    const facts = parseFacts(article.selectOne('.facts'));

    const units = article.select('.unit').map((unit) => {
      const link = unit.selectOne('a');
      return {
        id: link.attr('href'),
        title: link.text,
        number: Number(link.text.match(/[\d.]+/)[0]),
        publishedAt: unit.selectOne('time').attr('datetime'),
      };
    });

    return {
      id,
      type,
      title: article.selectOne('h1').text,
      cover: article.selectOne('.cover').absUrl('src'),
      description: article.selectOne('.synopsis').text,
      author: facts.Author ?? facts.Studio,
      status: facts.Status.toLowerCase(),
      genres: article.select('.genre').map((genre) => genre.text),
      webUrl: baseUrl + id,
      units: units.reverse(), // The site lists newest first.
    };
  },

  async pages({ id }) {
    const document = await open(id);
    // Images load lazily, so "src" is only a placeholder.
    return document.select('.reader img').map((image) => ({
      url: image.absUrl('data-src'),
      headers,
    }));
  },

  async streams({ id }) {
    const document = await open(id);
    // The addresses are not in the HTML, only in a script the player reads.
    const script = document
      .select('script')
      .map((element) => element.rawText)
      .find((text) => text.includes('playerConfig = '));
    const match = script?.match(/playerConfig = (\{.*\});/);
    if (!match) throw new Error('No video was found for this episode.');
    const config = JSON.parse(match[1]);

    const subtitles = config.tracks.map((track) => ({
      url: resolveUrl(baseUrl, track.file),
      label: track.label,
      language: track.lang,
      headers,
    }));

    return config.sources
      .map((source) => ({
        url: resolveUrl(baseUrl, source.file),
        label: source.label,
        height: parseInt(source.label, 10),
        headers,
        subtitles,
      }))
      .sort((a, b) =>
        Number(b.label === settings.quality) - Number(a.label === settings.quality));
  },
});
