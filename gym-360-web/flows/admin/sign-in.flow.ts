import type { Page } from '@playwright/test';
import { expect, test } from '../support/admin';
import { ADMIN_URL } from '../support/addresses';
import { button, box, card } from '../support/page';
import { accessToken, type Room } from '../support/room';

/** A browser that never chose a language opens in Arabic, so these tests choose English first. */
async function signIn(page: Page, room: Room) {
  await page.context().addCookies([{ name: 'gymapp_locale', value: 'en', url: ADMIN_URL }]);
  await page.goto('/login');
  await page.getByPlaceholder('admin@gym-360.com').fill(`head+${room.name}@x.com`);
  await page.getByPlaceholder('Enter your password').fill('right-password');
  await button(page, 'Sign In').click();
}

const account = (room: Room, role: string, adminRole?: string, standing: object = {}) =>
  room.answers({ 'POST /identity/login': { accessToken: accessToken(room.name, { adminRole }), refreshToken: 'r1', user: { id: 'me', firstName: 'Head', lastName: 'Admin', email: 'head@x.com', role, ...standing } } });

const REFUSED = 'Invalid credentials or insufficient permissions';

test('the super admin signs in and sees the platform', async ({ page, room }) => {
  await account(room, 'admin', 'super_admin');
  await signIn(page, room);
  await expect(page.getByRole('heading', { name: 'Dashboard' })).toBeVisible();
  await expect(page.locator('aside')).toContainText('super admin');
  await expect(page.locator('aside a[href="/feature-flags"]')).toBeVisible();
});

test('a browser that never chose a language opens in Arabic', async ({ page }) => {
  await page.goto('/login');
  await expect(page.locator('html')).toHaveAttribute('dir', 'rtl');
  await expect(page.getByRole('heading', { name: 'إدارة جيم 360' })).toBeVisible();
});

test('signing out leaves nobody signed in on that computer', async ({ page, enter }) => {
  await enter('/gyms');
  await expect(page.getByText('Gold House').first()).toBeVisible();
  await page.locator('aside').getByRole('button', { name: /sign out|log ?out/i }).click();
  await expect(page).toHaveURL(/\/login/);
  await page.goto('/gyms');
  await expect(page).toHaveURL(/\/login/);
});

test('a new admin chooses their own password before the dashboard, and is told it is saved', async ({ page, room }) => {
  await account(room, 'admin', 'super_admin', { onFirstPassword: true, canSkipNewPassword: false });
  await room.answers({ 'POST /identity/change-password': null, 'GET /identity/me': { onFirstPassword: false } });
  await signIn(page, room);
  await expect(page.getByRole('heading', { name: 'Choose a new password' })).toBeVisible();
  await expect(button(page, 'Skip')).toHaveCount(0);
  await page.getByLabel('New password').fill('mine-now-9');
  await page.getByLabel('Type it again').fill('mine-now-9');
  await button(page, 'Save').click();
  await expect(page.getByRole('status').filter({ hasText: 'Your password is changed.' })).toBeVisible();
  await button(page, 'OK').click();
  await expect(page.getByRole('heading', { name: 'Dashboard' })).toBeVisible();
  expect(await room.bodySent('POST /identity/change-password')).toEqual({ currentPassword: 'right-password', newPassword: 'mine-now-9', refreshToken: 'r1' });
});

test('any admin changes their password from the key at the top', async ({ page, room, enter }) => {
  await enter('/analytics', 'analyst');
  await room.refuses('POST /identity/change-password', 'Invalid credentials', 401, 'User.InvalidCredentials');
  await page.getByRole('link', { name: 'Change password' }).click();
  await page.getByLabel('Current password').fill('forgotten-1');
  await page.getByLabel('New password').fill('mine-now-9');
  await page.getByLabel('Type it again').fill('mine-now-9');
  await button(page, 'Save').click();
  await expect(page.getByRole('alert').filter({ hasText: 'The current password is not right.' })).toBeVisible();
});

test('a gym owner with a right password is still refused', async ({ page, room }) => {
  await account(room, 'owner');
  await signIn(page, room);
  await expect(page.getByText(REFUSED)).toBeVisible();
  await page.goto('/gyms');
  await expect(page).toHaveURL(/\/login/);
});

test('a wrong password is refused', async ({ page, room }) => {
  await room.refuses('POST /identity/login', 'Invalid credentials', 401);
  await signIn(page, room);
  await expect(page.getByText(REFUSED)).toBeVisible();
});

test('while the server is down, or for a suspended admin, the page says that and not "invalid credentials"', async ({ page, room }) => {
  await room.refuses('POST /identity/login', 'Bad gateway', 502);
  await signIn(page, room);
  await expect(page.getByText('Gym 360 could not be reached. Try again in a moment.')).toBeVisible();
  await room.refuses('POST /identity/login', 'This account has been suspended.', 403, 'User.AccountSuspended');
  await button(page, 'Sign In').click();
  await expect(page.getByText('This account has been suspended.')).toBeVisible();
  await expect(page.getByText(REFUSED)).toHaveCount(0);
});

const LIMITS = {
  admin: { closed: ['/settings', '/feature-flags', '/feature-flags/presets'], home: /:\d+\/$/ },
  support: { closed: ['/settings', '/feature-flags', '/plans', '/subscriptions', '/gyms/onboarding', '/content'], home: /:\d+\/$/ },
  analyst: { closed: ['/gyms', '/users', '/reports'], home: /\/analytics$/ },
} as const;

for (const role of ['admin', 'support', 'analyst'] as const) {
  test(`what a ${role} may not open sends them back`, async ({ page, enter }) => {
    const { closed, home } = LIMITS[role];
    await enter('/', role);
    for (const path of closed) {
      await page.goto(path);
      await expect(page, path).toHaveURL(home);
    }
  });
}

test('only the super admin sees feature control in the menu', async ({ page, enter }) => {
  await enter('/', 'admin');
  await expect(page.locator('aside').getByRole('link', { name: 'Gyms', exact: true })).toBeVisible();
  await expect(page.locator('aside a[href="/feature-flags"]')).toHaveCount(0);
});

test('the dashboard shows the real totals and who needs attention', async ({ page, enter }) => {
  await enter('/');
  await expect(card(page, 'Total Gyms')).toContainText('2');
  await expect(card(page, 'Total Members')).toContainText('252');
  await expect(card(page, 'Plan Prices per Month')).toContainText('2,200');
  await expect(page.getByText('1 gym with payment issues')).toBeVisible();
  await expect(box(page, 'At-Risk Gyms')).toContainText('No visits for 10 days');
  await expect(box(page, 'Recent Registrations')).toContainText('Silver House');
});
