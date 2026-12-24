/// <reference path="../hoshi.d.ts" />

// Internet Archive: an extension for a site with an official API.
//
// Anybody can upload to the Archive and call a work free, and many who do are
// wrong. So this does not go by licence. It offers a collection the Archive's
// own staff keep, and works old enough to be in the public domain.

const site = 'https://archive.org';
const perPage = 30;
const newestFreeYear = 1930;

const filters = {
  anime:
    `mediatype:movies AND (collection:classic_cartoons OR (subject:(anime OR animation) ` +
    // Whole series with a wrong year on them.
    `AND year:[1900 TO ${newestFreeYear}] AND NOT title:(season OR episodes OR complete)))`,
  manga:
    `mediatype:texts AND subject:(comics OR manga OR "comic strips" OR "comic books") ` +
    `AND year:[1800 TO ${newestFreeYear}] AND imagecount:[4 TO 1500] ` +
    // Books that are lent out one at a time cannot be opened here.
    `AND NOT access-restricted-item:true ` +
    // Scans whose subjects a machine guessed: an Italian dictionary, for one,
    // is filed under Mickey Mouse.
    `AND NOT identifier:*goog`,
};

/** Metadata fields hold one value or a list. */
const list = (value) => (value == null ? [] : [].concat(value));
const first = (value) => list(value)[0];

async function find({ type, page, words = '', sort }) {
  let query = filters[type];
  if (type === 'manga' && settings.language !== 'any') {
    query += ` AND language:(${settings.language} OR English)`;
  }
  // Leave out everything that means something in a query.
  const plain = words.replace(/[^\p{L}\p{N}]+/gu, ' ').trim();
  if (words && !plain) return { entries: [], hasNextPage: false };
  if (plain) query += ` AND title:(${plain.split(' ').join(' AND ')})`;

  const response = await http.get(site + '/advancedsearch.php', {
    query: {
      q: query,
      'fl[]': 'identifier,title',
      'sort[]': sort,
      rows: perPage,
      page,
      output: 'json',
    },
  });
  const { docs, numFound } = response.json().response;
  return {
    entries: docs.map((doc) => entry(doc.identifier, type, first(doc.title))),
    hasNextPage: page * perPage < numFound,
  };
}

const entry = (id, type, title) => ({
  id,
  type,
  title: title || id,
  cover: `${site}/services/img/${id}`,
});

async function read(id) {
  const item = (await http.get(`${site}/metadata/${id}`)).json();
  if (!item.metadata) throw new Error('The Archive no longer has this.');
  return item;
}

/** "Betty Boop Cartoons/01 Snow_White.mp4" to "01 Snow White". */
const nameOf = (file) =>
  first(file.title) ||
  file.name.replace(/^.*\//, '').replace(/\.[^.]+$/, '').replace(/_/g, ' ');

const isVideo = (file) => /\.(mp4|m4v|ogv|webm)$/i.test(file.name) && !file.private;

/** The files of a video, by the upload they were made from. */
function videos(files) {
  const versions = new Map();
  for (const file of files.filter(isVideo)) {
    const original = file.source === 'original' ? file.name : first(file.original) || file.name;
    versions.set(original, [...(versions.get(original) || []), file]);
  }
  return versions;
}

const address = (id, name) =>
  `${site}/download/${id}/${name.split('/').map(encodeURIComponent).join('/')}`;

/** Descriptions are HTML. */
const plainText = (html) => parseHtml(`<div>${html}</div>`).text;

registerSource({
  browse: ({ listing, type, page }) =>
    find({ type, page, sort: listing === 'latest' ? 'publicdate desc' : 'downloads desc' }),

  search: ({ query, type, page }) =>
    find({ type, page, words: query, sort: 'downloads desc' }),

  async details({ id, type }) {
    const { metadata, files } = await read(id);
    const publishedAt = first(metadata.publicdate)?.slice(0, 10);
    const units =
      type === 'manga'
        ? [{ id, title: 'Read', number: 1, publishedAt }]
        : [...videos(files)]
            .sort(([a], [b]) => a.localeCompare(b))
            .map(([original, versions], index) => ({
              id: `${id}/${original}`,
              title: nameOf(files.find((file) => file.name === original) || versions[0]),
              number: index + 1,
              publishedAt,
            }));
    const description = list(metadata.description).map(plainText).join('\n\n');
    return {
      ...entry(id, type, first(metadata.title)),
      description,
      author: first(metadata.creator),
      genres: list(metadata.subject)
        .flatMap((subject) => subject.split(/\s*;\s*/))
        .filter(Boolean)
        .slice(0, 6),
      status: 'completed',
      webUrl: `${site}/details/${id}`,
      units,
    };
  },

  async pages({ id }) {
    const { metadata } = await read(id);
    const count = Number(first(metadata.imagecount));
    if (!count) throw new Error('The Archive has no page images of this.');
    return Array.from({ length: count }, (_, index) => ({
      url: `${site}/download/${id}/page/n${index}_w${settings.pageWidth}.jpg`,
    }));
  },

  async streams({ id }) {
    const slash = id.indexOf('/');
    const item = id.slice(0, slash);
    const versions = videos((await read(item)).files).get(id.slice(slash + 1));
    if (!versions) throw new Error('The Archive no longer has this video.');
    return versions
      .map((file) => ({
        url: address(item, file.name),
        label: `${file.height ? file.height + 'p ' : ''}${file.format}`,
        height: Number(file.height) || undefined,
        mp4: /\.(mp4|m4v)$/i.test(file.name),
      }))
      // MP4 plays everywhere; after that, the sharpest first.
      .sort((a, b) => Number(b.mp4) - Number(a.mp4) || (b.height || 0) - (a.height || 0))
      .map(({ mp4, ...stream }) => stream);
  },
});
