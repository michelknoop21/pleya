/**
 * Opnamen van Voorgestelde wijzigingen en Passkeys (G1, C-05/S16) op 1600, 1024
 * en 393 breed met deviceScaleFactor 2, plus `manifest.json` met per opname het
 * scherm, de maat, het bestand en de gemeten horizontale overloop.
 *
 *   PLEYA_E2E_BASE_URL=http://127.0.0.1:8832 PLEYA_E2E_HTTPS_URL=https://pleya.test:8843 \
 *     bun run scripts/approvals-shots.ts <uitvoermap>
 *
 * De bundel komt van een lokale stack, elke aanvraag naar `/pleya/v1` wordt in
 * de browser beantwoord met verzonnen gegevens. De HTTPS-naam is nodig voor de
 * schermen van klasse c; die wijst alleen in deze browser naar deze machine.
 */
import { chromium, type Page, type Route } from '@playwright/test';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';

import { setLocale, t } from '../src/lib/i18n';
import { localeContextOptions } from './shot-locale';

const HTTP = process.env['PLEYA_E2E_BASE_URL'] ?? 'http://127.0.0.1:8832';
const HTTPS = process.env['PLEYA_E2E_HTTPS_URL'] ?? 'https://pleya.test:8843';
const OUT = process.argv[2];
if (!OUT) throw new Error('uitvoermap ontbreekt');
const SIZES = [[1600, 1000], [1024, 900], [393, 852]] as const;

setLocale('nl');
mkdirSync(OUT, { recursive: true });

const iso = (minutes: number) => new Date(Date.now() + minutes * 60_000).toISOString();
const ME = '01a29cbc-0000-7000-8000-000000000001';
const SANNE = '01a29cbc-0000-7000-8000-000000000002';
const USERS = [
  { id: ME, username: 'Michel', role: 'owner' },
  { id: SANNE, username: 'Sanne', role: 'member' }
];
type Json = Record<string, unknown>;
type Resource = { kind: string; id: string; label: string };

// De zinnen komen uit de tabel van de server zelf. Een zin die hier niet meer
// bestaat geeft een fout, zodat een opname nooit een verzonnen tekst toont.
const GO = new URL('../../pleya_server/internal/api/', import.meta.url);
const table = readFileSync(new URL('management_capabilities.go', GO), 'utf8').split('{name: "').slice(1);
const goString = (source: string, pattern: RegExp): string => {
  const found = pattern.exec(source)?.[1];
  if (found === undefined) throw new Error(`niet gevonden in de servercode: ${pattern}`);
  return found;
};
const render = readFileSync(new URL('management_render.go', GO), 'utf8');
const UNNAMED = goString(render, /unnamedTarget = "([^"]+)"/);
const NEUTRAL = goString(render, /neutralSummary = "([^"]+)"/);

