/// <reference path="../hoshi.d.ts" />

// Turns a site.json into a source. `dart run extension_cli:build_index` puts it
// in front of every extension that has one.
//
// See docs/writing-extensions.md for what a site.json can say. Everything in
// here works for any site; what is special about one belongs in its main.js.

const defineSite = (() => {
  // ---------------------------------------------------------------- Text

  const months = 'jan feb mar apr may jun jul aug sep oct nov dec'.split(' ');
  const two = (n) => String(n).padStart(2, '0');
  const day = (y, m, d) =>
    m >= 1 && m <= 12 && d >= 1 && d <= 31 ? `${y}-${two(m)}-${two(d)}` : undefined;

  /** "3 days ago", "Apr 30, 2026", 1777507200 or a date in [format]. */
  function readDate(text, format) {
    text = String(text ?? '').trim();
    if (!text) return undefined;
    if (/^\d{10}(\d{3})?$/.test(text)) {
      return new Date(Number(text) * (text.length === 10 ? 1000 : 1)).toISOString();
    }
    if (/^\d{4}-\d{2}-\d{2}/.test(text)) return text;
    if (format) {
      // Letters stand for parts of the date: "dd/MM/yyyy".
      const parts = [];
      const pattern = format.replace(/yyyy|MMMM?|MM?|dd?|[.*+?^${}()|[\]\\]/g, (token) => {
        if (!/^[yMd]/.test(token)) return '\\' + token;
        parts.push(token[0]);
        return token === 'yyyy' ? '(\\d{4})' : token.length > 2 ? '([^\\d\\s,.]+)\\.?' : '(\\d{1,2})';
      });
      const match = text.match(new RegExp(pattern));
      if (!match) return undefined;
      const found = Object.fromEntries(parts.map((part, i) => [part, match[i + 1]]));
      if (!found.M) return undefined;
      const month = /^\d/.test(found.M) ? Number(found.M) : months.indexOf(found.M.slice(0, 3).toLowerCase()) + 1;
      return day(found.y ?? new Date().getFullYear(), month, Number(found.d ?? 1));
    }
    const ago = text.match(/(\d+|an?)\s*(sec|min|hour|day|week|month|year)/i);
    if (/ago/i.test(text) && ago) {
      const count = Number(ago[1]) || 1;
      const seconds = { sec: 1, min: 60, hour: 3600, day: 86400, week: 604800, month: 2629800, year: 31557600 };
      return new Date(Date.now() - count * seconds[ago[2].toLowerCase()] * 1000).toISOString();
    }
    if (/^(today|just now)/i.test(text)) return new Date().toISOString();
    if (/^yesterday/i.test(text)) return new Date(Date.now() - 86400000).toISOString();
    const named = text.match(/([a-z]{3})[a-z]*\.?\s+(\d{1,2})(?:st|nd|rd|th)?,?\s+(\d{4})/i);
    if (named) return day(named[3], months.indexOf(named[1].toLowerCase()) + 1, Number(named[2]));
    const british = text.match(/(\d{1,2})(?:st|nd|rd|th)?\s+([a-z]{3})[a-z]*\.?,?\s+(\d{4})/i);
    if (british) return day(british[3], months.indexOf(british[2].toLowerCase()) + 1, Number(british[1]));
    return undefined;
  }

  /** The number of an episode or chapter in "Vol. 2 Chapter 12.5: 3 Days". */
  function readNumber(text) {
    if (typeof text === 'number') return text;
    const plain = String(text ?? '').replace(/(\d),(\d)/g, '$1.$2');
    const match =
      plain.match(/(?:^|[^a-zà-ÿ])(?:chapter|episode|chap|ch|ep|e|cap[ií]tulo|cap|episodio|folge|kapitel|chapitre|épisode|第|#)[\s.:_-]*(\d+(?:\.\d+)?)/i) ??
      plain.replace(/\b(?:vol(?:ume)?|season|s)[\s.]*\d+/gi, '').match(/\d+(?:\.\d+)?/);
    const number = match ? Number(match[1] ?? match[0]) : NaN;
    return Number.isNaN(number) ? undefined : number;
  }

  const statuses = [
    ['ongoing', /ongoing|on-?going|publishing|airing|releasing|serializ|en curso|en cours|em andamento|laufend|連載中|放送中|连载/i],
    ['completed', /complete|finished|ended|finalizado|terminé|completo|abgeschlossen|完結|完结/i],
    ['hiatus', /hiatus|on hold|paus|休載/i],
  ];
  function readStatus(text, words = {}) {
    const plain = String(text ?? '').trim();
    // "Finished Airing" is over, so look for that first.
    const order = [statuses[1], statuses[2], statuses[0]];
    return words[plain] ?? words[plain.toLowerCase()] ??
      order.find(([, pattern]) => pattern.test(plain))?.[0] ?? 'unknown';
  }

  function base64(text) {
    const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
    let bits = 0, held = 0, escaped = '';
    for (const letter of text.replace(/-/g, '+').replace(/_/g, '/')) {
      const value = letters.indexOf(letter);
      if (value < 0) continue;
      bits = (bits << 6) | value;
      held += 6;
      if (held >= 8) {
        held -= 8;
        escaped += '%' + ((bits >> held) & 255).toString(16).padStart(2, '0');
      }
    }
    try { return decodeURIComponent(escaped); } catch { return unescape(escaped); }
  }

  const originOf = (url) => (String(url).match(/^https?:\/\/[^/?#]+/i) ?? [''])[0];

  /** What can follow a "|" in a field. */
  const filters = {
    lower: (value) => value.toLowerCase(),
    upper: (value) => value.toUpperCase(),
    trim: (value) => value.trim(),
    /** regex:PATTERN keeps group 1, or else the whole match. */
    regex: (value, pattern) => {
      const match = value.match(new RegExp(pattern, 's'));
      return match ? match[1] ?? match[0] : null;
    },
    /** replace:PATTERN=>TEXT */
    replace: (value, rule) => {
      const [pattern, text = ''] = rule.split('=>');
      return value.replace(new RegExp(pattern, 'g'), text);
    },
    /** format:/watch/{value} */
    format: (value, pattern, { vars }) => fill(pattern, { ...vars, value }),
    default: (value, text) => value || text,
    number: (value) => readNumber(value),
    date: (value, format) => readDate(value, format),
    base64,
    decode: (value) => decodeURIComponent(value),
    /** Text without the tags. For descriptions in JSON. */
    html: (value) => parseHtml(`<div>${value}</div>`).text,
    path: (value) => value.replace(/^https?:\/\/[^/]+/i, '') || '/',
    absolute: (value, _, context) => resolveUrl(context.url, value),
  };

  // --------------------------------------------------------------- Fields

  const addresses = new Set(['href', 'src', 'data-src', 'data-lazy-src', 'data-original', 'action', 'poster']);
  const compiled = new Map();

  /** ".card a@href | regex:(\d+)" in its parts. */
  function compile(field) {
    let parts = compiled.get(field);
    if (!parts) {
      const [query, ...rest] = field.split(' | ');
      parts = {
        query: query.trim(),
        filters: rest.map((text) => {
          const colon = text.indexOf(':');
          const name = (colon < 0 ? text : text.slice(0, colon)).trim();
          if (!filters[name]) throw new Error(`site.json uses an unknown filter: ${name}`);
          return [filters[name], colon < 0 ? undefined : text.slice(colon + 1)];
        }),
      };
      compiled.set(field, parts);
    }
    return parts;
  }

  // What is read is either an element of a page or a value of some JSON. The
  // functions below are all that has to know which.
  const isElement = (node) => typeof node?.selectOne === 'function';

  /** The values at "data.items.name" or "data.0.name", through lists. */
  function dig(value, path) {
    let found = [value];
    for (const step of path ? path.split('.') : []) {
      if (!/^\d+$/.test(step)) found = found.flat();
      found = found.map((v) => v?.[step]).filter((v) => v !== undefined && v !== null);
    }
    return found;
  }

  function items(node, query) {
    if (!node) return [];
    if (isElement(node)) return query ? node.select(query) : [node];
    return dig(node, query).flat();
  }

  /** Every value of a field, before the first one is chosen. */
  function values(node, field, context) {
    const { query, filters: steps } = compile(field);
    let found;
    if (query.startsWith('=')) {
      found = [fill(query.slice(1), context.vars)];
    } else if (isElement(node)) {
      const [, css, name = 'text'] = query.match(/^(.*?)(?:@([\w-]+))?$/s);
      const elements = css ? node.select(css) : [node];
      found = elements.map((element) => {
        if (name === 'text') return element.text;
        if (name === 'raw') return element.rawText;
        if (name === 'html') return element.html;
        const value = element.attr(name);
        // Placeholders of images that load later.
        if (value === null || /^data:/.test(value)) return null;
        return addresses.has(name) && value ? resolveUrl(context.url, value) : value;
      });
    } else {
      found = dig(node, query).flat().filter((value) => typeof value !== 'object');
    }
    return found
      .map((value) => steps.reduce(
        (v, [filter, argument]) => (v === null || v === undefined) && filter !== filters.default
          ? null
          : filter(typeof v === 'number' && filter !== filters.number ? String(v) : v ?? '', argument, context),
        value))
      .filter((value) => value !== null && value !== undefined && value !== '');
  }

  /**
   * The ways to find a field. One of them may depend on a setting:
   * { "by": "titles", "use": { "english": ".en", "romaji": ".jp" } }
   */
  const waysOf = (field) => [].concat(field ?? []).flatMap((way) =>
    way && way.by ? waysOf(way.use[settings[way.by]] ?? Object.values(way.use)[0]) : [way]);

  /** A field may be a list of ways to find it. The first that works counts. */
  function read(node, field, context) {
    if (field === undefined || field === null) return undefined;
    for (const way of waysOf(field)) {
      const [first] = values(node, way, context);
      if (first !== undefined) return first;
    }
    return undefined;
  }
  const readAll = (node, field, context) => {
    for (const way of waysOf(field)) {
      const found = values(node, way, context);
      if (found.length) return found;
    }
    return [];
  };
  const text = (value) => (value === undefined ? undefined : String(value).trim() || undefined);

  // ------------------------------------------------------------- Requests

  /** Puts values in the place of "{name}". */
  function fill(template, vars, encode = (value) => value) {
    return String(template).replace(/\{([\w.]+)\}/g, (whole, name) => {
      const value = name.startsWith('settings.') ? settings[name.slice(9)] : vars[name];
      return value === undefined || value === null ? '' : encode(String(value), name);
    });
  }
  const fillAll = (object, vars) =>
    object && Object.fromEntries(Object.entries(object).map(([key, value]) => [
      key,
      typeof value === 'string' ? fill(value, vars) : value && typeof value === 'object' && !Array.isArray(value)
        ? fillAll(value, vars) : value,
    ]));

  return function defineSite(config) {
    // Older versions of the app do not choose a language.
    const chosen = settings.language ?? config.language ?? 'en';
    const language = config.languageCodes?.[chosen] ?? (chosen === 'all' ? '' : chosen);
    // A site may have an address for each language.
    const address = typeof config.baseUrl === 'object'
      ? config.baseUrl[chosen] ?? Object.values(config.baseUrl)[0]
      : config.baseUrl;
    const base = fill(address ?? '', { language }).replace(/\/+$/, '');
    const headers = fillAll(config.headers, { base, language }) ?? {};
    const fileHeaders = fillAll(config.fileHeaders, { base, language }) ?? headers;
    const withHeaders = (url) => (Object.keys(fileHeaders).length ? { url, headers: fileHeaders } : { url });

    /** A part of the config, with what it says for one type on top. */
    const part = (name, type) => {
      const { anime, manga, ...common } = config[name] ?? {};
      return { ...common, ...({ anime, manga }[type] ?? {}) };
    };

    /** An id is kept without the site's address, which may change one day. */
    const idFrom = (value) => {
      const id = text(value);
      return id && base && originOf(id) === originOf(base) ? id.slice(originOf(id).length) || '/' : id;
    };

    /** Loads what a part describes, and finds the JSON in it if there is any. */
    async function open(section, vars) {
      const all = { base, language, ...vars };
      const template = typeof section.url === 'object' ? section.url[vars.listing] : section.url;
      const url = resolveUrl(base || 'http://invalid.invalid', fill(template ?? '{id}', all, (value, name) =>
        name === 'query' ? encodeURIComponent(value) : value) + (vars.chosen ?? ''));
      const options = { headers: { ...headers, ...fillAll(section.headers, all) } };
      if (section.form) options.form = fillAll(section.form, all);
      if (section.json) options.json = fillAll(section.json, all);
      const posts = section.method === 'POST' || section.form || section.json;
      let response = await (posts ? http.post(url, options) : http.get(url, options));
      // Such as the page inside a frame that holds the real player.
      for (const step of [].concat(section.follow ?? [])) {
        const next = read(response.document(), step, { url: response.url, vars: all });
        if (!next) throw new Error('The site may have changed: the next page was not found.');
        response = await http.get(resolveUrl(response.url, next), {
          headers: { ...headers, Referer: response.url },
        });
      }
      const context = { url: response.url, vars: all, response };
      if (section.script) {
        const match = response.text.match(new RegExp(section.script, 's'));
        if (!match) throw new Error('The site may have changed: its data was not found.');
        return { root: JSON.parse(match[1] ?? match[0]), context };
      }
      if ((section.read ?? config.read) === 'json') return { root: response.json(), context };
      const document = response.document();
      return { root: section.root ? document.selectOne(section.root) ?? document : document, context };
    }

    const cover = (node, field, context) => {
      const url = read(node, field, context);
      return url ? withHeaders(resolveUrl(context.url, url)) : undefined;
    };
    /** Without what the person wants gone, such as "(Official)". */
    const cleaners = [].concat(config.cleanTitles ?? []).flatMap(({ pattern, setting }) => {
      if (setting && settings[setting] !== 'true') return [];
      // One that the person typed stands alone, as braces mean something in it.
      const own = pattern.match(/^\{settings\.(\w+)\}$/);
      const wanted = own ? settings[own[1]] : pattern;
      try { return wanted ? [new RegExp(wanted, 'gi')] : []; } catch { return []; }
    });
    const titleOf = (value) => {
      const title = text(value);
      if (!title) return title;
      const clean = cleaners.reduce((left, pattern) => left.replace(pattern, ''), title);
      // A name is better than none.
      return clean.replace(/\s+/g, ' ').trim() || title;
    };

    const anyImage = ['img@data-src', 'img@data-lazy-src', 'img@data-original', 'img@src'];

    async function listing(section, vars) {
      const size = section.pageSize ?? 0;
      const { root, context } = await open(section, {
        ...vars,
        offset: (vars.page - 1) * size,
        index: vars.page - 1,
      });
      const found = items(root, section.items);
      const entries = found
        .map((node) => ({
          id: idFrom(read(node, section.id ?? 'a@href', context)),
          type: vars.type,
          title: titleOf(read(node, section.title ?? ['a@title', 'a'], context)),
          cover: cover(node, section.cover ?? (isElement(node) ? anyImage : undefined), context),
        }))
        // Advertisements between the titles have neither.
        .filter((entry) => entry.id && entry.title);
      const total = read(root, section.total, context);
      const hasNextPage = section.next !== undefined
        ? isElement(root) ? root.selectOne(section.next) !== null : Boolean(read(root, section.next, context) ?? false)
        : total !== undefined ? vars.page * size < Number(total)
        : size > 0 && found.length >= size;
      return { entries, hasNextPage };
    }

    async function unitsOf(section, vars, page) {
      // The list is often on the page that is open already.
      const separate = section.url !== undefined || section.form || section.json;
      const units = [];
      for (let number = 1; number <= 60; number++) {
        const { root, context } = separate ? await open(section, { ...vars, page: number }) : page;
        const found = items(root, section.items);
        for (const node of found) {
          const title = text(read(node, section.title ?? 'a', context));
          const id = idFrom(read(node, section.id ?? 'a@href', context));
          // An address is where people read it as well.
          const web = text(read(node, section.webUrl, context)) ?? (/^(\/|https?:)/.test(id ?? '') ? id : undefined);
          units.push({
            id,
            webUrl: web && resolveUrl(base || context.url, web),
            title: title ?? 'Untitled',
            number: readNumber(section.number === undefined ? title : read(node, section.number, context)),
            publishedAt: readDate(read(node, section.date, context), section.dateFormat),
          });
        }
        const more = section.next && found.length > 0 &&
          (isElement(root) ? root.selectOne(section.next) : read(root, section.next, context));
        if (!separate || !more) break;
      }
      const usable = units.filter((unit) => unit.id);
      const numbers = usable.map((unit) => unit.number).filter((n) => n !== undefined);
      const newestFirst = section.order
        ? section.order === 'newest-first'
        : numbers.length > 1 && numbers[0] > numbers.at(-1);
      return newestFirst ? usable.reverse() : usable;
    }

    async function streamsOf(section, vars) {
      const { root, context } = await open(section, vars);
      if (section.items === undefined && section.file === undefined) {
        // Nothing said where to look, so take every video that is mentioned.
        const mentioned = context.response.text.replaceAll('\\/', '/')
          .match(/https?:\/\/[^\s"'<>\\]+\.(?:m3u8|mp4)[^\s"'<>\\]*/g) ?? [];
        return [...new Set(mentioned)].map((url) => stream(url, undefined, undefined, []));
      }
      const tracks = section.subtitles;
      const subtitles = tracks === undefined ? [] : items(root, tracks.items).map((node) => {
        const language = text(read(node, tracks.language, context));
        return {
          ...withHeaders(resolveUrl(context.url, read(node, tracks.file, context) ?? '')),
          label: text(read(node, tracks.label, context)) ?? language ?? 'Subtitles',
          language,
        };
      });
      return items(root, section.items).flatMap((node) => {
        const file = read(node, section.file ?? '', context);
        return file
          ? [stream(resolveUrl(context.url, file), text(read(node, section.label, context)),
              readHeight(read(node, section.height, context)), subtitles)]
          : [];
      });
    }
    const readHeight = (value) => Number(String(value ?? '').match(/\d{3,4}/)?.[0]) || undefined;
    const stream = (url, label, height = readHeight(label), subtitles) => ({
      ...withHeaders(url),
      label: label ?? (height ? `${height}p` : 'Video'),
      height,
      subtitles,
    });

    const filtersFor = (type) => (config.filters ?? []).filter((filter) => !filter.type || filter.type === type);

    const site = {
      browse: ({ listing: kind, type, page }) => listing(part('browse', type), { listing: kind, type, page }),

      search: ({ query, type, page, filters: choices = {} }) => {
        // Results usually look like every other list.
        const section = { ...part('browse', type), ...part('search', type) };
        const parameters = filtersFor(type).flatMap((filter) =>
          [[filter.key, filter.param ?? filter.key], ['not:' + filter.key, filter.excludeParam]]
            .flatMap(([key, param]) => {
              const values = choices[key] ?? [];
              if (!param || !values.length) return [];
              return (filter.join === undefined ? values : [values.join(filter.join)])
                .map((value) => encodeURIComponent(param) + '=' + encodeURIComponent(value));
            })).join('&');
        const address = typeof section.url === 'object' ? section.url.popular : section.url;
        const chosen = parameters && (String(address).includes('?') ? '&' : '?') + parameters;
        return listing(section, { listing: 'popular', query, type, page, chosen });
      },

      async details({ id, type }) {
        const section = part('details', type);
        const page = await open(section, { id, type });
        const { root, context } = page;
        const field = (name) => text(read(root, section[name], context));
        return {
          id,
          type,
          title: titleOf(field('title')),
          cover: cover(root, section.cover, context),
          description: field('description'),
          author: field('author'),
          genres: readAll(root, section.genres, context).map(String),
          status: readStatus(field('status'), section.statusWords),
          webUrl: field('webUrl') ?? (isElement(root) ? context.url : undefined),
          units: await unitsOf(section.units ?? {}, { id, type }, page),
        };
      },
    };
    if (config.filters) {
      site.filters = async ({ type }) => {
        // Several lists of options are often on one page.
        const pages = new Map();
        const found = [];
        for (const { key, title, kind, options, excludeParam } of filtersFor(type)) {
          let choices = options;
          if (options && !Array.isArray(options)) {
            const address = JSON.stringify([options.url, options.root, options.read]);
            if (!pages.has(address)) pages.set(address, await open(options, { type, listing: 'popular', query: '', page: 1 }));
            const { root, context } = pages.get(address);
            choices = items(root, options.items).flatMap((node) => {
              const value = text(read(node, options.value ?? (isElement(node) ? '@value' : ''), context));
              return value ? [{ value, label: text(read(node, options.label ?? '', context)) ?? value }] : [];
            });
          }
          found.push({ key, title, kind: kind ?? 'many', options: choices, exclude: excludeParam !== undefined });
        }
        return found;
      };
    }
    if (config.links) {
      site.locate = ({ url }) => {
        if (originOf(url).replace('//www.', '//') !== originOf(base).replace('//www.', '//')) return null;
        const path = url.slice(originOf(url).length);
        for (const [type, pattern] of Object.entries(config.links)) {
          const match = path.match(new RegExp(pattern));
          if (match) return { id: match[1] ?? match[0], type };
        }
        return null;
      };
    }
    if (config.pages) {
      site.pages = async ({ id }) => {
        const section = part('pages');
        const { root, context } = await open(section, { id });
        const field = section.image ??
          (isElement(root) ? anyImage.map((way) => way.slice(3)) : '');
        return items(root, section.items)
          .map((node) => read(node, field, context))
          .filter(Boolean)
          .map((url) => withHeaders(resolveUrl(context.url, String(url).trim())));
      };
    }
    if (config.streams) {
      if (config.servers) {
        site.servers = async ({ id }) => {
          const section = part('servers');
          const { root, context } = await open(section, { id });
          return items(root, section.items).flatMap((node, index) => {
            const server = text(read(node, section.id, context));
            const audio = text(read(node, section.audio, context))?.toLowerCase();
            return server ? [{
              id: server,
              name: text(read(node, section.name, context)) ?? `Server ${index + 1}`,
              audio: audio && (audio.match(/dub|raw|sub/) ?? [])[0],
              language: text(read(node, section.language, context)),
            }] : [];
          });
        };
      }
      site.streams = async ({ id, server }) => {
        // Older versions of the app do not know about servers.
        const chosen = server ?? (site.servers ? (await site.servers({ id }))[0]?.id : undefined);
        return streamsOf(part('streams'), { id, server: chosen });
      };
    }
    return site;
  };
})();

const site = defineSite({"headers":{"Referer":"{base}/"},"browse":{"url":"/{type}?sort={listing}&page={page}&lang={language}","items":".grid .card","title":".card-title","next":".pagination a.next"},"search":{"url":"/search?q={query}&type={type}&page={page}&lang={language}"},"filters":[{"key":"genre","title":"Genres","excludeParam":"no-genre","options":{"url":"/{type}","items":".narrow [name=genre]","value":"@value","label":"@value"}},{"key":"status","title":"Status","kind":"one","options":[{"value":"ongoing","label":"Ongoing"},{"value":"completed","label":"Completed"}]}],"links":{"anime":"^/anime/[\\w-]+","manga":"^/manga/[\\w-]+"},"details":{"url":"{id}?lang={language}","root":".detail","title":"h1","cover":".cover@src","description":".synopsis","author":".facts .by","status":".facts .status","genres":".genre","units":{"items":".unit","date":"time@datetime"}},"pages":{"items":".reader img"},"servers":{"items":".servers button","id":"@data-player","name":"","audio":"@data-audio","language":"@data-lang"},"streams":{"url":"{server}","script":"playerConfig = (\\{.*?\\});","items":"sources","file":"file","label":"label","subtitles":{"items":"tracks","file":"file","label":"label","language":"lang"}},"baseUrl":"{settings.baseUrl}"});
registerSource(site);
