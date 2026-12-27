// @vitest-environment node
import { describe, expect, it } from 'vitest';

import { cacheName, shellAssets } from './shellPolicy';
import {
  handleActivate,
  handleInstall,
  installShell,
  removeStaleShells,
  serveAsset,
  serveNavigation,
  shellContentTypes,
  shellResponseProblem,
  type ShellCaches
} from './shellWorker';

/** Een Cache Storage in het geheugen, met wat de worker ervan gebruikt. */
function fakeCaches(initial: Record<string, Record<string, string>> = {}) {
  const stores = new Map<string, Map<string, Response>>();
  for (const [name, entries] of Object.entries(initial)) {
    stores.set(name, new Map(Object.entries(entries).map(([k, v]) => [k, new Response(v)])));
  }
  const caches: ShellCaches = {
    async open(name) {
      let store = stores.get(name);
      if (!store) {
        store = new Map();
        stores.set(name, store);
      }
      const target = store;
      return {
        match: async (path) => target.get(path)?.clone(),
        put: async (path, response) => void target.set(path, response)
      };
    },
    keys: async () => [...stores.keys()],
    delete: async (name) => stores.delete(name)
  };
  return { caches, stores };
}

const js = (body = 'export default 1') =>
  new Response(body, { headers: { 'content-type': 'text/javascript; charset=utf-8' } });
const html = () =>
  new Response('<!doctype html><title>Pleya</title>', {
    headers: { 'content-type': 'text/html; charset=utf-8' }
  });

const PATHS = ['/_app/immutable/a.js', '/_app/immutable/b.js', '/offline.css', '/fonts/Inter.woff2'];

function serverWith(overrides: Record<string, () => Response | Promise<Response>> = {}) {
  const requests: Request[] = [];
  const fetcher = async (request: Request) => {
    requests.push(request);
    const path = new URL(request.url, 'https://pleya.test').pathname;
    const override = overrides[path];
    if (override) return override();
    if (path.endsWith('.css')) return new Response('a{}', { headers: { 'content-type': 'text/css' } });
    if (path.endsWith('.woff2')) return new Response('w', { headers: { 'content-type': 'font/woff2' } });
    return js();
  };
  return { fetcher, requests };
}

// Node kent geen relatieve Request; de worker draait op een origin.
const abs = (path: string) => `https://pleya.test${path}`;
const ABS_PATHS = PATHS.map(abs);

const typed = (type: string | null) =>
  type === null
    ? new Response(new Uint8Array(1))
    : new Response('x', { headers: { 'content-type': type } });

