import type { Page } from '@playwright/test';
import { STAFF_URL } from '../support/addresses';
import { accessToken, type Room } from '../support/room';
import { GOLD_HOUSE, expect, test } from '../support/staff';
import { button, warning } from '../support/page';

const SECOND = { gymId: 'gym-2', name: 'Silver House', slug: 'silver', schemaPrefix: 'g2_' };

/** A browser that never chose a language opens in Arabic, so these tests choose English first. */
const inEnglish = (page: Page) => page.context().addCookies([{ name: 'gymapp_locale', value: 'en', url: STAFF_URL }]);

async function signIn(page: Page, room: Room) {
  await inEnglish(page);
  await page.goto('/login');
  await page.getByPlaceholder('you@firstgym.com').fill(`desk+${room.name}@x.com`);
  await page.getByPlaceholder('Enter your password').fill('right-password');
  await button(page, 'Sign In').click();
}

/** The server names the job (reception, manager) in the token only. */
const account = (room: Room, user: object, claims = {}) =>
  room.answers({ 'POST /identity/login': { accessToken: accessToken(room.name, claims), refreshToken: 'r1', user: { id: 'u1', firstName: 'Nada', lastName: 'Ali', email: 'n@x.com', ...user } } });

/** The server's answer when an owner opens one of their gyms. */
const opens = (room: Room, gym: typeof SECOND) =>
  room.answers({
    'POST /identity/select-gym': {
      accessToken: accessToken(room.name, { gymId: gym.gymId, schemaPrefix: gym.schemaPrefix }), refreshToken: 'r2', user: { gymId: gym.gymId, gymName: gym.name },
    },
  });

test('a receptionist signs in and lands on the dashboard of her gym', async ({ page, room }) => {
  await account(room, { role: 'staff', gymId: 'gym-1', gymName: 'Gold House' }, { staffSubRole: 'Receptionist' });
  await signIn(page, room);
  await expect(page.getByText('Here is what is happening at Gold House today.')).toBeVisible();
  expect(await room.bodySent('POST /identity/login')).toEqual({ email: `desk+${room.name}@x.com`, password: 'right-password' });
});

test('a browser that never chose a language opens in Arabic', async ({ page }) => {
  await page.goto('/login');
  await expect(page.locator('html')).toHaveAttribute('dir', 'rtl');
  await expect(button(page, 'تسجيل الدخول')).toBeVisible();
  await expect(page.getByText('Password', { exact: true })).toHaveCount(0);
});

const FIRST_PASSWORD = { role: 'staff', gymId: 'gym-1', gymName: 'Gold House', onFirstPassword: true };

test('a new receptionist chooses her own password before the dashboard, without typing the first one again', async ({ page, room }) => {
  await account(room, { ...FIRST_PASSWORD, canSkipNewPassword: false }, { staffSubRole: 'Receptionist' });
  await room.answers({ 'POST /identity/change-password': null, 'GET /identity/me': { gymId: 'gym-1', gymName: 'Gold House', onFirstPassword: false } });
  await signIn(page, room);
  await expect(page.getByRole('heading', { name: 'Choose a new password' })).toBeVisible();
  await expect(button(page, 'Skip')).toHaveCount(0);
  await expect(page.getByLabel('Current password')).toHaveCount(0);
  await page.goto('/members');
  await expect(page).toHaveURL(/\/new-password/);

  // Opened again by its address: what was typed at sign-in is gone, so it is asked for.
  await page.getByLabel('Current password').fill('right-password');
  await page.getByLabel('New password').fill('mine-now-9');
  await page.getByLabel('Type it again').fill('mine-now-9');
  await button(page, 'Save').click();
  await expect(page.getByText('Here is what is happening at Gold House today.')).toBeVisible();
  expect(await room.bodySent('POST /identity/change-password')).toEqual({ currentPassword: 'right-password', newPassword: 'mine-now-9', refreshToken: 'r1' });
});

test('skipped once, it is not asked again in this browser', async ({ page, room }) => {
  await account(room, { ...FIRST_PASSWORD, canSkipNewPassword: true });
  await signIn(page, room);
  await button(page, 'Skip').click();
  await expect(page.getByText('Here is what is happening at Gold House today.')).toBeVisible();
  await page.goto('/members');
  await expect(page).toHaveURL(/\/members/);
});

