/**
 * Wat de service worker met een verzoek doet, als pure functie (DEC-XXX,
 * installeerbare web-app).
 *
 * De worker bewaart alleen de statische schil: de bestanden die de build zelf
 * opsomt. Alles wat van een gebruiker is (de API, artwork, streams,
 * ondertitels) gaat ongemoeid naar het netwerk. De regel is daarom een
 * toelatingslijst en geen uitsluitingslijst: een verzoek dat niet letterlijk in
 * de lijst van de build staat en geen paginanavigatie is, raakt de worker niet
 * aan. De uitsluitingen erboven zijn een tweede slot voor het geval een bestand
 * ooit onder een protocolpad terechtkomt.
 *
 * Los van de worker zelf, zodat de regel met een gewone test te bewijzen is.
 */

/** `ignore`: de worker antwoordt niet. `asset`: uit de schil. `navigate`: netwerk, anders de offlinepagina. */
export type ShellDecision = 'ignore' | 'asset' | 'navigate';

export interface ShellRequest {
  method: string;
  url: string;
  /** `Request.mode`; een paginanavigatie is `navigate`. */
  mode: string;
  hasAuthorization: boolean;
  /** Een Range-verzoek is media en hoort nooit bij de schil. */
  hasRange: boolean;
}

/**
 * Paden van de server zelf, buiten de web-app: het protocol, MCP en de twee
 * gezondheidsroutes (`pleya_server/internal/api/routes.go`).
 */
const SERVER_PREFIXES = ['/pleya', '/mcp', '/healthz', '/readyz'] as const;

export function isServerPath(pathname: string): boolean {
  return SERVER_PREFIXES.some((prefix) => pathname === prefix || pathname.startsWith(`${prefix}/`));
}

/**
 * Bestanden uit de build die de worker toch niet bewaart: het manifest moet
 * vers van de server komen, en de licentietekst van de letter is geen schil.
 */
const NOT_SHELL = new Set(['/manifest.webmanifest', '/fonts/OFL.txt']);

/** De paden die in de schil horen, uit wat de build opsomt. */
export function shellAssets(paths: readonly string[]): string[] {
  return paths.filter(
    (path) => !NOT_SHELL.has(path) && !isServerPath(path) && !path.endsWith('.html')
  );
}

export function decide(
  request: ShellRequest,
  origin: string,
  assets: ReadonlySet<string>
): ShellDecision {
  if (request.method !== 'GET') return 'ignore';
  if (request.hasAuthorization || request.hasRange) return 'ignore';

  let url: URL;
  try {
    url = new URL(request.url);
  } catch {
    return 'ignore';
  }
  if (url.origin !== origin) return 'ignore';
  if (isServerPath(url.pathname)) return 'ignore';

  if (request.mode === 'navigate') return 'navigate';
  // Een bestand met een zoekdeel is niet het bestand uit de build.
  if (url.search === '' && assets.has(url.pathname)) return 'asset';
  return 'ignore';
}

/** De naam van de cache van één build. Een andere build is een andere cache. */
export const CACHE_PREFIX = 'pleya-shell-';

export function cacheName(version: string): string {
  return `${CACHE_PREFIX}${version}`;
}

/** Welke caches bij het activeren weg moeten: elke schil van een andere build. */
export function staleCaches(keys: readonly string[], version: string): string[] {
  return keys.filter((key) => key.startsWith(CACHE_PREFIX) && key !== cacheName(version));
}

export type OfflineLocale = 'en' | 'nl';

/** De taal van de offlinepagina. De worker kan niet bij de bewaarde keuze, dus de browsertalen beslissen. */
export function offlineLocale(preferred: readonly string[]): OfflineLocale {
  for (const tag of preferred) {
    const base = tag.toLowerCase().split('-')[0];
    if (base === 'nl' || base === 'en') return base;
  }
  return 'en';
}

export interface OfflineText {
  title: string;
  body: string;
  retry: string;
}

function escapeHtml(value: string): string {
  return value
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

/**
 * De offlinepagina. Geen script en geen inline stijl; de link zonder doel laadt
 * hetzelfde adres opnieuw, en dan beslist het netwerk weer.
 */
export function offlineHtml(locale: OfflineLocale, text: OfflineText): string {
  return `<!doctype html>
<html lang="${locale}">
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover" />
    <meta name="theme-color" content="#141414" />
    <title>${escapeHtml(text.title)}</title>
    <link rel="stylesheet" href="/offline.css" />
  </head>
  <body>
    <main>
      <img src="/brand/pleya-mark-256.png" alt="" width="64" height="64" />
      <h1>${escapeHtml(text.title)}</h1>
      <p>${escapeHtml(text.body)}</p>
      <a href="">${escapeHtml(text.retry)}</a>
    </main>
  </body>
</html>
`;
}

/** De CSP van de offlinepagina: alleen de eigen stijl, letter en het merkbeeld. */
export const OFFLINE_CSP =
  "default-src 'none'; style-src 'self'; font-src 'self'; img-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'";
