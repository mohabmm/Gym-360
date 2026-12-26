import type { Page } from '@playwright/test';
import { expect, test } from '../support/admin';
import { button, box, card, dialog } from '../support/page';
import { accessToken, type Room } from '../support/room';

async function signIn(page: Page, room: Room) {
  await page.goto('/login');
  await page.getByPlaceholder('admin@gym-360.com').fill(`head+${room.name}@x.com`);
  await page.getByPlaceholder('Enter your password').fill('right-password');
  await button(page, 'Sign In').click();
}

const account = (room: Room, role: string, adminRole?: string) =>
  room.answers({ 'POST /identity/login': { accessToken: accessToken(room.name, { adminRole }), refreshToken: 'r1', user: { id: 'me', firstName: 'Head', lastName: 'Admin', email: 'head@x.com', role } } });

const REFUSED = 'Invalid credentials or insufficient permissions';

test('the super admin signs in and sees the platform', async ({ page, room }) => {
  await account(room, 'platform_admin', 'super_admin');
  await signIn(page, room);
  await expect(page.getByRole('heading', { name: 'Dashboard' })).toBeVisible();
  await expect(page.locator('aside')).toContainText('super admin');
  await expect(page.locator('aside').getByRole('link', { name: 'Feature Flags' })).toBeVisible();
});

test('a gym owner with a right password is still refused', async ({ page, room }) => {
  await account(room, 'gym_owner');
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

const LIMITS = {
  admin: { closed: ['/settings', '/feature-flags', '/feature-flags/presets'], home: /:\d+\/$/ },
  support: { closed: ['/settings', '/feature-flags', '/plans', '/subscriptions', '/gyms/onboarding', '/content'], home: /:\d+\/$/ },
  analyst: { closed: ['/gyms', '/users', '/support'], home: /\/analytics$/ },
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
  await expect(page.locator('aside').getByRole('link', { name: 'Feature Flags' })).toHaveCount(0);
});

test('the dashboard shows the real totals and who needs attention', async ({ page, enter }) => {
  await enter('/');
  await expect(card(page, 'Total Gyms')).toContainText('2');
  await expect(card(page, 'Total Members')).toContainText('252');
  await expect(card(page, 'Monthly Revenue')).toContainText('2,200');
  await expect(page.getByText('1 gym with payment issues')).toBeVisible();
  await expect(box(page, 'At-Risk Gyms')).toContainText('No visits for 10 days');
  await expect(box(page, 'Recent Registrations')).toContainText('Silver House');
});

test('suspending every overdue gym asks first, and only touches active overdue ones', async ({ page, room, enter }) => {
  await room.answers({ 'POST /admin/gyms/g1/suspend': {} });
  await enter('/');
  await button(page, /Bulk Suspend Overdue \(1\)/).click();
  const window = dialog(page, 'Bulk Suspend Overdue Gyms');
  await expect(window).toContainText('They will lose access immediately');
  expect(await room.calls('POST /admin/gyms/g1/suspend')).toEqual([]);
  await button(window, 'Suspend all overdue').click();
  await expect(page.getByText('Suspended 1 overdue gym.')).toBeVisible();
  expect(await room.bodySent('POST /admin/gyms/g1/suspend')).toEqual({ reason: 'Bulk suspend — payment overdue' });
});
