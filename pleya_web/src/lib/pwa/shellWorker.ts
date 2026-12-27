/**
 * Het gedrag van de service worker, los van de worker zelf (DEC-XXX,
 * installeerbare web-app).
 *
 * `src/service-worker/index.ts` hangt deze functies alleen aan de drie
 * gebeurtenissen. Wat ze doen staat hier, met de cache en het netwerk als
 * argument, zodat een gewone test kan bewijzen wat er bij installeren,
 * activeren en ophalen gebeurt. De end-to-end-tests draaien niet in CI; deze
 * wel.
 */
import { cacheName, staleCaches } from './shellPolicy.js';

/** Het deel van `Cache` dat de worker gebruikt. */
export interface ShellCache {
  match(path: string): Promise<Response | undefined>;
  put(path: string, response: Response): Promise<void>;
}

/** Het deel van `CacheStorage` dat de worker gebruikt. */
export interface ShellCaches {
  open(name: string): Promise<ShellCache>;
  keys(): Promise<string[]>;
  delete(name: string): Promise<boolean>;
}

export type ShellFetch = (request: Request) => Promise<Response>;

/**
 * Welk inhoudstype bij welk soort schilbestand hoort, op extensie.
 *
 * Een toelatingslijst, net als de regel voor verzoeken: een soort bestand dat
 * hier niet staat komt niet in de schil. Code, stijl en letters hebben een
 * vast type. Een beeld mag elk beeldtype hebben, omdat een laag ervoor het mag
 * omzetten; HTML of JSON is nooit een beeld. Wie de build een nieuw soort bestand
 * laat meeleveren, voegt het hier toe; een test houdt de map `static` in de
 * gaten.
 */
const SCRIPT_TYPES = ['text/javascript', 'application/javascript', 'application/x-javascript'];
/** Elk beeldtype: een laag ervoor mag een beeld omzetten, het blijft een beeld. */
const ANY_IMAGE = ['image/*'];

const SHELL_CONTENT_TYPES: Readonly<Record<string, readonly string[]>> = {
  js: SCRIPT_TYPES,
  mjs: SCRIPT_TYPES,
  css: ['text/css'],
  json: ['application/json'],
  png: ANY_IMAGE,
  jpg: ANY_IMAGE,
  jpeg: ANY_IMAGE,
  webp: ANY_IMAGE,
  avif: ANY_IMAGE,
  svg: ANY_IMAGE,
  ico: ANY_IMAGE,
  woff2: ['font/woff2'],
  woff: ['font/woff']
};

/** Of een inhoudstype op de lijst staat; `image/*` staat voor elk beeldtype. */
function typeAllowed(expected: readonly string[], contentType: string): boolean {
  return expected.some((entry) =>
    entry.endsWith('/*')
      ? contentType.length > entry.length - 1 && contentType.startsWith(entry.slice(0, -1))
      : entry === contentType
  );
}

/** Waarom dit pad niet in de schil kan, los van het antwoord, of `null`. */
export function shellPathProblem(path: string): string | null {
  if (shellContentTypes(path)) return null;
  const extension = /\.([a-z0-9]+)$/i.exec(new URL(path, 'https://schil.invalid').pathname);
  return extension ? `onbekend soort bestand .${extension[1]}` : 'onbekend soort bestand';
}

/** De inhoudstypen die bij dit pad horen, of `null` voor een onbekend soort. */
export function shellContentTypes(path: string): readonly string[] | null {
  const name = new URL(path, 'https://schil.invalid').pathname.split('/').pop() ?? '';
  const dot = name.lastIndexOf('.');
  if (dot <= 0) return null;
  return SHELL_CONTENT_TYPES[name.slice(dot + 1).toLowerCase()] ?? null;
}

/**
 * Waarom een antwoord niet in de schil mag, of `null` als het mag.
 *
 * De server geeft voor elk pad dat geen bestand is index.html met status 200
 * (de terugval van de clientrouter). Alleen naar de status kijken is dus niet
 * genoeg: een bestand dat tijdens het installeren even ontbreekt, of een laag
 * ervoor die een eigen pagina of een foutmelding als JSON teruggeeft, zou
 * anders onder een .js-pad in de cache komen en daar blijven tot de volgende
 * build. Daarom moet het inhoudstype passen bij het soort bestand; alleen HTML
 * weigeren is niet genoeg.
 */
