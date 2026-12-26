import { createServer, type Server } from 'node:http';
import type { AddressInfo } from 'node:net';

import { expect, test, type Page, type Response } from '@playwright/test';

import {
  expectShell,
  label,
  PASSWORD,
  SETUP_CODE,
  setupRequired,
  signIn as signInExisting,
  USERNAME
} from './helpers';

/**
 * De installeerbare web-app (DEC-XXX), gemeten op de draaiende binary: het
 * manifest, de service worker en vooral wat die worker níét bewaart.
 *
 * De worker bewaart alleen de statische schil. Wat van een gebruiker is (de
 * API, artwork, streams, ondertitels) hoort nooit in de Cache Storage te
 * staan; daarom hoeft afmelden daar niets te wissen, en de laatste test leest
 * de opslag na een sessie terug om dat te bewijzen.
 */

/**
 * Inloggen, ook als deze spec als eerste en enige tegen een verse server
 * draait. Een nieuwe eigenaar blijft na het inwisselen van de setupcode in de
 * installatiehulp op /setup staan; de app zelf is er dan al, dus de test gaat
 * daarna naar de wortel.
 */
async function signIn(page: Page): Promise<void> {
  await page.goto('/');
  if (!(await setupRequired(page))) {
    await signInExisting(page);
    return;
  }
  await page.waitForURL('**/setup');
  await page.getByLabel(label('en', 'setup.code')).fill(SETUP_CODE);
  await page.getByLabel(label('en', 'setup.username')).fill(USERNAME);
  await page.getByLabel(label('en', 'setup.password'), { exact: true }).fill(PASSWORD);
  await page.getByRole('button', { name: label('en', 'setup.submit') }).click();
  await expect(page.getByLabel(label('en', 'setup.code'))).toHaveCount(0, { timeout: 20_000 });
  await expect.poll(() => setupRequired(page)).toBe(false);
  await page.goto('/');
  await expectShell(page);
}

/** Wat in de schil mag staan. Alles daarbuiten is een fout. */
const SHELL_PATH = /^\/(_app\/immutable\/|fonts\/|brand\/|providers\/|offline\.css$)/;

/** Wacht tot de worker actief is en deze pagina beheert. */
async function workerReady(page: Page): Promise<void> {
  await page.evaluate(async () => {
    await navigator.serviceWorker.ready;
    if (!navigator.serviceWorker.controller) {
      await new Promise<void>((done) =>
        navigator.serviceWorker.addEventListener('controllerchange', () => done(), { once: true })
      );
    }
  });
}

interface CacheEntry {
  cache: string;
  path: string;
  type: string;
}

/** Elke sleutel in elke cache van dit origin, met het type van het antwoord. */
async function readCacheStorage(page: Page): Promise<CacheEntry[]> {
  return page.evaluate(async () => {
    const out: { cache: string; path: string; type: string }[] = [];
    for (const name of await caches.keys()) {
      const cache = await caches.open(name);
      for (const request of await cache.keys()) {
        const response = await cache.match(request);
        const url = new URL(request.url);
        out.push({
          cache: name,
          path: url.pathname + url.search,
          type: response?.headers.get('content-type') ?? ''
        });
      }
    }
    return out;
  });
}

function pathOf(response: Response): string {
  return new URL(response.url()).pathname;
}

