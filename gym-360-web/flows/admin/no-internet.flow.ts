import { expect, test } from '../support/admin';
import { ADMIN_URL } from '../support/addresses';
import { fitsAcross } from '../support/fits';
import { movesPageDown, netLine, NO_INTERNET, NO_NETWORK, SERVER_DOWN, SERVER_PROBLEM, SOON, troubles, TRY_AGAIN } from '../support/net';
import { button, dialog, field, row, warning } from '../support/page';

test('the net drops on an open page: the page says so, keeps what it shows, and is read again when it is back', async ({ page, room, enter }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await enter('/gyms', 'super_admin', 'ar');
  const gym = page.getByText('Gold House', { exact: true }).filter({ visible: true }); // a table, or cards on a phone
  await expect(gym).toBeVisible();
  const back = await troubles.noNetwork(page);
  await expect(netLine(page, 'مفيش نت. افتح الواي فاي أو الداتا.')).toBeVisible();
  await movesPageDown(page, 'مفيش نت. افتح الواي فاي أو الداتا.');
  await expect(gym).toBeVisible();
  await fitsAcross(page);

  const asked = (await room.calls('GET /gyms')).length;
  await back();
  await expect(netLine(page, 'النت رجع.')).toBeVisible();
  await expect.poll(async () => (await room.calls('GET /gyms')).length).toBeGreaterThan(asked);
  await expect(netLine(page, 'النت رجع.')).toHaveCount(0);
});

const INSTEAD_OF_SAVING = [['noNetwork', NO_NETWORK, TRY_AGAIN], ['noInternet', NO_INTERNET, TRY_AGAIN], ['serverDown', SERVER_DOWN, SERVER_PROBLEM]] as const;

for (const [trouble, line, refusal] of INSTEAD_OF_SAVING) {
  test(`${trouble}: a new plan is not saved, the admin is told why, what was typed stays, and one press saves it later`, async ({ page, room, enter }) => {
    await room.answers({ 'POST /admin/plans': 'new' });
    await enter('/plans');
    await button(page, /Create Plan/).click();
    const window = dialog(page, 'Create Plan');
    await field(window, 'Plan Name').fill('Mini');
    await field(window, 'Plan Code').fill('mini');
    const back = await troubles[trouble](page);
    await button(window, 'Create Plan').click();
    await expect(warning(page, refusal)).toBeVisible(SOON);
    await expect(netLine(page, line)).toBeVisible();
    await expect(field(window, 'Plan Name')).toHaveValue('Mini');

    await back();
    await expect(netLine(page, line)).toHaveCount(0);
    expect(await room.calls('POST /admin/plans')).toHaveLength(0);
    await button(window, 'Create Plan').click();
    await expect(window).toHaveCount(0);
    expect(await room.calls('POST /admin/plans')).toHaveLength(1);
  });
}

test('a page pressed with no net opens by itself when the net is back', async ({ page, enter }) => {
  await enter('/gyms');
  await expect(row(page, 'Gold House')).toBeVisible();
  const back = await troubles.noNetwork(page);
  await page.locator('aside a[href="/plans"]').click();
  await expect(netLine(page, NO_NETWORK)).toBeVisible();
  await expect(row(page, 'Gold House')).toBeVisible();
  await back();
  await expect(page).toHaveURL(/\/plans$/);
});

test('signing in with no net says so and keeps what was typed', async ({ page }) => {
  await page.context().addCookies([{ name: 'gymapp_locale', value: 'en', url: ADMIN_URL }]);
  await page.goto('/login');
  await page.getByPlaceholder('admin@gym-360.com').fill('head@x.com');
  await page.getByPlaceholder('Enter your password').fill('right-password');
  await troubles.noNetwork(page);
  await button(page, 'Sign In').click();
  await expect(page.getByText(TRY_AGAIN)).toBeVisible();
  await expect(page.getByPlaceholder('Enter your password')).toHaveValue('right-password');
});
