import { expect, test } from '@playwright/test';
import { expectNoAxeViolations, expectNoHorizontalOverflow, signIn } from './helpers';

test('Films navigation opens its landing and rows lead to the catalog', async ({ page }) => {
  await signIn(page);
  const films = page.getByRole('navigation', { name: 'Primary' }).getByRole('link', { name: 'Films', exact: true });
  test.skip(!await films.count(), 'requires a movie library');
  await films.click();
  await expect(page).toHaveURL(/\/films$/);
  await expect(page.getByRole('heading', { name: 'Films', level: 1 })).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Continue watching', exact: true })).toHaveCount(0);
  const recent = page.locator('section.rail').filter({ has: page.getByRole('heading', { name: /^Recently added/ }) }).first();
  await expect(recent).toBeVisible();
  await expect(films).toHaveAttribute('aria-current', 'page');
  await expectNoAxeViolations(page, 'Films landing');
  await expectNoHorizontalOverflow(page);
  await recent.getByRole('link', { name: 'View all', exact: true }).click();
  await expect(page).toHaveURL(/\/libraries\/[^?]+\?sort=-added_at$/);
  await expect(page.getByRole('combobox', { name: 'Sort' })).toHaveValue('-added_at');
});

test('an old server receives only supported landing requests', async ({ page }) => {
  await page.route('**/pleya/v1/info', async route => {
    const response = await route.fetch();
    const body = await response.json();
    await route.fulfill({ response, json: { ...body, capabilities: { ...body.capabilities, filters: false, watch_state: false } } });
  });
  const unsupported: string[] = [];
  page.on('request', request => {
    const url = new URL(request.url());
    if (url.pathname.endsWith('/facets') || url.searchParams.has('watch') || url.searchParams.has('genre')) unsupported.push(url.pathname + url.search);
  });
  await signIn(page);
  await page.goto('/films');
  await expect(page.getByRole('heading', { name: /^Recently added/ }).first()).toBeVisible();
  await expect(page.getByRole('heading', { name: /^Not watched/ })).toHaveCount(0);
  expect(unsupported).toEqual([]);
});

test('a filled Series landing leads with episode rows and shows each series once among new episodes', async ({ page }) => {
  await signIn(page);
  const series = page.getByRole('navigation', { name: 'Primary' }).getByRole('link', { name: 'Series', exact: true });
  test.skip(!await series.count(), 'requires a series library');
  await series.click();
  await expect(page).toHaveURL(/\/series$/);
  await expect(page.getByRole('heading', { name: 'Series', level: 1 })).toBeVisible();
  const fresh = page.locator('section.rail').filter({ has: page.getByRole('heading', { name: /^New episodes/ }) }).first();
  await expect(fresh).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Continue watching', exact: true })).toHaveCount(0);
  // Episode rows come before the series rows (northstar 03); Next episodes only exists with watch state.
  const headings = await page.locator('section.rail h2').allTextContents();
  const firstSeriesRow = headings.findIndex(text => /^Recently added/.test(text));
  expect(headings.findIndex(text => /^New episodes/.test(text))).toBeLessThan(firstSeriesRow);
  // A card of an episode carries the series name once its parents are read: wait for that, then no name repeats.
  const titles = fresh.locator('.card__title');
  await expect(titles.first()).toBeVisible();
  await page.waitForLoadState('networkidle');
  const names = await titles.allTextContents();
  expect(names.length).toBeGreaterThan(0);
  expect(new Set(names).size, `new episodes repeats a series: ${names.join(', ')}`).toBe(names.length);
  await expect(series).toHaveAttribute('aria-current', 'page');
  await expectNoAxeViolations(page, 'Series landing');
  await expectNoHorizontalOverflow(page);
});
