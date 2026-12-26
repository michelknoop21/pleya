// @vitest-environment node
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';

import { shared, sharedNl } from '../i18n/shared';
import { webOffline } from '../i18n/webOffline';
import { webOfflineNl } from '../i18n/webOffline.nl';
import {
  OFFLINE_CSP,
  cacheName,
  decide,
  isServerPath,
  offlineHtml,
  offlineLocale,
  shellAssets,
  staleCaches,
  type ShellRequest
} from './shellPolicy';

const ORIGIN = 'https://pleya.test';
const ASSETS = new Set(
  shellAssets([
    '/_app/immutable/entry/app.abc123.js',
    '/_app/immutable/assets/0.def456.css',
    '/fonts/Inter-Regular.woff2',
    '/fonts/OFL.txt',
    '/brand/pleya-mark-64.png',
    '/offline.css',
    '/manifest.webmanifest'
  ])
);

function request(path: string, over: Partial<ShellRequest> = {}): ShellRequest {
  return {
    method: 'GET',
    url: path.startsWith('http') ? path : `${ORIGIN}${path}`,
    mode: 'cors',
    hasAuthorization: false,
    hasRange: false,
    ...over
  };
}

describe('de schil', () => {
  it('bevat de bestanden van de build en de letters en merkbeelden', () => {
    expect(ASSETS.has('/_app/immutable/entry/app.abc123.js')).toBe(true);
    expect(ASSETS.has('/fonts/Inter-Regular.woff2')).toBe(true);
    expect(ASSETS.has('/brand/pleya-mark-64.png')).toBe(true);
    expect(ASSETS.has('/offline.css')).toBe(true);
  });

  it('bevat het manifest, de licentietekst en HTML niet', () => {
    expect(ASSETS.has('/manifest.webmanifest')).toBe(false);
    expect(ASSETS.has('/fonts/OFL.txt')).toBe(false);
    expect(shellAssets(['/index.html', '/a/b.html'])).toEqual([]);
  });

  it('neemt nooit een pad van de server op, ook niet als de build het zou opsommen', () => {
    expect(shellAssets(['/pleya/v1/info', '/mcp', '/healthz', '/readyz'])).toEqual([]);
  });
});

describe('wat de worker met een verzoek doet', () => {
  it('geeft een bestand uit de schil uit de cache', () => {
    expect(decide(request('/_app/immutable/entry/app.abc123.js'), ORIGIN, ASSETS)).toBe('asset');
    expect(decide(request('/fonts/Inter-Regular.woff2'), ORIGIN, ASSETS)).toBe('asset');
  });

  it('raakt de API niet aan, met of zonder Authorization, ook niet als navigatie', () => {
    for (const path of [
      '/pleya/v1/info',
      '/pleya/v1/libraries',
      '/pleya/v1/artwork/0198f2a1',
      '/pleya/v1/stream/0198f2a1',
      '/pleya/v1/subtitles/0198f2a1.vtt',
      '/pleya',
      '/mcp',
      '/healthz',
      '/readyz'
    ]) {
      expect(decide(request(path), ORIGIN, ASSETS), path).toBe('ignore');
      expect(decide(request(path, { hasAuthorization: true }), ORIGIN, ASSETS), path).toBe('ignore');
      expect(decide(request(path, { mode: 'navigate' }), ORIGIN, ASSETS), path).toBe('ignore');
    }
  });

  it('raakt geen enkel verzoek met een Authorization-header aan, ook niet naar de schil', () => {
    const withAuth = { hasAuthorization: true };
    expect(decide(request('/fonts/Inter-Regular.woff2', withAuth), ORIGIN, ASSETS)).toBe('ignore');
    expect(decide(request('/', { ...withAuth, mode: 'navigate' }), ORIGIN, ASSETS)).toBe('ignore');
  });

  it('slaat alles over wat geen GET is', () => {
    for (const method of ['POST', 'PUT', 'PATCH', 'DELETE', 'HEAD', 'OPTIONS']) {
      expect(decide(request('/fonts/Inter-Regular.woff2', { method }), ORIGIN, ASSETS)).toBe(
        'ignore'
      );
      expect(decide(request('/', { method, mode: 'navigate' }), ORIGIN, ASSETS)).toBe('ignore');
    }
  });

  it('slaat een andere origin over, ook met hetzelfde pad', () => {
    const other = 'https://elders.test/_app/immutable/entry/app.abc123.js';
    expect(decide(request(other), ORIGIN, ASSETS)).toBe('ignore');
    expect(decide(request('https://elders.test/', { mode: 'navigate' }), ORIGIN, ASSETS)).toBe(
      'ignore'
    );
  });

  it('slaat een Range-verzoek over: dat is media', () => {
    expect(decide(request('/fonts/Inter-Regular.woff2', { hasRange: true }), ORIGIN, ASSETS)).toBe(
      'ignore'
    );
  });

  it('slaat een pad over dat niet in de build staat, of er met een zoekdeel van afwijkt', () => {
    expect(decide(request('/_app/immutable/entry/oud.000000.js'), ORIGIN, ASSETS)).toBe('ignore');
    expect(decide(request('/_app/version.json'), ORIGIN, ASSETS)).toBe('ignore');
    expect(decide(request('/fonts/Inter-Regular.woff2?v=2'), ORIGIN, ASSETS)).toBe('ignore');
    expect(decide(request('/manifest.webmanifest'), ORIGIN, ASSETS)).toBe('ignore');
    expect(decide(request('geen url'), ORIGIN, ASSETS)).toBe('ignore');
  });

  it('stuurt een paginanavigatie naar het netwerk met de offlinepagina als terugval', () => {
    for (const path of ['/', '/libraries', '/items/0198f2a1', '/search?q=grease']) {
      expect(decide(request(path, { mode: 'navigate' }), ORIGIN, ASSETS), path).toBe('navigate');
    }
  });

  it('kent het pad /pleya-achtig niet als serverpad (negatieve controle op de prefix)', () => {
    expect(isServerPath('/pleyabook')).toBe(false);
    expect(isServerPath('/mcpx')).toBe(false);
    expect(isServerPath('/pleya/v1/info')).toBe(true);
  });
});

