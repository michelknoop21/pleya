import { expect, test } from '@playwright/test';
import { heightFor, signIn } from './helpers';
import { createTemporaryAccount, deleteTemporaryAccount, signInAs, type TemporaryAccount } from './personal-fixture';

// The Admin entry (northstar: the amber pill) exists only for an owner or admin. 1440 is the wide
// shell, 390 the mobile header; both must agree with the role, not with the width.
const WIDE = 1440;
const NARROW = 390;

test('an owner reaches administration from the shell at both widths', async ({ page }) => {
  for (const width of [WIDE, NARROW]) {
    await page.setViewportSize({ width, height: heightFor(width) });
    await signIn(page);
    const entry = page.locator('a[href="/admin"]').filter({ hasText: 'Admin' }).or(page.getByRole('link', { name: 'Admin', exact: true })).first();
    await expect(entry, `Admin entry at ${width}`).toBeVisible();
    await entry.click();
    await expect(page).toHaveURL(/\/admin$/);
    if (width === WIDE) {
      // Inside administration the top bar carries the pill as the current section.
      await expect(page.getByRole('navigation', { name: 'Primary' }).getByRole('link', { name: 'Admin', exact: true })).toHaveAttribute('aria-current', 'page');
    }
    await page.context().clearCookies();
    await page.evaluate(() => localStorage.clear());
  }
});

test.describe('a member', () => {
  let account: TemporaryAccount;
  test.beforeEach(async ({ request, baseURL }) => {
    test.skip(!process.env['PLEYA_E2E_SERVER_ID'], 'creates an account: only against the disposable stack');
    account = await createTemporaryAccount(request, baseURL!);
  });
  test.afterEach(async ({ request, baseURL }) => {
    if (account) await deleteTemporaryAccount(request, baseURL!, account);
  });

  test('gets no Admin entry at either width', async ({ page }) => {
    await page.setViewportSize({ width: WIDE, height: heightFor(WIDE) });
    await signInAs(page, account);
    await expect(page.getByRole('link', { name: 'My Pleya' }).first()).toBeVisible();
    await expect(page.locator('header a[href^="/admin"], nav a[href^="/admin"], aside a[href^="/admin"]')).toHaveCount(0);
    await page.setViewportSize({ width: NARROW, height: heightFor(NARROW) });
    await expect(page.getByRole('banner').getByRole('link').first()).toBeVisible();
    await expect(page.locator('header a[href^="/admin"], nav a[href^="/admin"], aside a[href^="/admin"]')).toHaveCount(0);
  });
});