test.describe('installeerbare web-app', () => {
  test('het manifest is geldig en de app is installeerbaar', async ({ page }) => {
    await page.goto('/');
    const link = page.locator('link[rel="manifest"]');
    await expect(link).toHaveAttribute('href', '/manifest.webmanifest');
    await expect(link).toHaveAttribute('crossorigin', 'use-credentials');

    const response = await page.request.get('/manifest.webmanifest');
    expect(response.status()).toBe(200);
    expect(response.headers()['content-type']).toBe('application/manifest+json');
    expect(response.headers()['cache-control']).toBe('no-cache');

    const manifest = (await response.json()) as {
      name: string;
      display: string;
      start_url: string;
      scope: string;
      icons: { src: string; sizes: string; purpose: string }[];
    };
    expect(manifest).toMatchObject({
      name: 'Pleya',
      display: 'standalone',
      start_url: '/',
      scope: '/'
    });
    expect(manifest.icons.map((icon) => `${icon.sizes} ${icon.purpose}`)).toEqual([
      '192x192 any',
      '512x512 any',
      '512x512 maskable'
    ]);
    for (const icon of manifest.icons) {
      const image = await page.request.get(icon.src);
      expect(image.status(), icon.src).toBe(200);
      expect(image.headers()['content-type'], icon.src).toBe('image/png');
    }

    // Het oordeel van de browser zelf, en niet alleen onze lezing van het
    // bestand: Chromium somt op wat installeren in de weg staat.
    await workerReady(page);
    const cdp = await page.context().newCDPSession(page);
    const parsed = await cdp.send('Page.getAppManifest');
    expect(parsed.errors).toEqual([]);
    expect(parsed.url).toContain('/manifest.webmanifest');
    const { installabilityErrors } = await cdp.send('Page.getInstallabilityErrors');
    expect(installabilityErrors).toEqual([]);
  });

  test('de tags voor het beginscherm van iOS staan in de pagina', async ({ page }) => {
    await page.goto('/');
    await expect(page.locator('meta[name="apple-mobile-web-app-capable"]')).toHaveAttribute(
      'content',
      'yes'
    );
    await expect(
      page.locator('meta[name="apple-mobile-web-app-status-bar-style"]')
    ).toHaveAttribute('content', 'black');
    await expect(page.locator('meta[name="viewport"]')).toHaveAttribute(
      'content',
      /viewport-fit=cover/
    );
    const icon = await page.locator('link[rel="apple-touch-icon"]').getAttribute('href');
    expect((await page.request.get(icon ?? '')).headers()['content-type']).toBe('image/png');
  });

  test('de service worker is actief op de wortel en komt vers van de server', async ({ page }) => {
    await page.goto('/');
    await workerReady(page);
    const state = await page.evaluate(async () => {
      const registration = await navigator.serviceWorker.ready;
      return {
        scope: registration.scope,
        state: registration.active?.state,
        script: registration.active?.scriptURL,
        controlled: navigator.serviceWorker.controller !== null
      };
    });
    const origin = new URL(page.url()).origin;
    // De worker heeft net de pagina overgenomen; `activated` volgt daar direct op.
    expect(['activating', 'activated']).toContain(state.state);
    expect(state).toMatchObject({
      scope: `${origin}/`,
      script: `${origin}/service-worker.js`,
      controlled: true
    });

    const script = await page.request.get('/service-worker.js');
    expect(script.headers()['cache-control']).toBe('no-cache');
    expect(script.headers()['content-type']).toContain('text/javascript');
    expect(script.headers()['service-worker-allowed']).toBeUndefined();
  });

  test('schilbestanden lopen via de worker en de API niet', async ({
    page
  }) => {
    await signIn(page);
    await workerReady(page);

    const responses: Response[] = [];
    page.on('response', (response) => responses.push(response));
    await page.reload();
    await expectShell(page);
    await page.waitForLoadState('networkidle');

    const shell = responses.filter((r) => SHELL_PATH.test(pathOf(r)));
    expect(shell.length, 'geen schilbestand geladen').toBeGreaterThan(3);
    expect(shell.some((r) => pathOf(r).startsWith('/_app/immutable/'))).toBe(true);
    for (const response of shell) {
      expect(response.fromServiceWorker(), pathOf(response)).toBe(true);
    }

    const api = responses.filter((r) => pathOf(r).startsWith('/pleya/'));
    expect(api.length, 'geen API-verzoek gezien').toBeGreaterThan(0);
    for (const response of api) {
      expect(response.fromServiceWorker(), pathOf(response)).toBe(false);
    }
  });

  test('na een sessie staat er niets van een gebruiker in de Cache Storage', async ({ page }) => {
    await signIn(page);
    await workerReady(page);

    // Een gewone ronde door de app: Home, een bibliotheek, een titel, zoeken.
    const seen: string[] = [];
    // Het accesstoken van een cookiesessie leeft alleen in het geheugen van de
    // pagina; de bearer komt daarom van een verzoek dat de app zelf doet.
    let bearer = '';
    page.on('response', (response) => {
      if (!pathOf(response).startsWith('/pleya/')) return;
      seen.push(pathOf(response));
      bearer = response.request().headers()['authorization'] ?? bearer;
    });
    await page.reload();
    await expectShell(page);
    await page.goto('/libraries');
    await expectShell(page);
    await page.getByRole('main').getByRole('link').first().click();
    await page.waitForLoadState('networkidle');
    await page.goto('/search?q=a');
    await expectShell(page);
    await page.waitForLoadState('networkidle');

    // En dezelfde verzoeken nog eens rechtstreeks, met de bearer van deze
    // sessie: wat de app net ophaalde (catalogus, en artwork als de server dat
    // heeft), plus een verzoek naar het protocol zonder header.
    expect(bearer, 'geen verzoek met een bearer gezien').toMatch(/^Bearer /);
    const again = [...new Set(seen)].slice(0, 25);
    expect(again.some((path) => path.startsWith('/pleya/v1/libraries'))).toBe(true);
    const statuses = await page.evaluate(
      async ({ authorization, paths }) => {
        const out: number[] = [];
        for (const path of paths) {
          const response = await fetch(path, { headers: { Authorization: authorization } });
          await response.arrayBuffer();
          out.push(response.status);
        }
        await fetch('/pleya/v1/info').then((r) => r.text());
        return out;
      },
      { authorization: bearer, paths: again }
    );
    expect(statuses.filter((status) => status === 200).length).toBeGreaterThan(2);
    // Of er artwork bij zat hangt van de server af; het staat in het verslag.
    test.info().annotations.push({
      type: 'artwork',
      description: `${seen.filter((path) => path.startsWith('/pleya/v1/artwork/')).length} artworkantwoorden in deze sessie`
    });
    expect(seen.length, 'de sessie deed geen API-verzoeken').toBeGreaterThan(5);

    await page.goto('/server');
    await page.getByRole('button', { name: label('en', 'common.logout') }).click();
    await page.waitForURL('**/login');

    const entries = await readCacheStorage(page);
    expect(entries.length, 'de schil is leeg; dan meet deze test niets').toBeGreaterThan(5);
    for (const entry of entries) {
      expect(entry.cache, entry.path).toMatch(/^pleya-shell-/);
      expect(entry.path, 'buiten de schil').toMatch(SHELL_PATH);
      expect(entry.path, 'een protocolpad in de cache').not.toMatch(/^\/(pleya|mcp)(\/|$)/);
      expect(entry.type, entry.path).not.toContain('json');
      expect(entry.type, entry.path).not.toContain('text/html');
    }
    expect(new Set(entries.map((entry) => entry.cache)).size, 'meer dan één schil').toBe(1);
  });
});