describe('caches per build', () => {
  it('geeft elke build een eigen naam', () => {
    expect(cacheName('1')).not.toBe(cacheName('2'));
  });

  it('gooit elke schil van een andere build weg en houdt de eigen', () => {
    const keys = [cacheName('oud'), cacheName('ouder'), cacheName('nu')];
    expect(staleCaches(keys, 'nu')).toEqual([cacheName('oud'), cacheName('ouder')]);
  });

  it('blijft van een cache af die niet van de schil is', () => {
    expect(staleCaches(['iets-anders', cacheName('nu')], 'nu')).toEqual([]);
  });
});

describe('de offlinepagina', () => {
  it('kiest Nederlands of Engels uit de browsertalen, anders Engels', () => {
    expect(offlineLocale(['nl-NL', 'en'])).toBe('nl');
    expect(offlineLocale(['en-GB'])).toBe('en');
    expect(offlineLocale(['de-DE', 'nl'])).toBe('nl');
    expect(offlineLocale(['de-DE'])).toBe('en');
    expect(offlineLocale([])).toBe('en');
  });

  it('zegt in beide talen dat er geen verbinding met de server is', () => {
    expect(webOfflineNl['offline.title']).toBe('Geen verbinding met de server');
    expect(webOffline['offline.title']).toBe('No connection to the server');
    const nl = offlineHtml('nl', {
      title: webOfflineNl['offline.title'],
      body: webOfflineNl['offline.body'],
      retry: sharedNl['common.retry']
    });
    expect(nl).toContain('<html lang="nl">');
    expect(nl).toContain('<h1>Geen verbinding met de server</h1>');
    expect(nl).toContain(`>${sharedNl['common.retry']}</a>`);
    const en = offlineHtml('en', {
      title: webOffline['offline.title'],
      body: webOffline['offline.body'],
      retry: shared['common.retry']
    });
    expect(en).toContain('<html lang="en">');
    expect(en).toContain('<h1>No connection to the server</h1>');
  });

  it('draagt geen script en geen inline stijl, en ontsnapt tekst', () => {
    const html = offlineHtml('en', { title: '<script>x</script>', body: 'a & "b"', retry: 'r' });
    expect(html).not.toContain('<script');
    expect(html).not.toMatch(/\sstyle=/);
    expect(html).not.toContain('<style');
    expect(html).toContain('&lt;script&gt;x&lt;/script&gt;');
    expect(html).toContain('a &amp; &quot;b&quot;');
  });

  it('heeft een dichte CSP zonder unsafe-inline', () => {
    expect(OFFLINE_CSP).toContain("default-src 'none'");
    expect(OFFLINE_CSP).not.toContain('unsafe');
    expect(OFFLINE_CSP).not.toMatch(/script-src/);
  });

  it('verwijst alleen naar bestanden die in de schil zitten', () => {
    const html = offlineHtml('en', { title: 't', body: 'b', retry: 'r' });
    const refs = [...html.matchAll(/(?:href|src)="(\/[^"]+)"/g)].map((m) => m[1]);
    expect(refs).toEqual(['/offline.css', '/brand/pleya-mark-256.png']);
    const css = readFileSync(join(import.meta.dirname, '../../../static/offline.css'), 'utf8');
    const urls = [...css.matchAll(/url\('([^']+)'\)/g)].map((m) => m[1] ?? '');
    const real = new Set(shellAssets([...refs, ...urls].filter((r): r is string => !!r)));
    for (const ref of [...refs, ...urls]) expect(real.has(ref ?? ''), ref).toBe(true);
    for (const ref of [...refs, ...urls]) {
      expect(() => readFileSync(join(import.meta.dirname, '../../../static', ref ?? ''))).not.toThrow();
    }
  });
});

// Het manifest hoort bij wat de server serveert: de web-app staat in de wortel.
describe('het manifest', () => {
  const manifest = JSON.parse(
    readFileSync(join(import.meta.dirname, '../../../static/manifest.webmanifest'), 'utf8')
  ) as {
    name: string;
    display: string;
    start_url: string;
    scope: string;
    theme_color: string;
    background_color: string;
    icons: { src: string; sizes: string; type: string; purpose: string }[];
  };

  it('heet Pleya, opent standalone en start in de wortel', () => {
    expect(manifest.name).toBe('Pleya');
    expect(manifest.display).toBe('standalone');
    expect(manifest.start_url).toBe('/');
    expect(manifest.scope).toBe('/');
  });

  it('neemt de kleur van het donkere thema en van app.html', () => {
    const tokens = readFileSync(join(import.meta.dirname, '../../styles/tokens.css'), 'utf8');
    expect(tokens).toContain('--bg: #141414;');
    const html = readFileSync(join(import.meta.dirname, '../../app.html'), 'utf8');
    expect(html).toContain('<meta name="theme-color" content="#141414" />');
    expect(manifest.theme_color).toBe('#141414');
    expect(manifest.background_color).toBe('#141414');
  });

  it('heeft 192, 512 en een maskable icoon, en elk bestand bestaat op de juiste maat', () => {
    const wanted = manifest.icons.map((icon) => `${icon.sizes} ${icon.purpose}`);
    expect(wanted).toEqual(['192x192 any', '512x512 any', '512x512 maskable']);
    for (const icon of manifest.icons) {
      const bytes = readFileSync(join(import.meta.dirname, '../../../static', icon.src));
      // PNG: breedte en hoogte staan als 32-bits getallen op byte 16 en 20.
      expect(`${bytes.readUInt32BE(16)}x${bytes.readUInt32BE(20)}`, icon.src).toBe(icon.sizes);
      expect(icon.type).toBe('image/png');
    }
  });

  it('staat met use-credentials in app.html, naast de tags voor het beginscherm van iOS', () => {
    const html = readFileSync(join(import.meta.dirname, '../../app.html'), 'utf8');
    expect(html).toMatch(
      /<link\s+rel="manifest"\s+href="%sveltekit\.assets%\/manifest\.webmanifest"\s+crossorigin="use-credentials"\s*\/>/
    );
    expect(html).toContain('<meta name="apple-mobile-web-app-capable" content="yes" />');
    expect(html).toContain('<meta name="apple-mobile-web-app-status-bar-style" content="black" />');
    expect(html).toContain('<meta name="apple-mobile-web-app-title" content="Pleya" />');
    expect(html).toContain('viewport-fit=cover');
    expect(html).toMatch(/rel="apple-touch-icon" href="%sveltekit\.assets%\/brand\/pleya-apple-touch-180\.png"/);
  });
});
