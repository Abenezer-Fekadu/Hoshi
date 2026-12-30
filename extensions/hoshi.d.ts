// Everything an extension can use. Editors read this file to give you
// completion and type checking in plain JavaScript.

type MediaType = 'anime' | 'manga';

interface Element {
  /** All descendants matching a CSS selector. */
  select(css: string): Element[];
  /** The first match, or null. */
  selectOne(css: string): Element | null;
  /** Text with whitespace collapsed. */
  readonly text: string;
  /** Text exactly as written. Use it for the contents of <script>. */
  readonly rawText: string;
  readonly html: string;
  attr(name: string): string | null;
  /** An attribute such as href or src, as an absolute URL. */
  absUrl(name: string): string | null;
}

interface RequestOptions {
  query?: Record<string, string | number | undefined | null>;
  headers?: Record<string, string>;
  /** Do not throw when the status is not 2xx. */
  allowErrors?: boolean;
}

interface PostOptions extends RequestOptions {
  /** Send exactly one of these. */
  form?: Record<string, string | number>;
  json?: unknown;
  body?: string;
}

interface Response {
  readonly status: number;
  readonly ok: boolean;
  /** The final address, after redirects. */
  readonly url: string;
  readonly headers: Record<string, string>;
  readonly text: string;
  json(): any;
  document(): Element;
}

interface RemoteFile {
  url: string;
  headers?: Record<string, string>;
}

interface Entry {
  id: string;
  type: MediaType;
  title: string;
  cover?: string | RemoteFile;
}

interface EntryPage {
  entries: Entry[];
  hasNextPage: boolean;
}

interface Unit {
  id: string;
  title: string;
  number?: number;
  /** The volume it is, or is part of. Leave out `number` for a whole volume. */
  volume?: number;
  /**
   * When it came out: ISO 8601 such as "2026-04-30", or as the site writes it,
   * such as "Apr 30, 2026" or "3 days ago". Also seconds or milliseconds since
   * 1970. Shown next to its name.
   */
  publishedAt?: string | number;
  /** Of an episode: a picture from it, what happens in it, and how long it is. */
  image?: string | RemoteFile;
  description?: string;
  minutes?: number;
  /** Its page in a browser. Without it, the one of the title is opened. */
  webUrl?: string;
}

interface Details extends Entry {
  description?: string;
  author?: string;
  genres?: string[];
  status?: 'ongoing' | 'completed' | 'hiatus' | 'unknown';
  webUrl?: string;
  /** First episode or chapter first. */
  units: Unit[];
}

interface Stream extends RemoteFile {
  label: string;
  height?: number;
  subtitles?: (RemoteFile & { label: string; language?: string })[];
}

interface Server {
  /** Given back to streams(). Often the address of the player. */
  id: string;
  /** Such as "Server 1". Keep it the same between episodes. */
  name: string;
  audio?: 'sub' | 'dub' | 'raw';
  /** The code of what is spoken or, when subtitled, written, such as "en". */
  language?: string;
}

interface Located {
  id: string;
  type: MediaType;
}

interface FilterOption {
  value: string;
  /** Default: the value. */
  label?: string;
}

/** A way to narrow down the titles of the site. The app draws it. */
interface Filter {
  /** What was chosen comes back to search() under this name. */
  key: string;
  title: string;
  /** "one" of the options, "many" of them, a "toggle", or "text" to type. */
  kind: 'one' | 'many' | 'toggle' | 'text';
  /** For "one" and "many". */
  options?: (string | FilterOption)[];
  /** For "many": options can be ruled out too. Those come back as "not:key". */
  exclude?: boolean;
}

interface Source {
  browse(args: { listing: 'popular' | 'latest'; type: MediaType; page: number }): Promise<EntryPage>;
  /**
   * "filters" holds what was chosen, always as lists: { genre: ['drama'] }. A
   * toggle that is on gives ['true']. With filters, "query" can be empty.
   * Apps before 0.12.0 leave "filters" out.
   */
  search(args: {
    query: string;
    type: MediaType;
    page: number;
    filters?: Record<string, string[]>;
  }): Promise<EntryPage>;
  /** What search() can be narrowed down by. */
  filters?(args: { type: MediaType }): Promise<Filter[]> | Filter[];
  /**
   * The title that an address of the site is about, or null. The app asks when
   * somebody pastes a link to one of the extension's hosts.
   */
  locate?(args: { url: string }): Promise<Located | null> | Located | null;
  details(args: { id: string; type: MediaType }): Promise<Details>;
  /** Required when the manifest lists "manga". */
  pages?(args: { id: string }): Promise<RemoteFile[]>;
  /** For sites that offer an episode in several places. Best one first. */
  servers?(args: { id: string }): Promise<Server[]>;
  /**
   * Required when the manifest lists "anime". Best stream first. "server" is
   * the id of the chosen server, and missing when there are no servers().
   */
  streams?(args: { id: string; server?: string }): Promise<Stream[]>;
}

/** Call this once, at the top level of main.js. */
declare function registerSource(source: Source): void;

declare const http: {
  get(url: string, options?: RequestOptions): Promise<Response>;
  post(url: string, options?: PostOptions): Promise<Response>;
};

declare function parseHtml(text: string, baseUrl?: string): Element;
declare function resolveUrl(base: string, path: string): string;

/**
 * What your site.json describes, when there is one. A main.js beside it can
 * replace a part: registerSource({ ...site, async pages({ id }) { … } })
 */
declare const site: Source;

/** Turns the contents of a site.json into a source. */
declare function defineSite(config: object): Source;

/**
 * Values of the settings declared in the manifest. Toggles are "true"/"false".
 * "language" is the chosen one of the manifest's "languages".
 */
declare const settings: Readonly<Record<string, string>>;

/** Shown in the console while developing. */
declare function log(...values: unknown[]): void;
