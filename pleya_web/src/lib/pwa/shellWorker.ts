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
 * Waarom een antwoord niet in de schil mag, of `null` als het mag.
 *
 * De server geeft voor elk pad dat geen bestand is index.html met status 200
 * (de terugval van de clientrouter). Alleen naar de status kijken is dus niet
 * genoeg: een bestand dat tijdens het installeren even ontbreekt, of een laag
 * ervoor die een eigen pagina teruggeeft, zou anders als HTML onder een
 * .js-pad in de cache komen en daar blijven tot de volgende build. Geen enkel
 * schilbestand is HTML (`shellAssets` laat ze weg), dus HTML is hier altijd
 * fout.
 */
export function shellResponseProblem(response: {
  ok: boolean;
  status: number;
  redirected: boolean;
  type?: string;
  headers: { get(name: string): string | null };
}): string | null {
  if (!response.ok) return `status ${response.status}`;
  if (response.redirected) return 'omleiding';
  if (response.type !== undefined && response.type !== 'basic' && response.type !== 'default') {
    return `antwoordtype ${response.type}`;
  }
  const contentType = (response.headers.get('content-type') ?? '').toLowerCase();
  if (contentType.startsWith('text/html')) return 'text/html';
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
  const name = cacheName(version);
  try {
    const responses = await Promise.all(
      paths.map(async (path) => {
        const response = await fetcher(new Request(path, { cache: 'reload' }));
        const problem = shellResponseProblem(response);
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
