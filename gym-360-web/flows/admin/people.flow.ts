import { expect, test } from '../support/admin';
import { ME, OWNER } from '../support/admin-data';
import { button, dialog, field, row, warning } from '../support/page';

const OWNERS = 'POST /admin/owners';

test('users are found by name and by role', async ({ page, enter }) => {
  await enter('/users');
  await expect(page.getByText('3 users across all roles')).toBeVisible();
  await expect(row(page, 'samy@x.com')).toContainText('Gold House');
  await page.getByPlaceholder('Search users by name or email...').fill('salma');
  await expect(row(page, 'salma@x.com')).toBeVisible();
  await expect(row(page, 'samy@x.com')).toHaveCount(0);
  await page.getByPlaceholder('Search users by name or email...').fill('');
  await page.locator('main select').first().selectOption('gym_owner');
  await expect(row(page, 'salma@x.com')).toHaveCount(0);
});

test('when each person last signed in is shown; one the server never saw is not called "never"', async ({ page, room, enter }) => {
  await room.answers({ 'GET /admin/users': [ME, { ...OWNER, lastLoginAt: '2026-12-27T10:00:00Z' }] });
  await enter('/users');
  await expect(row(page, 'samy@x.com')).toContainText('Dec 27, 2026');
  await expect(row(page, 'head@x.com')).toContainText('None recorded yet');
});

test('the admin cannot suspend or delete themselves', async ({ page, enter }) => {
  await enter('/users');
  await expect(row(page, 'samy@x.com').getByRole('button')).toHaveText(['New password', 'Suspend', 'Delete']);
  await expect(row(page, 'head@x.com').getByRole('button')).toHaveCount(0);
});

test('a suspended person is let back in at once', async ({ page, room, enter }) => {
  await room.answers({ 'GET /admin/users': [ME, { ...OWNER, status: 'suspended' }], 'PATCH /admin/users/u1/status': {} });
  await enter('/users');
  await page.locator('main select').last().selectOption('active');
  await expect(row(page, 'samy@x.com')).toHaveCount(0);
  await page.locator('main select').last().selectOption('suspended');
  await button(page, 'Activate Samy Adel').click();
  expect(await room.bodySent('PATCH /admin/users/u1/status')).toEqual({ status: 'active' });
});

test('suspending a person asks first; a refusal is said in the window', async ({ page, room, enter }) => {
  await room.refuses('PATCH /admin/users/u1/status', 'The last owner of a gym cannot be suspended');
  await enter('/users');
  await button(page, 'Suspend Samy Adel').click();
  const window = dialog(page, 'Suspend Samy Adel?');
  await expect(window).toContainText('They are signed out right away');
  await button(window, 'Suspend').click();
  await expect(window).toContainText('The last owner of a gym cannot be suspended');
  await room.answers({ 'PATCH /admin/users/u1/status': {} });
  await button(window, 'Suspend').click();
  await expect(window).toHaveCount(0);
  expect(await room.bodySent('PATCH /admin/users/u1/status')).toEqual({ status: 'suspended' });
});

test('an owner who forgot their password gets a new one from the super admin, said once', async ({ page, room, enter }) => {
  await room.answers({ 'POST /admin/users/u1/first-password': { userId: 'u1', email: 'samy@x.com', initialPassword: 'only-his' } });
  await enter('/users');
  await button(page, 'New password for Samy Adel').click();
  await button(dialog(page, 'New password for Samy Adel?'), 'Make a password').click();
  const login = dialog(page, 'New password for Samy Adel');
  for (const text of ['samy@x.com', 'only-his', 'Send it to them now.']) await expect(login).toContainText(text);
  await button(login, 'Done').click();
  await expect(page.getByText('only-his')).toHaveCount(0);
  await enter('/users', 'admin');
  await expect(row(page, 'samy@x.com')).toBeVisible();
  await expect(button(page, 'New password for Samy Adel')).toHaveCount(0);
});

test('deleting a person for good needs their email typed', async ({ page, room, enter }) => {
  await room.answers({ 'DELETE /admin/users/u1': {} });
  await enter('/users');
  await button(page, 'Delete Samy Adel').click();
  const window = dialog(page, 'Permanently delete Samy Adel?');
  await window.getByRole('textbox').fill('samy');
  await expect(button(window, 'Delete forever')).toBeDisabled();
  await window.getByRole('textbox').fill('samy@x.com');
  await button(window, 'Delete forever').click();
  await expect(window).toHaveCount(0);
  await room.sent('DELETE /admin/users/u1');
});

test('a gym owner is created with an account and a contract', async ({ page, room, enter }) => {
  await room.refuses(OWNERS, 'This email is already used', 409);
  await enter('/users');
  await button(page, /Add Gym Owner/).click();
  const window = dialog(page, 'Add Gym Owner');
  const typed = { 'First Name': 'Tarek', 'Last Name': 'Aly', 'Login Email': 'tarek@x.com', Password: 'pass-word-1', 'Company / Brand Name': 'Bronze', 'Billing Email': 'bills@x.com' };
  for (const [label, value] of Object.entries(typed)) await field(window, label).fill(value);
  await field(window, 'Plan Tier').selectOption('Starter');
  await button(window, 'Create Owner').click();
  await expect(window).toContainText('This email is already used');
  await room.answers({ [OWNERS]: { userId: 'u9', ownerId: 'o9' } });
  await button(window, 'Create Owner').click();
  await expect(window).toHaveCount(0);
  expect(await room.bodySent(OWNERS)).toMatchObject({ firstName: 'Tarek', email: 'tarek@x.com', companyName: 'Bronze', billingEmail: 'bills@x.com', planTier: 'Starter', dashboardMode: 'Both' });
});

