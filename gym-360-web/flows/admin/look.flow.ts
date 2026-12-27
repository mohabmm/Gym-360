import { expect, test } from '../support/admin';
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

test('signing out goes to the sign-in page', async ({ page, enter }) => {
  await enter('/reports');
  await page.locator('aside').getByRole('button').last().click();
  await expect(page).toHaveURL(/\/login/);
  await expect(button(page, /Sign In/i)).toBeVisible();
});
