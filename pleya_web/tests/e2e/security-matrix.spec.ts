import { expect, test } from '@playwright/test';
import { PASSWORD, USERNAME, signIn } from './helpers';
import { createTemporaryAccount, deleteTemporaryAccount, signInAs, type TemporaryAccount } from './personal-fixture';
import { ADMIN_PATHS } from '../../src/lib/api/admin';

// Rijen 18 en 19 van K.2 (docs/qa/2026-12-22-server-k2-matrix.md). Beide schrijven, dus alleen
// tegen de wegwerpstack; createTemporaryAccount controleert het server-id nog eens zelf.
const api = (baseURL: string) => new URL('/pleya/v1/', baseURL).toString();
test.beforeEach(() => {
  test.skip(!process.env['PLEYA_E2E_SERVER_ID'], 'writes: only against the disposable stack');
});

test('hostile metadata is shown as text and never runs', async ({ page, request, baseURL }) => {
  // Een src die zonder netwerk faalt: anders zou alleen de CSP de poging tegenhouden.
  const title = `<img src=x onerror="window.__k2='title'">Titel`;
  const summary = `<script>window.__k2='script'</script><img src=x onerror="window.__k2='summary'">Samenvatting`;
  const login = await request.post(`${api(baseURL!)}auth/login`, { data: { username: USERNAME, password: PASSWORD } });
  const headers = { Authorization: `Bearer ${(await login.json()).access_token}` };
  const info = await (await request.get(`${api(baseURL!)}info`)).json();
  expect(info.server.id, 'PLEYA_E2E_SERVER_ID must name this disposable stack').toBe(process.env['PLEYA_E2E_SERVER_ID']);

  const libraries = (await (await request.get(`${api(baseURL!)}libraries`, { headers })).json()).items as { id: string; kind: string }[];
  const movies = libraries.find((library) => library.kind === 'movies')!;
  const items = await (await request.get(`${api(baseURL!)}libraries/${movies.id}/items`, { headers })).json();
  const item = `${api(baseURL!)}items/${items.items[0].id}`;
  const saved = await request.put(`${item}/overrides`, { headers, data: { title, summary } });
  expect(saved.ok(), 'store the hostile metadata').toBe(true);

  try {
    await signIn(page);
    // Detail (titel en samenvatting) en het raster van de bibliotheek (titel).
    await page.goto(`/items/${items.items[0].id}`);
    const main = page.getByRole('main');
    await expect(main.getByText(title, { exact: false }).first()).toBeVisible();
    await expect(main.getByText(summary, { exact: false }).first()).toBeVisible();
    await expect(page.locator('img[src="x"], [onerror]')).toHaveCount(0);
    expect(await page.evaluate(() => (window as { __k2?: string }).__k2)).toBeUndefined();

    await page.goto(`/libraries/${movies.id}`);
    await expect(page.getByRole('main').getByText(title, { exact: false }).first()).toBeVisible();
    await expect(page.locator('img[src="x"], [onerror]')).toHaveCount(0);
    expect(await page.evaluate(() => (window as { __k2?: string }).__k2)).toBeUndefined();
  } finally {
    for (const field of ['title', 'summary']) await request.delete(`${item}/overrides/${field}`, { headers });
  }
});

test.describe('a member on /admin', () => {
  let account: TemporaryAccount | undefined;
  test.beforeEach(async ({ request, baseURL }) => {
    account = await createTemporaryAccount(request, baseURL!);
  });
  test.afterEach(async ({ request, baseURL }) => {
    if (account) await deleteTemporaryAccount(request, baseURL!, account);
  });

  test('gets the router 404 and sends no admin request', async ({ page }) => {
    await signInAs(page, account!);
    const seen: string[] = [];
    page.on('request', (request) => {
      const { pathname } = new URL(request.url());
      if (pathname.startsWith('/pleya/v1/')) seen.push(pathname.slice('/pleya/v1'.length));
    });

    for (const path of ['/admin', '/admin/users', '/admin/settings']) {
      seen.length = 0;
      await page.goto(path);
      await expect(page.getByText('404', { exact: false }).first(), path).toBeVisible();
      await page.waitForLoadState('networkidle');
      // Er is wel verkeer (de sessie zelf); anders meet de volgende regel niets.
      expect(seen.length, `${path}: no request seen at all`).toBeGreaterThan(0);
      expect(seen.filter((p) => (ADMIN_PATHS as readonly string[]).includes(p)), path).toEqual([]);
    }
  });
});