for (const [locale, tag] of [
  ['nl', 'nl-NL'],
  ['en', 'en-US']
] as const) {
  test.describe(`zonder netwerk (${locale})`, () => {
    test.use({ locale: tag });

    test('toont de offlinepagina en komt terug zodra het netwerk er weer is', async ({
      page,
      context
    }) => {
      await page.goto('/');
      await workerReady(page);

      await context.setOffline(true);
      const response = await page.goto('/libraries');
      expect(response?.status()).toBe(503);
      expect(response?.fromServiceWorker()).toBe(true);
      expect(response?.headers()['content-security-policy']).toContain("default-src 'none'");

      await expect(page.locator('html')).toHaveAttribute('lang', locale);
      await expect(page.getByRole('heading', { level: 1 })).toHaveText(
        label(locale, 'offline.title')
      );
      await expect(page.getByRole('main')).toContainText(label(locale, 'offline.body'));
      // De stijl en het merkbeeld komen uit de schil, ook zonder netwerk.
      const background = await page.evaluate(
        () => getComputedStyle(document.documentElement).backgroundColor
      );
      expect(background).toBe('rgb(20, 20, 20)');
      const loaded = await page
        .locator('img')
        .evaluate((img: HTMLImageElement) => img.complete && img.naturalWidth > 0);
      expect(loaded).toBe(true);

      // Opnieuw proberen zonder netwerk blijft dezelfde pagina.
      const retry = page.getByRole('link', { name: label(locale, 'common.retry') });
      await retry.click();
      await expect(page.getByRole('heading', { level: 1 })).toHaveText(
        label(locale, 'offline.title')
      );
      expect(new URL(page.url()).pathname).toBe('/libraries');

      await context.setOffline(false);
      await page.getByRole('link', { name: label(locale, 'common.retry') }).click();
      await expect(page).toHaveTitle('Pleya');
      await expect(page.getByRole('heading', { name: label(locale, 'offline.title') })).toHaveCount(
        0
      );
    });
  });
}

