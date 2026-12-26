/**
 * De service worker van de installeerbare web-app (DEC-XXX).
 *
 * Hij bewaart alleen de statische schil van deze build: `_app/immutable`, de
 * letters en de merkbeelden. Geen HTML, geen API, geen artwork, geen stream,
 * geen ondertitel: wat van een gebruiker is komt hier niet langs. Afmelden en
 * van profiel wisselen hoeven daarom niets te wissen. De regel zelf staat in
 * `#lib/pwa/shellPolicy` en is daar getest.
 *
 * Een navigatie gaat altijd eerst naar het netwerk. index.html staat dus nooit
 * in de cache, en een bijgewerkte server levert meteen de nieuwe app; dat is
 * dezelfde reden als `no-cache` op index.html in de Go-laag. Alleen zonder
 * netwerk komt er een korte pagina "geen verbinding".
 *
 * Elke build heeft een eigen cache. Een nieuwe worker wacht niet op het sluiten
 * van oude tabbladen, neemt ze over en gooit de schil van de vorige build weg.
 */
import { version } from '$app/env';
import { assets, immutable } from '$app/manifest';
import { self } from '$app/service-worker';

import { shared, sharedNl } from '#lib/i18n/shared.js';
import { webOffline } from '#lib/i18n/webOffline.js';
import { webOfflineNl } from '#lib/i18n/webOffline.nl.js';
import {
  OFFLINE_CSP,
  decide,
  offlineHtml,
  offlineLocale,
  shellAssets
} from '#lib/pwa/shellPolicy.js';
import {
  handleActivate,
  handleInstall,
  serveAsset,
  serveNavigation
} from '#lib/pwa/shellWorker.js';

// De build somt zijn bestanden op ten opzichte van het basispad, en de worker
// staat in de wortel daarvan; zijn eigen map is dus dat basispad.
const BASE = new URL('.', self.location.href).pathname;

const SHELL = shellAssets([...immutable, ...assets].map((asset) => `${BASE}${asset.path}`));
const SHELL_SET: ReadonlySet<string> = new Set(SHELL);

// Alles of niets: mislukt er een bestand, dan mislukt de installatie en blijft
// de vorige worker aan het werk (zie `installShell`).
self.addEventListener('install', (event) => {
  event.waitUntil(
    handleInstall(version, SHELL, caches, (request) => fetch(request), () => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(handleActivate(version, caches, () => self.clients.claim()));
});

function offlineResponse(): Response {
  const locale = offlineLocale(self.navigator.languages ?? []);
  const text =
    locale === 'nl'
      ? {
          title: webOfflineNl['offline.title'],
          body: webOfflineNl['offline.body'],
          retry: sharedNl['common.retry']
        }
      : {
          title: webOffline['offline.title'],
          body: webOffline['offline.body'],
          retry: shared['common.retry']
        };
  return new Response(offlineHtml(locale, text), {
    status: 503,
    headers: {
      'Content-Type': 'text/html; charset=utf-8',
      'Cache-Control': 'no-store',
      'Content-Security-Policy': OFFLINE_CSP,
      'X-Content-Type-Options': 'nosniff',
      'Referrer-Policy': 'no-referrer'
    }
  });
}

self.addEventListener('fetch', (event) => {
  const request = event.request;
  const decision = decide(
    {
      method: request.method,
      url: request.url,
      mode: request.mode,
      hasAuthorization: request.headers.has('authorization'),
      hasRange: request.headers.has('range')
    },
    self.location.origin,
    SHELL_SET
  );

  if (decision === 'ignore') return;

  if (decision === 'navigate') {
    event.respondWith(serveNavigation(request, (r) => fetch(r), offlineResponse));
    return;
  }

  event.respondWith(serveAsset(version, request, caches, (r) => fetch(r)));
});
