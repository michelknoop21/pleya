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
import { mkdirSync, writeFileSync } from 'node:fs';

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
const op = (id: string, extra: Json): Json => ({
  id, capability: 'updatePlaylist', params_hash: '9f2c'.repeat(16), actor: { user_id: ME, via: 'mcp' },
  class: 'a', state: 'awaiting_approval', preview_revision: '4be1'.repeat(16), created_at: iso(-3), expires_at: iso(12),
  preview: {
    summary: 'Pas de naam of omschrijving van de afspeellijst Zomeravond aan.', reversible: true,
    resources: [{ kind: 'playlist', id: '01a29cbc-aaaa-7000-8000-000000000010', label: 'Zomeravond' }],
    changes: [{ field: 'title', from: 'Zomeravond', to: 'Zomer 2026' }, { field: 'description', from: null, to: 'Films voor buiten, tot een uur of elf.' }]
  },
  ...extra
});
const LIBRARY = [{ kind: 'library', id: '01a29cbc-bbbb-7000-8000-000000000020', label: 'Films' }];
const HEAVY = { summary: 'Verwijder bibliotheek Films.', reversible: false, resources: LIBRARY, loses: 'De bibliotheek met alle titels, kijkstanden en eigen metadata verdwijnt uit Pleya. De bestanden blijven staan.' };
const approved = { approved_by: ME, approved_at: iso(-1), method: 'button' };
const OPS: Record<string, Json> = Object.fromEntries([
  op('klasse-a', {}),
  op('klasse-a2', { class: 'a2', capability: 'clearHistory', preview: { summary: 'Wis de hele kijkgeschiedenis van Michel.', reversible: false, resources: [{ kind: 'history', id: ME, label: 'Michel' }], loses: 'Alle regels van de kijkgeschiedenis verdwijnen. De kijkstanden blijven.' } }),
  op('klasse-b', { class: 'b', capability: 'updateLibrary', actor: { user_id: SANNE, via: 'api_token' }, preview: { summary: 'Pas de instellingen van bibliotheek Films aan.', reversible: true, resources: LIBRARY, changes: [{ field: 'scan_on_start', from: true, to: false }, { field: 'metadata_languages', from: ['nl-NL'], to: ['nl-NL', 'en-US'] }] } }),
  op('klasse-c', { class: 'c', capability: 'deleteLibrary', preview: HEAVY }),
  op('misleidend', { preview: { summary: 'Pas de afspeellijst <b>Goedgekeurd</b> gpj.\u202Eexe aan.', reversible: true, resources: [{ kind: 'playlist', id: 'pl-1', label: `Zomer\u200B\u200B\u200B\u200Bavond ${'heel lange naam '.repeat(30)}` }], changes: [{ field: 'title', from: 'Zomeravond', to: '<img src=x onerror=alert(1)>\u202Egpj.exe' }, { field: 'description', to: 'Lorem ipsum dolor sit amet. '.repeat(40) }] } }),
  op('neutraal', { class: 'b', actor: { user_id: SANNE, via: 'mcp' }, preview_revision: '', params_hash: '', preview: { summary: 'Voorbereide operation updateCollection. De inhoud ziet alleen wie de resource zelf mag lezen.', reversible: true, resources: [], redacted: true } }),
  op('goedgekeurd', { state: 'approved', approval: approved }),
  op('uitgevoerd', { state: 'executed', class: 'b', capability: 'startScan', approval: approved, created_at: iso(-60), outcome: { job_id: '01a29cbc-cccc-7000-8000-000000000030' }, preview: { summary: 'Start een scan van bibliotheek Films.', reversible: true, resources: LIBRARY } }),
  op('mislukt', { state: 'failed', class: 'c', capability: 'updateUser', approval: { ...approved, method: 'passkey' }, created_at: iso(-90), outcome: { error: { error: { code: 'auth.last_admin', message: '', retryable: false } } }, preview: { summary: 'Pas gebruiker Michel aan.', reversible: true, resources: [{ kind: 'user', id: ME, label: 'Michel' }], changes: [{ field: 'role', from: 'admin', to: 'member' }] } }),
  op('onzeker', { state: 'unknown', class: 'b', capability: 'createBackup', approval: approved, created_at: iso(-120), preview: { summary: 'Maak een back-up.', reversible: true, resources: [] } }),
  op('verlopen', { state: 'expired', created_at: iso(-1600) })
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
interface Shot { name: string; path: string; prepare?: (p: Page) => Promise<void>; keys?: Json[]; list?: Json[]; viewport?: boolean }
const detail = (id: string) => `/server/approvals/${id}`;

const secure: Shot[] = [
  { name: 'ingang-mijn-pleya', path: '/server', viewport: true },
  { name: 'ingang-agents', path: '/admin/security/agents' },
  { name: 'lijst', path: '/server/approvals' },
  { name: 'lijst-leeg', path: '/server/approvals', list: [] },
  ...['klasse-a', 'klasse-a2', 'klasse-b', 'klasse-c', 'misleidend', 'neutraal', 'goedgekeurd', 'uitgevoerd', 'mislukt', 'onzeker', 'verlopen'].map((id) => ({ name: `detail-${id}`, path: detail(id) })),
  { name: 'detail-klasse-a2-bevestigen', path: detail('klasse-a2'), prepare: click(t('ops.approve')), viewport: true },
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
