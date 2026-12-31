/// <reference path="../../hoshi.d.ts" />

// Your own files, on any server. There is no program to ask: everything is in
// one catalog.json, which tools/server_kit writes. See docs/your-own-server.md.

const base = `${settings.address.trim().replace(/\/(catalog\.json)?$/, '').replace(/\/+$/, '')}/`;
const at = (path) => resolveUrl(base, path);
const perPage = 40;

async function read() {
  const response = await http.get(at('catalog.json'), { allowErrors: true });
  if (response.status === 404) throw new Error(`There is no catalog.json at ${base}`);
  if (!response.ok) throw new Error(`Your server answered with an error (HTTP ${response.status}).`);
  let titles;
  try {
    titles = response.json();
  } catch {
    // Some places answer with a page instead of an error.
  }
  if (!Array.isArray(titles)) throw new Error(`What is at ${base}catalog.json is not a catalog. Make it again with the server kit.`);
  return titles;
}

// Opening a title and a chapter asks for the same file a few times in a row.
let kept;
function catalog() {
  if (!kept || Date.now() - kept.at > 30000) {
    const mine = { at: Date.now(), titles: read() };
    kept = mine;
    mine.titles.catch(() => { if (kept === mine) kept = undefined; });
  }
  return kept.titles;
}

const entry = ({ id, type, title, cover }) => ({ id, type, title, cover: cover ? at(cover) : undefined });
const newest = ({ units }) => units.reduce((last, { added = '' }) => (added > last ? added : last), '');
const plain = (text) => text.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase();

function fits({ genres = [], status, author = '' }, chosen) {
  const wanted = chosen.genre ?? [];
  const unwanted = chosen['not:genre'] ?? [];
  return wanted.every((genre) => genres.includes(genre)) &&
    !unwanted.some((genre) => genres.includes(genre)) &&
    (!chosen.status?.length || chosen.status[0] === status) &&
    plain(author ?? '').includes(plain(chosen.author?.[0] ?? ''));
}

async function list(type, page, { words = '', latest = false, chosen = {} } = {}) {
  let titles = (await catalog()).filter((title) => title.type === type && plain(title.title).includes(plain(words.trim())) && fits(title, chosen));
  if (chosen.order?.[0] === 'title') titles.sort((a, b) => a.title.localeCompare(b.title));
  if (latest || chosen.order?.[0] === 'new') {
    titles = titles.map((title) => [newest(title), title])
      .sort(([a], [b]) => (a < b ? 1 : a > b ? -1 : 0))
      .map(([, title]) => title);
  }
  return {
    entries: titles.slice((page - 1) * perPage, page * perPage).map(entry),
    hasNextPage: titles.length > page * perPage,
  };
}

async function unit(id, part) {
  for (const { units } of await catalog()) {
    const found = units.find((one) => one.id === id && one[part]);
    if (found) return found;
  }
  throw new Error('This is not on your server any more.');
}

registerSource({
  browse: ({ listing, type, page }) => list(type, page, {
    latest: listing === 'latest',
    chosen: { order: [settings.first || 'title'] },
  }),
  search: ({ query, type, page, filters }) => list(type, page, { words: query, chosen: filters }),

  /** Only what the titles say something about. */
  async filters({ type }) {
    const titles = (await catalog()).filter((title) => title.type === type);
    const all = (values) => [...new Set(values.filter(Boolean))].sort();
    const statuses = all(titles.map(({ status }) => status));
    return [
      ...(titles.some(({ author }) => author) ? [{ key: 'author', title: 'Author', kind: 'text' }] : []),
      { key: 'genre', title: 'Genres', kind: 'many', exclude: true, options: all(titles.flatMap(({ genres }) => genres ?? [])) },
      { key: 'status', title: 'Status', kind: 'one', options: statuses.map((value) => ({ value, label: value[0].toUpperCase() + value.slice(1) })) },
      { key: 'order', title: 'Order by', kind: 'one', options: [{ value: 'title', label: 'Title' }, { value: 'new', label: 'Newest chapter' }] },
    ];
  },

  async details({ id, type }) {
    const title = (await catalog()).find((one) => one.id === id && one.type === type);
    if (!title) throw new Error('This is not on your server any more.');
    const { description, author, genres, status, units } = title;
    return {
      ...entry(title),
      description,
      author,
      genres,
      status: status ?? 'unknown',
      units: units.map(({ id, title, number, volume, added }) => ({ id, title, number, volume, publishedAt: added })),
    };
  },

  async pages({ id }) {
    return (await unit(id, 'pages')).pages.map((page) => ({ url: at(page) }));
  },

  async streams({ id }) {
    const { video, subtitles = [] } = await unit(id, 'video');
    return [{
      url: at(video),
      label: 'Video',
      subtitles: subtitles.map(({ url, label, language }) => ({ url: at(url), label, language })),
    }];
  },
});