describe('wat in de schil mag', () => {
  it('laat elk soort schilbestand toe met het type dat erbij hoort', () => {
    for (const [path, type] of [
      ['/_app/immutable/entry/start.abc.js', 'text/javascript; charset=utf-8'],
      ['/_app/immutable/entry/start.abc.js', 'application/javascript'],
      ['/_app/immutable/entry/start.abc.js', 'application/x-javascript'],
      ['/_app/immutable/assets/app.abc.css', 'text/css; charset=utf-8'],
      ['/_app/immutable/assets/app.abc.css', 'TEXT/CSS'],
      ['/fonts/Inter-Regular.woff2', 'font/woff2'],
      ['/brand/pleya-app-192.png', 'image/png'],
      // Een laag ervoor mag een beeld omzetten; het blijft een beeld.
      ['/brand/pleya-app-192.png', 'image/webp'],
      ['/brand/pleya-app-192.png', 'image/avif'],
      ['/brand/pleya-mark.svg', 'image/svg+xml'],
      ['/brand/pleya-mark.svg', 'image/png'],
      ['/_app/immutable/data.json', 'application/json'],
      ['https://pleya.test/offline.css?x=1', 'text/css']
    ] as const) {
      expect(shellResponseProblem(path, typed(type)), `${path} als ${type}`).toBeNull();
    }
  });

  it('weigert HTML met status 200: zo ziet de terugval van de server voor een ontbrekend bestand eruit', () => {
    expect(shellResponseProblem('/_app/immutable/a.js', html())).toBe('inhoudstype text/html');
    expect(shellResponseProblem('/_app/immutable/a.js', typed('TEXT/HTML'))).toBe(
      'inhoudstype text/html'
    );
  });

  it('weigert elk ander type dan het soort bestand verwacht, ook als het geen HTML is', () => {
    for (const [path, type] of [
      ['/_app/immutable/a.js', 'application/json'],
      ['/_app/immutable/a.js', 'application/xhtml+xml'],
      ['/_app/immutable/a.js', 'text/plain'],
      ['/_app/immutable/a.js', 'text/css'],
      ['/_app/immutable/a.css', 'text/javascript'],
      ['/_app/immutable/a.css', 'application/json'],
      ['/fonts/Inter-Regular.woff2', 'application/json'],
      ['/fonts/Inter-Regular.woff2', 'text/plain'],
      ['/brand/pleya-app-192.png', 'text/html'],
      ['/brand/pleya-app-192.png', 'application/json'],
      ['/brand/pleya-app-192.png', 'text/plain'],
      ['/brand/pleya-app-192.png', 'application/octet-stream'],
      ['/brand/pleya-app-192.png', 'image/'],
      ['/brand/pleya-app-192.png', 'image'],
      ['/brand/pleya-app-192.png', 'imagery/png'],
      ['/brand/pleya-mark.svg', 'text/html'],
      ['/brand/pleya-mark.svg', 'application/json'],
      ['/_app/immutable/a.js', 'image/png'],
      ['/_app/immutable/a.js', 'text/html'],
      ['/_app/immutable/a.css', 'image/svg+xml'],
      ['/fonts/Inter-Regular.woff2', 'image/png'],
      ['/_app/immutable/data.json', 'text/javascript']
    ] as const) {
      expect(shellResponseProblem(path, typed(type)), `${path} als ${type}`).toBe(
        `inhoudstype ${type}`
      );
    }
  });

  it('weigert een antwoord zonder inhoudstype en een bestand van een onbekend soort', () => {
    expect(shellResponseProblem('/_app/immutable/a.js', typed(null))).toBe('inhoudstype ontbreekt');
    expect(shellResponseProblem('/_app/immutable/a.wasm', typed('application/wasm'))).toBe(
      'onbekend soort bestand .wasm'
    );
    expect(shellResponseProblem('/LICENSE', typed('text/plain'))).toBe('onbekend soort bestand');
  });

  it('kent het soort van elk bestand dat de web-app zelf meelevert', async () => {
    const { readdirSync } = await import('node:fs');
    const { join } = await import('node:path');
    const root = join(import.meta.dirname, '../../../static');
    const files = readdirSync(root, { recursive: true, withFileTypes: true })
      .filter((entry) => entry.isFile())
      .map((entry) => `${entry.parentPath.slice(root.length)}/${entry.name}`.replaceAll('\\', '/'));
    const shell = shellAssets(files);
    expect(shell.length).toBeGreaterThan(5);
    expect(shell).toContain('/fonts/Inter-Regular.woff2');
    for (const path of shell) {
      expect(shellContentTypes(path), path).not.toBeNull();
    }
  });

  it('weigert een foutstatus, een omleiding en een antwoord van elders', () => {
    const path = '/_app/immutable/a.js';
    expect(shellResponseProblem(path, new Response('x', { status: 404 }))).toBe('status 404');
    expect(shellResponseProblem(path, new Response('x', { status: 500 }))).toBe('status 500');
    const headers = new Headers({ 'content-type': 'text/javascript' });
    expect(shellResponseProblem(path, { ok: true, status: 200, redirected: true, headers })).toBe(
      'omleiding'
    );
    expect(
      shellResponseProblem(path, {
        ok: true,
        status: 200,
        redirected: false,
        type: 'opaque',
        headers
      })
    ).toBe('antwoordtype opaque');
  });
});

