import { button } from '../support/page';
import { expect, test } from '../support/staff';
import { GYM, quietGym } from '../support/staff-data';

const OPEN = quietGym()[`GET ${GYM}`] as object;

test('a suspended gym: every page says so and who to call, also after a reload; once it runs again the page is back', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${GYM}`]: { ...OPEN, status: 'Suspended' } });
  await enter('receptionist', '/members');
  const notice = page.getByRole('alert').filter({ hasText: 'This gym is suspended' });
  await expect(notice).toContainText('Everything you had here is kept');
  await expect(notice.getByRole('link', { name: '+201156039209' })).toHaveAttribute('href', 'tel:+201156039209');
  await expect(notice.getByRole('link', { name: 'Write on WhatsApp' })).toHaveAttribute('href', /^https:\/\/wa\.me\/201156039209\?text=/);
  await page.reload();
  await expect(notice).toBeVisible();
  await page.goto('/billing');
  await expect(notice).toBeVisible();
  await expect(page.getByRole('heading', { level: 1, name: 'Billing' })).toHaveCount(0);
  await room.answers({ [`GET ${GYM}`]: OPEN });
  await button(notice, 'Look again').click();
  await expect(page.getByRole('heading', { level: 1, name: 'Billing' })).toBeVisible();
});

test('on a phone and on a tablet the menu is a drawer: the page keeps the whole width', async ({ page, enter }) => {
  for (const width of [390, 820]) {
    await page.setViewportSize({ width, height: 900 });
    await enter('receptionist', '/members');
    const menu = page.locator('aside');
    await expect(menu).toBeHidden();
    const main = await page.locator('main').first().boundingBox();
    expect(main?.width).toBeGreaterThan(width - 20);
    await button(page, 'Open the menu').click();
    await expect(menu).toBeVisible();
    await page.keyboard.press('Escape');
    await expect(menu).toBeHidden();
    await button(page, 'Open the menu').click();
    await menu.getByRole('link', { name: 'Check-Ins' }).click();
    await expect(page).toHaveURL(/\/check-ins$/);
    await expect(menu).toBeHidden();
  }
});