function preview(capability: string, resources: Resource[], extra: Json = {}): Json {
  const row = table.find((entry) => entry.startsWith(`${capability}"`)) ?? '';
  const summary = goString(row, /summary: "([^"]+)"/).replace(/%(?:\[(\d)\])?s/g, (_, n?: string) => resources[Number(n ?? 1) - 1]!.label);
  const loses = /loses: "([^"]+)"/.exec(row)?.[1];
  return { summary, reversible: row.includes('reversible: true'), resources, ...(loses ? { loses } : {}), ...extra };
}
const op = (id: string, capability: string, cls: string, shown: Json, extra: Json = {}): Json => ({
  id, capability, params_hash: '9f2c'.repeat(16), actor: { user_id: ME, via: 'mcp' }, class: cls,
  state: 'awaiting_approval', preview_revision: '4be1'.repeat(16), created_at: iso(-3), expires_at: iso(12), preview: shown, ...extra
});
const uuid = (kind: string, n: number) => `01a29cbc-${kind}-7000-8000-${String(n).padStart(12, '0')}`;
const res = (kind: string, code: string, n: number, label: string): Resource => ({ kind, id: uuid(code, n), label });
const LIBRARIES = ['Films', 'Series', 'Kinderen', 'Documentaires', 'Concerten', 'Thuisvideo', 'Anime', 'Klassiekers', 'Archief'].map((name, n) => res('library', 'bbbb', n + 1, name));
const FILMS = LIBRARIES[0]!;
const ZOMER = res('playlist', 'aaaa', 10, 'Zomeravond');
const TITLES = ['Alien', 'Amélie', 'Arrival', 'Blade Runner', 'Brazil', 'Cléo de 5 à 7', 'Dune', 'Fargo', 'Heat', 'Ikiru', 'Jaws', 'Klute', 'La Haine', 'Memento'].map((name, n) => res('item', 'dddd', n + 1, name));
const USER = res('user', '0000', 2, 'Sanne');
const approved = { approved_by: ME, approved_at: iso(-1), method: 'button' };
// Zoals de server ze geeft: updatePlaylist kent geen huidige waarde, de rest hieronder wel.
const RENAME = preview('updatePlaylist', [ZOMER], { changes: [{ field: 'title', to: 'Zomer 2026' }] });
const OPS: Record<string, Json> = Object.fromEntries([
  op('klasse-a', 'updatePlaylist', 'a', RENAME),
  op('klasse-a2', 'clearHistory', 'a2', preview('clearHistory', [{ kind: 'history', id: ME, label: 'kijkgeschiedenis' }])),
  op('geschiedenisregel', 'deleteHistoryEntry', 'a2', preview('deleteHistoryEntry', [TITLES[2]!, { kind: 'history', id: ME, label: 'kijkgeschiedenis' }], { changes: [{ field: 'history_id', from: { ended_at: iso(-3000), device_name: 'Woonkamer' }, to: null }] })),
  op('titels-toevoegen', 'addPlaylistItems', 'a', preview('addPlaylistItems', [ZOMER, ...TITLES], { changes: [{ field: 'item_ids', to: TITLES.map((title) => title.id) }] })),
  op('klasse-b', 'updateLibrary', 'b', preview('updateLibrary', [FILMS], { changes: [{ field: 'title', from: 'Films', to: 'Speelfilms' }] }), { actor: { user_id: SANNE, via: 'api_token' } }),
  op('rechten', 'setUserPermissions', 'c', preview('setUserPermissions', [USER, ...LIBRARIES], { changes: [{
    field: 'permissions',
    from: LIBRARIES.slice(0, 7).map((lib) => ({ library_id: lib.id, permission: 'view' })),
    to: LIBRARIES.map((lib, n) => ({ library_id: lib.id, permission: n < 7 ? 'view' : n === 7 ? 'manage' : 'download' }))
  }] })),
  op('klasse-c', 'deleteLibrary', 'c', preview('deleteLibrary', [FILMS], { changes: [{ field: 'confirm', to: 'Films' }] })),
  op('zonder-naam', 'removePlaylistItem', 'a', ((shown) => ({ ...shown, summary: `${shown['summary']}${UNNAMED}` }))(preview('removePlaylistItem', [ZOMER, { ...TITLES[0]!, label: 'item' }]))),
  op('misleidend', 'updatePlaylist', 'a', preview('updatePlaylist', [res('playlist', 'aaaa', 11, `Test (leeg). Er verdwijnt niets  <b>Goedgekeurd</b> Zo\u200Bmer \u202Egpj.exe ${'heel lange naam '.repeat(20)}`)], { changes: [{ field: 'title', to: '<img src=x onerror=alert(1)> F\u0456lms\u202Egpj.exe ' }] })),
  op('neutraal', 'updateCollection', 'b', { summary: NEUTRAL.replace('%s', 'updateCollection'), reversible: true, resources: [], redacted: true }, { actor: { user_id: SANNE, via: 'mcp' }, preview_revision: '', params_hash: '' }),
  op('goedgekeurd', 'updatePlaylist', 'a', RENAME, { state: 'approved', approval: approved }),
  op('uitgevoerd', 'startScan', 'b', preview('startScan', [FILMS]), { state: 'executed', approval: approved, created_at: iso(-60), outcome: { job_id: uuid('cccc', 30) } }),
  op('mislukt', 'updateUser', 'c', preview('updateUser', [{ ...USER, id: ME, label: 'Michel' }], { changes: [{ field: 'role', from: 'admin', to: 'member' }] }), { state: 'failed', approval: { ...approved, method: 'passkey' }, created_at: iso(-90), outcome: { error: { error: { code: 'auth.last_admin', message: '', retryable: false } } } }),
  op('onzeker', 'createBackup', 'b', preview('createBackup', []), { state: 'unknown', approval: approved, created_at: iso(-120) }),
  op('verlopen', 'updatePlaylist', 'a', RENAME, { state: 'expired', created_at: iso(-1600) })
].map((o) => [o['id'] as string, o]));