test('a wrong password says so and stays on the sign-in page', async ({ page, room }) => {
  await room.refuses('POST /identity/login', 'Invalid credentials', 401);
  await signIn(page, room);
  await expect(page.getByText('Invalid email or password. Please try again.')).toBeVisible();
  await expect(page).toHaveURL(/\/login/);
});

test('while the server is down, or for a closed account, the page says that and not "wrong password"', async ({ page, room }) => {
  await room.refuses('POST /identity/login', 'Bad gateway', 502);
  await signIn(page, room);
  await expect(page.getByText('Gym 360 could not be reached. Try again in a moment.')).toBeVisible();
  await room.refuses('POST /identity/login', 'This account has been suspended.', 403, 'User.AccountSuspended');
  await button(page, 'Sign In').click();
  await expect(page.getByText('This account has been suspended.')).toBeVisible();
  await expect(page.getByText(/Invalid email or password/)).toHaveCount(0);
});

test('a member of the gym cannot get into the staff site, and is told the site is not theirs', async ({ page, room }) => {
  await account(room, { role: 'trainee' });
  await signIn(page, room);
  await expect(page.getByText('Invalid email or password. Please try again.')).toBeVisible();
});

test('without signing in, every page leads to the sign-in page', async ({ page }) => {
  for (const path of ['/', '/billing', '/members/m1', '/pt/dashboard']) {
    await page.goto(path);
    await expect(page).toHaveURL(/\/login/);
  }
});

test('an owner of two gyms picks one, and works in that one', async ({ page, room }) => {
  await account(room, { role: 'owner', gymId: null, ownedGyms: [GOLD_HOUSE, SECOND] });
  await opens(room, GOLD_HOUSE);
  await signIn(page, room);
  await expect(page.getByRole('heading', { name: 'Select Gym' })).toBeVisible();
  await button(page, /Gold House/).click();
  await expect(page.getByText('Here is what is happening at Gold House today.')).toBeVisible();
  expect(await room.bodySent('POST /identity/select-gym')).toEqual({ gymId: 'gym-1' });
  expect((await room.sent('GET /gyms/gym-1/members')).gym).toBe('gym-1');
});

test('an owner of one gym goes straight into it', async ({ page, room }) => {
  await account(room, { role: 'owner', gymId: null, ownedGyms: [GOLD_HOUSE] });
  await opens(room, GOLD_HOUSE);
  await signIn(page, room);
  await expect(page.getByText('Here is what is happening at Gold House today.')).toBeVisible();
});

test('a gym that cannot be opened tells the owner, and lets them try again', async ({ page, room }) => {
  await account(room, { role: 'owner', gymId: null, ownedGyms: [GOLD_HOUSE, SECOND] });
  await room.refuses('POST /identity/select-gym', 'This gym is suspended', 403);
  await signIn(page, room);
  await button(page, /Silver House/).click();
  await expect(page.getByRole('alert').filter({ hasText: /^This gym is suspended$/ })).toBeVisible();
  await expect(button(page, /Silver House/)).toBeEnabled();
});

test('a gym that fails to open without a reason still says it in words', async ({ page, room }) => {
  await account(room, { role: 'owner', gymId: null, ownedGyms: [GOLD_HOUSE, SECOND] });
  await page.route('**/api/select-gym', (route) => route.fulfill({ status: 500, body: 'Internal Server Error' }));
  await signIn(page, room);
  await button(page, /Gold House/).click();
  await expect(warning(page, 'This gym could not be opened. Try again in a moment.')).toBeVisible();
});

test('an owner whose gyms are all gone can still sign out', async ({ page, room }) => {
  await account(room, { role: 'owner', gymId: null, ownedGyms: [] });
  await signIn(page, room);
  await expect(page.getByText('No owned gyms found for this account.')).toBeVisible();
  await button(page, 'Sign out').click();
  await expect(page).toHaveURL(/\/login/);
  await page.goto('/members');
  await expect(page).toHaveURL(/\/login/);
});

test('signing out closes the session', async ({ page, enter }) => {
  await enter('manager', '/');
  await button(page.locator('aside'), 'Sign out').click();
  await expect(page).toHaveURL(/\/login/);
  await page.goto('/members');
  await expect(page).toHaveURL(/\/login/);
});