/**
 * Een doorgeefluik voor de server onder test, op een eigen poort en dus een
 * eigen origin met een eigen worker. Het doet drie dingen die de echte server
 * niet kan en die nodig zijn om de worker te betrappen:
 *
 * - het telt wat er werkelijk bij de server aankomt. `fromServiceWorker()` is
 *   ook waar voor een worker die de cache overslaat en zelf het netwerk vraagt;
 *   alleen de teller ziet het verschil;
 * - het zet `no-store` op elk antwoord, zodat de HTTP-cache van de browser een
 *   uitblijvend verzoek niet kan verklaren. Dan blijft alleen de Cache Storage
 *   over;
 * - het kan een fout geven voor een navigatie (de echte server geeft voor elk
 *   pad buiten het protocol de app met status 200), en het kan voor één
 *   schilbestand de app teruggeven zoals de server doet voor een bestand dat er
 *   niet is.
 */
interface Relay {
  origin: string;
  /** Paden die de server zag, in volgorde. */
  seen: string[];
  /** Dit schilpad krijgt index.html met status 200, of niets als het leeg is. */
  htmlFor: string;
  close(): Promise<void>;
}

const RELAY_STATUS = /^\/__status\/(\d{3})$/;

async function startRelay(upstream: string): Promise<Relay> {
  const relay: Relay = { origin: '', seen: [], htmlFor: '', close: async () => undefined };
  const server: Server = createServer((request, response) => {
    void (async () => {
      const url = request.url ?? '/';
      const path = new URL(url, upstream).pathname;
      relay.seen.push(path);
      const status = RELAY_STATUS.exec(path);
      if (status) {
        response.writeHead(Number(status[1]), {
          'content-type': 'text/html; charset=utf-8',
          'cache-control': 'no-store'
        });
        response.end(`<!doctype html><title>fout</title><h1>antwoord ${status[1]} van de server</h1>`);
        return;
      }
      const target = path === relay.htmlFor ? '/' : url;
      const headers = new Headers();
      for (const [name, value] of Object.entries(request.headers)) {
        if (typeof value === 'string' && name !== 'host' && name !== 'connection') {
          headers.set(name, value);
        }
      }
      const answer = await fetch(new URL(target, upstream), { headers, redirect: 'manual' });
      const out: Record<string, string> = { 'cache-control': 'no-store' };
      const type = answer.headers.get('content-type');
      if (type) out['content-type'] = type;
      response.writeHead(answer.status, out);
      response.end(Buffer.from(await answer.arrayBuffer()));
    })().catch(() => {
      response.destroy();
    });
  });
  await new Promise<void>((done) => server.listen(0, '127.0.0.1', done));
  relay.origin = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
  relay.close = () =>
    new Promise<void>((done) => {
      server.closeAllConnections();
      server.close(() => done());
    });
  return relay;
}