describe('de schil installeren', () => {
  it('bewaart elk bestand van de build, opgehaald langs de HTTP-cache heen', async () => {
    const { caches, stores } = fakeCaches();
    const { fetcher, requests } = serverWith();
    await installShell('1', ABS_PATHS, caches, fetcher);
    expect([...(stores.get(cacheName('1'))?.keys() ?? [])]).toEqual(ABS_PATHS);
    expect(requests.map((request) => request.cache)).toEqual(PATHS.map(() => 'reload'));
  });

  it('leest elk antwoord meteen in, zodat een beperkt aantal verbindingen de installatie niet vastzet', async () => {
    // Twee verbindingen; een verbinding komt pas vrij als de inhoud gelezen is.
    let free = 2;
    const waiting: (() => void)[] = [];
    const release = () => {
      free += 1;
      waiting.shift()?.();
    };
    const fetcher = async () => {
      while (free === 0) await new Promise<void>((done) => waiting.push(done));
      free -= 1;
      const body = new ReadableStream<Uint8Array>(
        {
          pull(controller) {
            controller.enqueue(new TextEncoder().encode('inhoud'));
            controller.close();
            release();
          }
        },
        { highWaterMark: 0 }
      );
      return new Response(body, { headers: { 'content-type': 'text/javascript' } });
    };
    const { caches, stores } = fakeCaches();
    const scripts = ['a', 'b', 'c', 'd'].map((name) => abs(`/_app/immutable/${name}.js`));
    await installShell('1', scripts, caches, fetcher);
    const stored = stores.get(cacheName('1'));
    expect(stored?.size).toBe(PATHS.length);
    expect(await stored?.get(scripts[3] ?? '')?.text()).toBe('inhoud');
    expect(stored?.get(scripts[3] ?? '')?.headers.get('content-type')).toBe('text/javascript');
  }, 3000);

  it('mislukt als de server voor een bestand index.html teruggeeft, en laat geen halve cache achter', async () => {
    const { caches, stores } = fakeCaches();
    const { fetcher } = serverWith({ '/_app/immutable/b.js': html });
    await expect(installShell('2', ABS_PATHS, caches, fetcher)).rejects.toThrow(
      /b\.js: inhoudstype text\/html/
    );
    expect(stores.has(cacheName('2'))).toBe(false);
  });

  it('weigert een onbekend soort bestand voordat er iets opgehaald wordt', async () => {
    const { caches, stores } = fakeCaches();
    const { fetcher, requests } = serverWith();
    await expect(
      installShell('2', [...ABS_PATHS, abs('/_app/immutable/x.wasm')], caches, fetcher)
    ).rejects.toThrow(/x\.wasm: onbekend soort bestand \.wasm/);
    expect(requests).toHaveLength(0);
    expect(stores.size).toBe(0);
  });

  it('mislukt als een laag ervoor JSON teruggeeft voor een codebestand, ook met status 200', async () => {
    const { caches, stores } = fakeCaches();
    const { fetcher } = serverWith({
      '/_app/immutable/a.js': () =>
        new Response('{"error":"onderhoud"}', { headers: { 'content-type': 'application/json' } })
    });
    await expect(installShell('2', ABS_PATHS, caches, fetcher)).rejects.toThrow(
      /a\.js: inhoudstype application\/json/
    );
    expect(stores.size).toBe(0);
  });

  it('mislukt bij een foutstatus en bij een netwerkfout, ook zonder halve cache', async () => {
    for (const broken of [
      () => new Response('x', { status: 502 }),
      () => Promise.reject(new TypeError('geen netwerk'))
    ]) {
      const { caches, stores } = fakeCaches();
      const { fetcher } = serverWith({ '/offline.css': broken });
      await expect(installShell('2', ABS_PATHS, caches, fetcher)).rejects.toThrow();
      expect(stores.size).toBe(0);
    }
  });

  it('ruimt op als het schrijven halverwege mislukt, bijvoorbeeld bij een volle opslag', async () => {
    const { caches, stores } = fakeCaches();
    const open = caches.open.bind(caches);
    let puts = 0;
    caches.open = async (name) => {
      const cache = await open(name);
      return {
        match: cache.match,
        put: async (path, response) => {
          puts += 1;
          if (puts === 3) throw new DOMException('vol', 'QuotaExceededError');
          await cache.put(path, response);
        }
      };
    };
    await expect(installShell('2', ABS_PATHS, caches, serverWith().fetcher)).rejects.toThrow('vol');
    expect(stores.has(cacheName('2'))).toBe(false);
  });

  it('laat de schil van de vorige build staan als de nieuwe mislukt', async () => {
    const { caches, stores } = fakeCaches({ [cacheName('1')]: { [abs('/_app/immutable/a.js')]: 'oud' } });
    const { fetcher } = serverWith({ '/_app/immutable/a.js': html });
    await expect(installShell('2', ABS_PATHS, caches, fetcher)).rejects.toThrow();
    expect([...stores.keys()]).toEqual([cacheName('1')]);
  });

  it('neemt het pas over na een geslaagde schil, en nooit na een mislukte', async () => {
    let skipped = 0;
    const skip = async () => void (skipped += 1);

    const good = fakeCaches();
    await handleInstall('2', ABS_PATHS, good.caches, serverWith().fetcher, skip);
    expect(skipped).toBe(1);
    expect(good.stores.get(cacheName('2'))?.size).toBe(PATHS.length);

    const bad = fakeCaches();
    const broken = serverWith({ '/_app/immutable/a.js': html });
    await expect(handleInstall('3', ABS_PATHS, bad.caches, broken.fetcher, skip)).rejects.toThrow();
    expect(skipped).toBe(1);
  });
});

