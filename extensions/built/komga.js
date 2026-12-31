/// <reference path="../../hoshi.d.ts" />

// Komga: a server for your own comics (https://komga.org). An extension for an
// API that needs a key, with filters that the server itself knows.

const server = settings.address.trim().replace(/\/+$/, '');
const headers = { 'X-API-Key': (settings.apiKey ?? '').trim() };
const perPage = 30;

/** Asks the API for JSON, and explains what usually goes wrong. */
async function ask(path, { query, json } = {}) {
  if (!headers['X-API-Key']) throw new Error('Komga needs an API key. Enter it in the settings of the extension.');
  const url = `${server}/api/v1/${path}`;
  const options = { headers, query, allowErrors: true };
  const response = await (json ? http.post(url, { ...options, json }) : http.get(url, options));
  if (response.status === 401 || response.status === 403) {
    throw new Error('Komga did not accept the API key. Check it in the settings of the extension.');
  }
  if (response.status === 404) throw new Error('This is not on your Komga server any more.');
  if (response.status === 405) throw new Error('Komga has to be version 1.19 or newer.');
  if (!response.ok) throw new Error(`Komga answered with an error (HTTP ${response.status}).`);
  return response.json();
}

const entry = (series) => ({
  id: series.id,
  type: 'manga',
  title: series.metadata.title || series.name,
  cover: { url: `${server}/api/v1/series/${series.id}/thumbnail`, headers },
});

const orders = {
  name: 'metadata.titleSort,asc',
  added: 'createdDate,desc',
  changed: 'lastModifiedDate,desc',
  random: 'random,asc',
};

// How each filter is said to Komga.
const conditions = {
  library: (value) => ({ libraryId: { operator: 'is', value } }),
  read: (value) => ({ readStatus: { operator: 'is', value } }),
  status: (value) => ({ seriesStatus: { operator: 'is', value } }),
  genre: (value) => ({ genre: { operator: 'is', value } }),
  tag: (value) => ({ tag: { operator: 'is', value } }),
};
const without = {
  genre: (value) => ({ genre: { operator: 'isNot', value } }),
  tag: (value) => ({ tag: { operator: 'isNot', value } }),
};

async function list({ page, words = '', order, filters = {} }) {
  const all = [{ deleted: { operator: 'isFalse' } }];
  for (const [key, condition] of Object.entries(conditions)) {
    if (filters[key]?.length) all.push({ anyOf: filters[key].map(condition) });
  }
  for (const [key, condition] of Object.entries(without)) {
    all.push(...(filters[`not:${key}`] ?? []).map(condition));
  }
  // Signs that mean something in a search of Komga.
  const plain = words.replace(/[+\-!(){}[\]^"~*?:\\/&|]/g, ' ').replace(/\b(AND|OR|NOT|TO)\b/g, (word) => word.toLowerCase()).trim();
  if (words.trim() && !plain) return { entries: [], hasNextPage: false };
  const result = await ask('series/list', {
    query: { page: page - 1, size: perPage, sort: order },
    json: { condition: { allOf: all }, ...(plain && { fullTextSearch: plain }) },
  });
  return { entries: result.content.map(entry), hasNextPage: !result.last };
}

/** Komga writes genres and tags in small letters. */
const named = (value) => ({ value, label: value[0].toUpperCase() + value.slice(1) });

const statuses = { ONGOING: 'ongoing', ENDED: 'completed', HIATUS: 'hiatus' };
/** What every reader can show. Komga turns the rest into PNG. */
const shown = ['image/jpeg', 'image/png', 'image/gif', 'image/webp'];

registerSource({
  browse: ({ listing, page }) => list({
    page,
    order: listing === 'latest' ? orders.added : orders[settings.first] ?? orders.name,
    filters: settings.hideRead === 'true' ? { read: ['UNREAD', 'IN_PROGRESS'] } : {},
  }),

  search: ({ query, page, filters = {} }) => list({
    page,
    words: query,
    filters,
    // The best match first, unless something else was asked for.
    order: orders[filters.order?.[0]] ?? (query.trim() ? 'relevance,desc' : orders.name),
  }),

  async filters() {
    const [libraries, genres, tags] = await Promise.all([ask('libraries'), ask('genres'), ask('tags/series')]);
    return [
      {
        key: 'order',
        title: 'Order',
        kind: 'one',
        options: [
          { value: 'name', label: 'Name' },
          { value: 'added', label: 'Newest' },
          { value: 'changed', label: 'Changed last' },
          { value: 'random', label: 'Random' },
        ],
      },
      { key: 'library', title: 'Library', kind: 'many', options: libraries.map(({ id, name }) => ({ value: id, label: name })) },
      {
        key: 'read',
        title: 'Read in Komga',
        kind: 'many',
        options: [
          { value: 'UNREAD', label: 'Not yet' },
          { value: 'IN_PROGRESS', label: 'Started' },
          { value: 'READ', label: 'All of it' },
        ],
      },
      {
        key: 'status',
        title: 'Status',
        kind: 'many',
        options: [
          { value: 'ONGOING', label: 'Ongoing' },
          { value: 'ENDED', label: 'Ended' },
          { value: 'HIATUS', label: 'On a break' },
          { value: 'ABANDONED', label: 'Abandoned' },
        ],
      },
      { key: 'genre', title: 'Genres', kind: 'many', exclude: true, options: genres.map(named) },
      { key: 'tag', title: 'Tags', kind: 'many', exclude: true, options: tags.map(named) },
    ];
  },

  locate({ url }) {
    const id = url.startsWith(`${server}/`) && url.slice(server.length).match(/^\/(?:series|oneshot)\/(\w+)/)?.[1];
    return id ? { id, type: 'manga' } : null;
  },

  async details({ id }) {
    const [series, books] = await Promise.all([
      ask(`series/${id}`),
      ask(`series/${id}/books`, { query: { unpaged: true, sort: 'metadata.numberSort,asc', media_status: 'READY', deleted: false } }),
    ]);
    const { metadata, booksMetadata } = series;
    const writers = booksMetadata.authors.filter(({ role }) => role === 'writer').map(({ name }) => name);
    return {
      ...entry(series),
      description: metadata.summary || booksMetadata.summary || undefined,
      author: [...new Set(writers)].join(', ') || undefined,
      genres: metadata.genres.map((genre) => named(genre).label),
      status: statuses[metadata.status] ?? 'unknown',
      webUrl: `${server}/series/${id}`,
      units: books.content
        // Books made of text, which have no pages to show.
        .filter(({ media }) => media.mediaProfile !== 'EPUB' || media.epubDivinaCompatible)
        .map((book) => ({
          id: book.id,
          title: book.metadata.title || book.name,
          number: book.metadata.numberSort,
          publishedAt: book.metadata.releaseDate ?? book.created,
          webUrl: `${server}/book/${book.id}`,
        })),
    };
  },

  async pages({ id }) {
    const pages = await ask(`books/${id}/pages`);
    return pages.map(({ number, mediaType }) => ({
      url: `${server}/api/v1/books/${id}/pages/${number}${shown.includes(mediaType) ? '' : '?convert=png'}`,
      headers,
    }));
  },
});