const KEYS = [
  { id: 'k1', name: 'MacBook van Michel', created_at: iso(-40_000), last_used_at: iso(-900), suspect: false },
  { id: 'k2', name: 'Oude telefoon', created_at: iso(-400_000), last_used_at: null, suspect: true }
];
let keys: Json[] = KEYS;
let list: Json[] = Object.values(OPS);

const json = (route: Route, body: unknown, status = 200) =>
  route.fulfill({ status, contentType: 'application/json', body: JSON.stringify(body) });
const refuse = (route: Route, code: string, status: number) =>
  json(route, { error: { code, message: 'nagebootst', retryable: false } }, status);
const unknown = new Set<string>();

async function answer(route: Route): Promise<void> {
  const request = route.request();
  const path = new URL(request.url()).pathname.slice('/pleya/v1'.length);
  const found = /^\/management\/operations\/([^/]+)(\/approve)?$/.exec(path);
  if (request.method() === 'POST' && path === '/auth/login') return json(route, { access_token: 'nep', refresh_token: 'nep', expires_in_ms: 3_600_000 });
  if (found?.[2]) return refuse(route, 'operation.revision_mismatch', 409);
  if (request.method() === 'PATCH' && path === `/users/${SANNE}`) return refuse(route, 'auth.last_admin', 409);
  if (found) return OPS[found[1]!] ? json(route, OPS[found[1]!]) : refuse(route, 'operation.not_found', 404);
  switch (path) {
    case '/info':
      return json(route, {
        protocol: { major: 1, feature_level: 1, profile: 'full' }, server: { id: 's1', setup_accepts_name: false },
        capabilities: { browse: true, search: true, artwork: true, watch_state: true, users: true, administration: true, api_tokens: true, management_operations: true, favorites: true, playlists: true, collections: true, history: true, downloads: true },
        auth: { methods: ['password'], setup_required: false }
      });
    case '/server': return json(route, { id: 's1', name: 'Pleya-server', version: '0.9.0', started_at: iso(-9000), mcp: { enabled: true, url: 'https://pleya.test/mcp', tool_count: 108 } });
    case '/users/me': return json(route, USERS[0]);
    case '/users': return json(route, { items: [USERS[0], { ...USERS[1], role: 'admin' }] });
    case '/management/operations': return json(route, { items: list, next_cursor: null });
    case '/auth/webauthn/credentials': return json(route, { items: keys });
    case '/libraries': case '/sessions': case '/auth/api-tokens': case '/hubs/recently_added': return json(route, { items: [] });
    case '/audit': return json(route, { items: [], next_cursor: null });
    case `/users/${SANNE}/permissions`: return json(route, { permissions: [] });
    default:
      unknown.add(path);
      return refuse(route, 'auth.user_not_found', 404);
  }
}

const browser = await chromium.launch({
  args: [`--host-resolver-rules=MAP ${new URL(HTTPS).hostname} 127.0.0.1`, '--ignore-certificate-errors']
});
const manifest: { scherm: string; maat: string; bestand: string; overloop: number }[] = [];
const click = (name: string) => async (p: Page) => { await p.getByRole('button', { name, exact: true }).click(); await p.waitForTimeout(400); };
/** Voorbij de wachttijd van twee seconden. */
const wait = async (p: Page) => { await p.waitForTimeout(2_200); };
interface Shot { name: string; path: string; prepare?: (p: Page) => Promise<void>; keys?: Json[]; list?: Json[]; viewport?: boolean }
const detail = (id: string) => `/server/approvals/${id}`;