describe('activeren', () => {
  it('gooit de schil van elke andere build weg en neemt daarna de tabbladen over', async () => {
    const { caches, stores } = fakeCaches({
      [cacheName('1')]: { '/a': 'oud' },
      [cacheName('2')]: { '/a': 'nieuw' },
      'iets-anders': { '/x': 'x' }
    });
    const order: string[] = [];
    await handleActivate('2', caches, async () => {
      order.push(`claim met ${[...stores.keys()].join(',')}`);
    });
    expect([...stores.keys()]).toEqual([cacheName('2'), 'iets-anders']);
    expect(order).toEqual([`claim met ${cacheName('2')},iets-anders`]);
  });

  it('meldt welke schillen weg zijn', async () => {
    const { caches } = fakeCaches({ [cacheName('1')]: {}, [cacheName('2')]: {} });
    expect(await removeStaleShells('2', caches)).toEqual([cacheName('1')]);
  });
});

describe('een schilbestand ophalen', () => {
  it('komt uit de cache van deze build, zonder het netwerk te vragen', async () => {
    const { caches } = fakeCaches({ [cacheName('2')]: { '/_app/immutable/a.js': 'uit de cache' } });
    const { fetcher, requests } = serverWith();
    const response = await serveAsset('2', new Request(abs('/_app/immutable/a.js')), caches, fetcher);
    expect(await response.text()).toBe('uit de cache');
    expect(requests).toHaveLength(0);
  });

  it('leest niet uit de schil van een andere build', async () => {
    const { caches } = fakeCaches({ [cacheName('1')]: { '/_app/immutable/a.js': 'oud' } });
    const { fetcher, requests } = serverWith();
    const response = await serveAsset('2', new Request(abs('/_app/immutable/a.js')), caches, fetcher);
    expect(await response.text()).toBe('export default 1');
    expect(requests).toHaveLength(1);
  });

  it('valt terug op het netwerk als de cache geleegd is, en schrijft niets bij', async () => {
    const { caches, stores } = fakeCaches();
    const { fetcher, requests } = serverWith();
    const response = await serveAsset('2', new Request(abs('/offline.css')), caches, fetcher);
    expect(await response.text()).toBe('a{}');
    expect(requests).toHaveLength(1);
    expect(stores.get(cacheName('2'))?.size ?? 0).toBe(0);
  });
});

describe('een paginanavigatie', () => {
  const offline = () => new Response('offline', { status: 503 });

  it('geeft door wat de server antwoordt, ook een fout', async () => {
    for (const status of [200, 401, 403, 404, 500, 502, 503]) {
      const body = status === 200 ? 'app' : `fout ${status}`;
      const response = await serveNavigation(
        new Request(abs('/libraries')),
        async () => new Response(body, { status }),
        offline
      );
      expect(response.status, String(status)).toBe(status);
      expect(await response.text()).toBe(body);
    }
  });

  it('toont de offlinepagina alleen als er geen antwoord komt', async () => {
    const response = await serveNavigation(
      new Request(abs('/libraries')),
      () => Promise.reject(new TypeError('Failed to fetch')),
      offline
    );
    expect(await response.text()).toBe('offline');
  });
});

// De worker zelf hangt alleen deze functies aan de drie gebeurtenissen. Raakt
// hij de cache daarbuiten aan, dan geldt wat hierboven bewezen is niet meer.
describe('src/service-worker/index.ts', () => {
  it('gebruikt de geteste functies en raakt de cache zelf niet aan', async () => {
    const { readFileSync } = await import('node:fs');
    const { join } = await import('node:path');
    const source = readFileSync(
      join(import.meta.dirname, '../../service-worker/index.ts'),
      'utf8'
    ).replace(/\/\*[\s\S]*?\*\/|\/\/.*$/gm, '');
    for (const name of ['handleInstall(', 'handleActivate(', 'serveAsset(', 'serveNavigation(', 'decide(']) {
      expect(source, name).toContain(name);
    }
    for (const forbidden of ['.put(', '.add(', '.addAll(', '.match(', 'caches.open', 'caches.delete']) {
      expect(source, forbidden).not.toContain(forbidden);
    }
    expect(source).toContain('self.skipWaiting()');
    expect(source).toContain('self.clients.claim()');
  });
});
