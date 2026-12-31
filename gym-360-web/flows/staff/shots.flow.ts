import { test, expect } from '../support/staff';
import { netLine, troubles, SOON } from '../support/net';
import { button, dialog, field } from '../support/page';
import { STAFF_URL } from '../support/addresses';

for (const [name, width, dark] of [['phone', 390, false], ['phone-dark', 390, true], ['small', 320, false], ['desk', 1280, false]] as const) {
  test(`staff ${name}`, async ({ page, enter }) => {
    await page.emulateMedia({ colorScheme: dark ? 'dark' : 'light' });
    await page.setViewportSize({ width, height: width > 1000 ? 800 : 844 });
    await enter('receptionist', '/members', { lang: 'ar' });
    await expect(page.getByText('Ali Hassan').filter({ visible: true })).toBeVisible();
    const shot = (n: string) => page.screenshot({ path: `shots/staff-${name}-${n}.png` });
    let back = await troubles.noNetwork(page);
    await expect(netLine(page, 'مفيش نت')).toBeVisible();
    await shot('1-none');
    await page.mouse.wheel(0, 500); await page.waitForTimeout(400); await shot('2-scrolled');
    await page.mouse.wheel(0, -900);
    await button(page, /إضافة عضو/).first().click();
    const w = page.locator('.fixed.inset-0.z-50').first();
    await field(w, /الاسم الأول/).fill('سارة'); await field(w, /اسم العيلة|الاسم الأخير|باقي الاسم/).fill('مجدي').catch(() => {});
    await field(w, /الموبايل/).fill('01005556667'); await field(w, /الإيميل/).fill('sara@x.com');
    await w.getByRole('button').last().click(); await page.waitForTimeout(800); await shot('3-window');
    await back(); await expect(netLine(page, 'النت رجع')).toBeVisible(); await shot('4-back');
    back = await troubles.serverDown(page); await page.waitForTimeout(500);
    await w.getByRole('button').last().click().catch(() => {});
    await expect(netLine(page, 'جيم 360 واقف')).toBeVisible(SOON); await shot('5-server');
  });
}
test('staff login', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto('/login');
  await page.getByPlaceholder('you@firstgym.com').fill('desk@x.com'); await page.locator('input[type=password]').fill('right-password');
  await troubles.noNetwork(page); await button(page, 'تسجيل الدخول').click(); await page.waitForTimeout(2500);
  await page.screenshot({ path: 'shots/staff-login.png' });
  void STAFF_URL; void dialog;
});