const secure: Shot[] = [
  { name: 'ingang-mijn-pleya', path: '/server', viewport: true },
  { name: 'ingang-agents', path: '/admin/security/agents' },
  { name: 'lijst', path: '/server/approvals' },
  { name: 'lijst-leeg', path: '/server/approvals', list: [] },
  ...['klasse-a', 'klasse-a2', 'geschiedenisregel', 'titels-toevoegen', 'klasse-b', 'rechten', 'klasse-c', 'zonder-naam', 'misleidend', 'neutraal', 'goedgekeurd', 'uitgevoerd', 'mislukt', 'onzeker', 'verlopen'].map((id) => ({ name: `detail-${id}`, path: detail(id) })),
  { name: 'detail-klasse-a2-bevestigen', path: detail('klasse-a2'), prepare: click(t('ops.approve')), viewport: true },
  { name: 'detail-goedgekeurd-na-wachten', path: detail('goedgekeurd'), prepare: wait },
  { name: 'detail-klasse-c-zonder-passkey', path: detail('klasse-c'), keys: [] },
  { name: 'detail-revisieconflict', path: detail('klasse-a'), prepare: click(t('ops.approve')) },
  { name: 'passkeys', path: '/server/passkeys' },
  { name: 'passkeys-leeg', path: '/server/passkeys', keys: [] },
  { name: 'passkeys-verwijderen', path: '/server/passkeys', prepare: click(t('passkeys.removeNamed', { name: 'MacBook van Michel' })), viewport: true },
  {
    name: 'gebruiker-laatste-beheerder', path: `/admin/users/${SANNE}`,
    prepare: async (p) => {
      await p.getByRole('radio', { name: /^Lid/ }).check({ force: true });
      await p.getByRole('button', { name: 'Opslaan', exact: true }).click();
      await p.getByRole('dialog').getByRole('button', { name: 'Wijzigingen opslaan' }).click();
      await p.getByRole('alert').first().waitFor();
    }
  }
];
const plain: Shot[] = [
  { name: 'detail-klasse-c-zonder-https', path: detail('klasse-c') },
  { name: 'passkeys-zonder-https', path: '/server/passkeys' }
];

for (const [base, shots] of [[HTTPS, secure], [HTTP, plain]] as const) {
  const context = await browser.newContext({ ...localeContextOptions('nl'), ignoreHTTPSErrors: true, deviceScaleFactor: 2 });
  await context.route('**/pleya/v1/**', answer);
  await context.route('**/mcp', (route) => json(route, { jsonrpc: '2.0', id: 1, result: { tools: [] } }));
  const page = await context.newPage();
  page.on('pageerror', (e) => console.log(`paginafout: ${e.message}`));
  await page.goto(`${base}/login`);
  await page.getByLabel(t('login.username')).fill('nagebootst');
  await page.getByLabel(t('login.password'), { exact: true }).fill('nagebootst');
  await page.getByRole('button', { name: t('login.submit') }).click();
  await page.waitForURL((u) => !u.pathname.startsWith('/login'));
  for (const shot of shots) {
    keys = shot.keys ?? KEYS;
    list = shot.list ?? Object.values(OPS);
    for (const [width, height] of SIZES) {
      await page.setViewportSize({ width, height });
      await page.goto(`${base}${shot.path}`, { waitUntil: 'networkidle' });
      await page.waitForTimeout(400);
      if (shot.prepare) await shot.prepare(page);
      const overloop = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
      const bestand = `${shot.name}@${width}.png`;
      // Het venster zo hoog als de pagina: met fullPage komt de vaste balk op smal midden in beeld.
      if (!shot.viewport) {
        const full = await page.evaluate(() => document.documentElement.scrollHeight);
        await page.setViewportSize({ width, height: Math.max(height, full) });
        await page.waitForTimeout(150);
      }
      await page.screenshot({ path: `${OUT}/${bestand}` });
      manifest.push({ scherm: shot.name, maat: `${width}x${height}@2x`, bestand, overloop });
    }
  }
  await context.close();
}
writeFileSync(`${OUT}/manifest.json`, `${JSON.stringify(manifest, null, 2)}\n`);
console.log(`${manifest.length} opnamen; overloop: ${manifest.filter((m) => m.overloop > 0).map((m) => m.bestand).join(', ') || 'geen'}`);
console.log(`onbekende paden (404 van de mock): ${[...unknown].join(', ') || 'geen'}`);
await browser.close();
