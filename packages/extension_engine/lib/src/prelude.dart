/// JavaScript that runs before every extension and defines its whole API.
///
/// Keep `extensions/hoshi.d.ts` in step with this file: it is what extension
/// authors see in their editor.
const prelude = r'''
(() => {
  const host = globalThis.__host;
  delete globalThis.__host;

  class Element {
    #handle; #baseUrl;
    constructor(handle, baseUrl) { this.#handle = handle; this.#baseUrl = baseUrl; }
    select(css) {
      return host('html.select', this.#handle, css).map((h) => new Element(h, this.#baseUrl));
    }
    selectOne(css) {
      const handle = host('html.selectOne', this.#handle, css);
      return handle == null ? null : new Element(handle, this.#baseUrl);
    }
    get text() { return host('html.text', this.#handle); }
    get rawText() { return host('html.rawText', this.#handle); }
    get html() { return host('html.html', this.#handle); }
    attr(name) { return host('html.attr', this.#handle, name); }
    absUrl(name) {
      const value = this.attr(name);
      return value == null ? null : resolveUrl(this.#baseUrl, value);
    }
  }

  const resolveUrl = (base, path) => host('url.resolve', String(base), String(path));

  const parseHtml = (text, baseUrl = '') => new Element(host('html.parse', String(text)), baseUrl);

  const encodeForm = (values) => Object.entries(values)
    .filter(([, value]) => value !== undefined && value !== null)
    .map(([key, value]) => encodeURIComponent(key) + '=' + encodeURIComponent(value))
    .join('&');

  class HttpError extends Error {
    constructor(status, url) {
      super('The site answered with an error (HTTP ' + status + ').');
      this.name = 'HttpError';
      this.status = status;
      this.url = url;
    }
  }

  class Response {
    constructor(raw) {
      this.status = raw.status;
      this.ok = raw.status >= 200 && raw.status < 300;
      this.url = raw.url;
      this.headers = raw.headers;
      this.text = raw.body;
    }
    json() { return JSON.parse(this.text); }
    document() { return parseHtml(this.text, this.url); }
  }

  const request = async (method, url, options = {}) => {
    const headers = { ...options.headers };
    let target = String(url);
    let body = options.body ?? null;
    if (options.query) {
      const query = encodeForm(options.query);
      if (query) target += (target.includes('?') ? '&' : '?') + query;
    }
    if (options.form) {
      headers['content-type'] = 'application/x-www-form-urlencoded';
      body = encodeForm(options.form);
    } else if (options.json !== undefined) {
      headers['content-type'] = 'application/json';
      body = JSON.stringify(options.json);
    }
    const raw = await host('http.send', { method, url: target, headers, body });
    const response = new Response(raw);
    if (!response.ok && !options.allowErrors) throw new HttpError(response.status, response.url);
    return response;
  };

  let source = null;
  const define = (name, value) =>
    Object.defineProperty(globalThis, name, { value, writable: false, configurable: false });

  define('http', Object.freeze({
    get: (url, options) => request('GET', url, options),
    post: (url, options) => request('POST', url, options),
  }));
  define('parseHtml', parseHtml);
  define('resolveUrl', resolveUrl);
  define('settings', Object.freeze(host('settings')));
  define('log', (...values) => host('log', values.map((v) =>
    typeof v === 'string' ? v : JSON.stringify(v)).join(' ')));
  define('registerSource', (value) => { source = value; });

  define('__missing', (names) => source == null
    ? null
    : JSON.stringify(names.filter((name) => typeof source[name] !== 'function')));
  define('__invoke', async (name, args) => JSON.stringify((await source[name](args)) ?? null));
})();
''';