export function shellResponseProblem(
  path: string,
  response: {
    ok: boolean;
    status: number;
    redirected: boolean;
    type?: string;
    headers: { get(name: string): string | null };
  }
): string | null {
  if (!response.ok) return `status ${response.status}`;
  if (response.redirected) return 'omleiding';
  if (response.type !== undefined && response.type !== 'basic' && response.type !== 'default') {
    return `antwoordtype ${response.type}`;
  }
  const expected = shellContentTypes(path);
  if (!expected) return shellPathProblem(path);
  const header = response.headers.get('content-type');
  if (!header) return 'inhoudstype ontbreekt';
  const contentType = (header.split(';')[0] ?? '').trim().toLowerCase();
  if (!typeAllowed(expected, contentType)) return `inhoudstype ${contentType}`;
  return null;
}

/**
 * Vult de schil van één build, alles of niets.
 *
 * Eerst wordt elk bestand opgehaald, gekeurd en helemaal ingelezen; pas als ze
 * allemaal goed zijn gaat er iets de cache in. Mislukt er een, dan gooit de
 * functie en blijft er geen halve cache achter. De installatie van de worker
 * mislukt daarmee, de vorige worker blijft aan het werk, en de browser
 * probeert het bij een volgende controle opnieuw.
 *
 * Het inlezen is geen detail. Een antwoord waarvan de inhoud nog niet gelezen
 * is houdt zijn verbinding bezet, en een browser opent er maar een handvol per
 * server: wie eerst alle antwoorden verzamelt en dan pas leest, wacht eeuwig
 * op het zevende. De hele schil is enkele megabytes en past in het geheugen.
 *
 * `cache: 'reload'`: de HTTP-cache van de browser mag hier niet tussen
 * zitten, anders bewaart een nieuwe build een oud lettertype of merkbeeld.
 */
export async function installShell(
  version: string,
  paths: readonly string[],
  caches: ShellCaches,
  fetcher: ShellFetch
): Promise<void> {
  // Een soort bestand dat niet op de lijst staat kan nooit slagen; dan wordt er
  // ook niets opgehaald. Anders kost elke paginalading de hele schil.
  for (const path of paths) {
    const problem = shellPathProblem(path);
    if (problem) throw new Error(`schilbestand ${path}: ${problem}`);
  }
  const name = cacheName(version);
  try {
    const responses = await Promise.all(
      paths.map(async (path) => {
        const response = await fetcher(new Request(path, { cache: 'reload' }));
        const problem = shellResponseProblem(path, response);
        if (problem) throw new Error(`schilbestand ${path}: ${problem}`);
        const body = await response.arrayBuffer();
        return [path, body, response.headers] as const;
      })
    );
    const cache = await caches.open(name);
    for (const [path, body, headers] of responses) {
      await cache.put(path, new Response(body, { status: 200, headers }));
    }
  } catch (error) {
    await caches.delete(name);
    throw error;
  }
}

/**
 * De installatie van de worker: de schil vullen en daarna niet wachten tot
 * oude tabbladen sluiten. `skipWaiting` komt pas na een geslaagde schil; een
 * worker met een halve schil mag de vorige nooit verdringen.
 */
export async function handleInstall(
  version: string,
  paths: readonly string[],
  caches: ShellCaches,
  fetcher: ShellFetch,
  skipWaiting: () => Promise<void>
): Promise<void> {
  await installShell(version, paths, caches, fetcher);
  await skipWaiting();
}

/** Het activeren: oude schillen weg, daarna de open tabbladen overnemen. */
export async function handleActivate(
  version: string,
  caches: ShellCaches,
  claim: () => Promise<void>
): Promise<void> {
  await removeStaleShells(version, caches);
  await claim();
}

/** Gooit de schil van elke andere build weg. */
export async function removeStaleShells(version: string, caches: ShellCaches): Promise<string[]> {
  const stale = staleCaches(await caches.keys(), version);
  await Promise.all(stale.map((key) => caches.delete(key)));
  return stale;
}

/**
 * Een schilbestand: uit de cache van deze build, en dan zonder netwerk.
 *
 * Staat het er niet (de browser mag een cache legen), dan gewoon het netwerk,
 * en niets bijschrijven: de schil wordt alleen bij het installeren gevuld.
 */
export async function serveAsset(
  version: string,
  request: Request,
  caches: ShellCaches,
  fetcher: ShellFetch
): Promise<Response> {
  const cache = await caches.open(cacheName(version));
  const cached = await cache.match(new URL(request.url).pathname);
  return cached ?? fetcher(request);
}

/**
 * Een paginanavigatie: altijd het netwerk, en wat de server antwoordt gaat
 * ongewijzigd door, ook een 401 of een 5xx. Alleen als er helemaal geen
 * antwoord komt (geen netwerk) verschijnt de offlinepagina.
 */
export async function serveNavigation(
  request: Request,
  fetcher: ShellFetch,
  offline: () => Response
): Promise<Response> {
  try {
    return await fetcher(request);
  } catch {
    return offline();
  }
}