const isShellFile = (path: string) => SHELL_PATH.test(path);

test.describe('de worker betrapt, via een doorgeefluik dat meetelt', () => {
  let relay: Relay;

  test.beforeEach(async ({ baseURL }) => {
    relay = await startRelay(baseURL ?? '');
  });
  test.afterEach(async () => {
    await relay.close();
  });

  test('een tweede laadbeurt vraagt de server om geen enkel schilbestand', async ({ page }) => {
    await page.goto(`${relay.origin}/`);
    await workerReady(page);
    const installed = relay.seen.filter(isShellFile).length;
    expect(installed, 'de installatie haalde de schil niet op').toBeGreaterThan(50);

    relay.seen.length = 0;
    const responses: Response[] = [];
    page.on('response', (response) => responses.push(response));
    await page.reload();
    await page.waitForLoadState('networkidle');

    // De pagina laadde schilbestanden...
    const loaded = responses.filter((r) => isShellFile(pathOf(r)) && r.status() === 200);
    expect(loaded.length, 'de pagina laadde geen schilbestanden').toBeGreaterThan(3);
    expect(loaded.some((r) => pathOf(r).startsWith('/_app/immutable/'))).toBe(true);
    // ...en de server zag er niet een van. Alles is `no-store`, dus dat kan
    // alleen uit de Cache Storage komen.
    expect(relay.seen.filter(isShellFile)).toEqual([]);
    // De pagina zelf en de API kwamen wel bij de server aan.
    expect(relay.seen).toContain('/');
    expect(relay.seen.some((path) => path.startsWith('/pleya/v1/'))).toBe(true);
  });

  for (const status of [401, 500, 502]) {
    test(`een navigatie met status ${status} komt ongewijzigd door`, async ({ page }) => {
      await page.goto(`${relay.origin}/`);
      await workerReady(page);

      const response = await page.goto(`${relay.origin}/__status/${status}`);
      expect(response?.fromServiceWorker(), 'de navigatie liep niet via de worker').toBe(true);
      expect(response?.status()).toBe(status);
      await expect(page.getByRole('heading', { level: 1 })).toHaveText(
        `antwoord ${status} van de server`
      );
      await expect(page.getByText(label('en', 'offline.title'))).toHaveCount(0);
    });
  }

  test('een schilbestand dat als HTML terugkomt laat de installatie mislukken, zonder halve cache', async ({
    page
  }) => {
    // Een bestand dat de pagina zelf niet laadt; de server geeft er de app voor
    // terug met status 200, zoals voor elk pad dat geen bestand is.
    relay.htmlFor = '/brand/pleya-app-maskable-512.png';
    await page.goto(`${relay.origin}/`);
    await expect
      .poll(() => relay.seen.filter(isShellFile).length, { timeout: 20_000 })
      .toBeGreaterThan(50);
    await expect
      .poll(
        () =>
          page.evaluate(async () => {
            const registration = await navigator.serviceWorker.getRegistration();
            return registration?.installing || registration?.waiting ? 'bezig' : 'klaar';
          }),
        { timeout: 20_000 }
      )
      .toBe('klaar');
    const failed = await page.evaluate(async () => ({
      caches: await caches.keys(),
      active: (await navigator.serviceWorker.getRegistration())?.active?.state ?? 'geen',
      controlled: navigator.serviceWorker.controller !== null
    }));
    expect(failed).toEqual({ caches: [], active: 'geen', controlled: false });

    // De server is weer heel: de volgende laadbeurt installeert een volledige schil.
    relay.htmlFor = '';
    await page.reload();
    await workerReady(page);
    const entries = await readCacheStorage(page);
    expect(entries.length).toBeGreaterThan(50);
    expect(entries.map((entry) => entry.path)).toContain('/brand/pleya-app-maskable-512.png');
    expect(entries.filter((entry) => entry.type.includes('text/html'))).toEqual([]);
    expect(new Set(entries.map((entry) => entry.cache)).size).toBe(1);
  });
});