test('the admin team: adding a helper and removing one after a question', async ({ page, room, enter }) => {
  await room.answers({ 'POST /admin/users': 'a9', 'DELETE /admin/users/a2': {} });
  await enter('/settings');
  await button(page, 'Admin Team').click();
  await expect(row(page, 'samy@x.com')).toHaveCount(0);
  await button(page, /Add Admin/).click();
  const window = dialog(page, 'Add Admin User');
  for (const [label, value] of [['First Name', 'Rana'], ['Last Name', 'Said'], ['Email', 'rana@x.com']]) await field(window, label).fill(value);
  // A password the server makes up is shown to nobody: the new admin could never sign in.
  await expect(button(window, 'Add Admin')).toBeDisabled();
  await field(window, 'Password').fill('pass-word-1');
  await field(window, 'Role').selectOption('support');
  await button(window, 'Add Admin').click();
  await expect(page.getByText('Admin user added')).toBeVisible();
  expect(await room.bodySent('POST /admin/users')).toEqual({ firstName: 'Rana', lastName: 'Said', email: 'rana@x.com', password: 'pass-word-1', adminRole: 'support' });
  await button(page, 'Remove Salma Nour').click();
  await button(dialog(page, 'Remove Admin User'), 'Remove').click();
  await expect(page.getByText('Admin user removed')).toBeVisible();
  await room.sent('DELETE /admin/users/a2');
});

test('no switch promises a protection that is not there, and no page claims a law is followed', async ({ page, enter }) => {
  await enter('/settings');
  await expect(page.getByText(/PDPL|Compliance/)).toHaveCount(0);
  await button(page, 'Security').click();
  await expect(page.locator('main')).toContainText('Two-factor sign-in and a list of allowed addresses are not built yet');
  await expect(page.locator('main').getByRole('button', { name: /Toggle/ })).toHaveCount(0);
});

const SECURITY = '/admin/security-settings';

test('for production, each new person gets a password of their own and choosing one can no longer be skipped', async ({ page, room, enter }) => {
  const saved = { twoFactorRequired: true, ipWhitelistEnabled: false, ownFirstPassword: false, canSkipNewPassword: true };
  await room.answers({ [`PATCH ${SECURITY}`]: {} });
  await enter('/settings');
  await button(page, 'Security').click();
  const [own, skip] = [button(page, 'New people start with a password of their own'), button(page, 'The new-password screen can be skipped')];
  await expect(own).toHaveAttribute('aria-pressed', 'false');
  await expect(skip).toHaveAttribute('aria-pressed', 'true');

  await room.answers({ [`GET ${SECURITY}`]: { ...saved, ownFirstPassword: true } });
  await own.click();
  await expect(own).toHaveAttribute('aria-pressed', 'true');
  expect(await room.bodySent(`PATCH ${SECURITY}`)).toEqual({ ownFirstPassword: true });

  await room.refuses(`PATCH ${SECURITY}`, 'Down');
  await skip.click();
  await expect(page.getByText('Down')).toBeVisible();
  await expect(skip).toHaveAttribute('aria-pressed', 'true');
});

const CONFIG = 'GET /admin/platform-config';

test('platform details open as saved, and only what was changed is sent', async ({ page, room, enter }) => {
  await room.answers({ [CONFIG]: { platformName: 'Gym 360 Egypt', defaultLanguage: 'en', defaultCurrency: 'USD', supportEmail: 'old@x.com' }, 'PATCH /admin/platform-config': {} });
  await enter('/settings');
  await expect(field(page, 'Platform Name')).toHaveValue('Gym 360 Egypt');
  await expect(field(page, 'Default Language')).toHaveValue('en');
  await expect(button(page, 'Save Changes')).toBeDisabled();
  await field(page, 'Support Email').fill('help@x.com');
  await button(page, 'Save Changes').click();
  await expect(page.getByText('Platform config saved')).toBeVisible();
  expect(await room.bodySent('PATCH /admin/platform-config')).toEqual({ supportEmail: 'help@x.com' });
});

test('platform details that did not load cannot be overwritten', async ({ page, room, enter }) => {
  await room.refuses(CONFIG, 'Down', 500);
  await enter('/settings');
  await expect(warning(page, 'they cannot be changed now')).toBeVisible();
  await expect(button(page, 'Save Changes')).toHaveCount(0);
});

test('Android publishing is switched off, and a refusal says why', async ({ page, room, enter }) => {
  await room.refuses('PATCH /admin/release-settings', 'A release is running');
  await enter('/settings');
  await button(page, 'Release Automation').click();
  const publish = button(page, /Toggle Android/);
  await expect(publish).toHaveAttribute('aria-pressed', 'true');
  await publish.click();
  await expect(page.getByText('A release is running')).toBeVisible();
  await expect(publish).toHaveAttribute('aria-pressed', 'true');
  await room.answers({ 'PATCH /admin/release-settings': {}, 'GET /admin/release-settings': { androidInternalAutoPublish: false, updatedAt: '2026-12-27T10:00:00Z' } });
  await publish.click();
  await expect(publish).toHaveAttribute('aria-pressed', 'false');
  expect(await room.bodySent('PATCH /admin/release-settings')).toEqual({ androidInternalAutoPublish: false });
});

test('people who cannot be read are not shown as nobody', async ({ page, room, enter }) => {
  await room.refuses('GET /admin/users', 'Down', 500);
  await enter('/users');
  await expect(page.locator('main')).toContainText('Failed to load users');
  await enter('/settings');
  await button(page, 'Admin Team').click();
  await expect(warning(page, 'Could not load the admin team.')).toBeVisible();
});
