import { expect, test } from '../support/admin';
import { goldHousePage } from '../support/admin-data';
import { fitsAcross, isWithinReach } from '../support/fits';
import { button } from '../support/page';

const DARK = /(^| )dark( |$)/;

test('the look goes round: as the computer, light, dark; and is kept', async ({ page, enter }) => {
  await page.emulateMedia({ colorScheme: 'light' });
  await enter('/reports');
  const look = page.getByRole('button', { name: /^Theme:/ });
  await expect(look).toHaveAttribute('title', 'Theme: System');
  await expect(page.locator('html')).not.toHaveClass(DARK);
  await page.emulateMedia({ colorScheme: 'dark' });
  await expect(page.locator('html')).toHaveClass(DARK);
  await look.click();
  await expect(look).toHaveAttribute('title', 'Theme: Light');
  await expect(page.locator('html')).not.toHaveClass(DARK);
  await look.click();
  await expect(page.locator('html')).toHaveClass(DARK);
  await page.reload();
  await expect(look).toHaveAttribute('title', 'Theme: Dark');
});

test('the menu folds to its pictures and back', async ({ page, enter }) => {
  await enter('/reports');
  const menu = page.locator('aside');
  await expect(menu).toContainText('Head Admin');
  await menu.getByRole('button').first().click();
  await expect(menu).not.toContainText('Gym Onboarding');
  await expect(menu.getByRole('link')).toHaveCount(12);
  await menu.getByRole('button').first().click();
  await expect(menu).toContainText('Gym Onboarding');
});

test('on a phone the lists become cards that say what each value is', async ({ page, enter }) => {
  await page.setViewportSize({ width: 600, height: 900 });
  await enter('/users');
  const card = page.locator('main div.md\\:hidden > div').filter({ hasText: 'samy@x.com' });
  await expect(card).toContainText('Gold House');
  await expect(card.locator('dt')).toContainText(['Role']);
  await page.getByPlaceholder('Search users by name or email...').fill('nobody like that');
  await expect(page.getByText('No data found.').last()).toBeVisible();
});

test('on a laptop and on a phone the buttons of a person are on the screen, in both languages', async ({ page, enter }) => {
  const buttons = { en: ['New password for Samy Adel', 'Suspend Samy Adel'], ar: ['كلمة مرور جديدة لـ Samy Adel', 'إيقاف حساب Samy Adel'] };
  for (const width of [1366, 1024, 390, 320]) {
    await page.setViewportSize({ width, height: 800 });
    for (const lang of ['en', 'ar'] as const) {
      await enter('/users', 'super_admin', lang);
      for (const name of buttons[lang]) await isWithinReach(page.getByRole('button', { name, exact: true }));
      await fitsAcross(page);
    }
  }
});

test('signing out goes to the sign-in page', async ({ page, enter }) => {
  await enter('/reports');
  await page.locator('aside').getByRole('button').last().click();
  await expect(page).toHaveURL(/\/login/);
  await expect(button(page, /Sign In/i)).toBeVisible();
});

test('on a phone the menu is a drawer: it opens over the page and goes away with the choice', async ({ page, enter }) => {
  await page.setViewportSize({ width: 390, height: 844 });
  await enter('/users');
  const menu = page.locator('aside');
  await expect(menu).toBeHidden();
  await button(page, 'Open the menu').click();
  await menu.getByRole('link', { name: 'Reports', exact: true }).click();
  await expect(page).toHaveURL(/\/reports$/);
  await expect(menu).toBeHidden();
});

test('in Arabic the menu, the gyms and a gym read in Arabic', async ({ page, room, enter }) => {
  await room.answers(goldHousePage());
  await enter('/gyms', 'super_admin', 'ar');
  await expect(page.getByRole('heading', { level: 1, name: 'كل الجيمات' })).toBeVisible();
  await expect(page.locator('aside').getByRole('link', { name: 'المستخدمين' })).toBeVisible();
  await page.getByRole('row').filter({ hasText: 'Gold House' }).click();
  await button(page, 'الاشتراك والمميزات').click();
  await expect(page.getByText('212/من غير حد')).toBeVisible();
});
