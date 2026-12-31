import { test, expect } from '../support/admin';
import { netLine, troubles } from '../support/net';
import { button } from '../support/page';

for (const [name, width] of [['phone', 390], ['desk', 1280]] as const) {
  test(`admin ${name}`, async ({ page, enter }) => {
    await page.setViewportSize({ width, height: 844 });
    await enter('/gyms', 'super_admin', 'ar');
    await expect(page.getByText('Gold House', { exact: true }).filter({ visible: true })).toBeVisible();
    const back = await troubles.noNetwork(page);
    await expect(netLine(page, 'مفيش نت')).toBeVisible();
    await page.screenshot({ path: `shots/admin-${name}-1-none.png` });
    await back(); await expect(netLine(page, 'النت رجع')).toBeVisible();
    await page.screenshot({ path: `shots/admin-${name}-2-back.png` });
  });
}
test('admin login', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto('/login');
  await page.getByPlaceholder('admin@gym-360.com').fill('head@x.com'); await page.locator('input[type=password]').fill('right-password');
  await troubles.noNetwork(page); await button(page, /دخول/).click(); await page.waitForTimeout(2500);
  await page.screenshot({ path: 'shots/admin-login.png' });
});
