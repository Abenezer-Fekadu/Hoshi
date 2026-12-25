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
  /** ISO 8601, such as "2026-04-30". */
  publishedAt?: string;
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

interface Source {
  browse(args: { listing: 'popular' | 'latest'; type: MediaType; page: number }): Promise<EntryPage>;
  search(args: { query: string; type: MediaType; page: number }): Promise<EntryPage>;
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
