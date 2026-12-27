import { expect, test } from '../support/admin';
import { button, dialog, field, row } from '../support/page';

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

test('the admin cannot suspend or delete themselves', async ({ page, enter }) => {
  await enter('/users');
  await expect(row(page, 'samy@x.com').getByRole('button')).toHaveCount(2);
  await expect(row(page, 'head@x.com').getByRole('button')).toHaveCount(0);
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
  // Left blank, the server made up a password and told nobody.
  await expect(button(window, 'Add Admin')).toBeDisabled();
  await field(window, 'First Password').fill('for-rana-1');
  await field(window, 'Role').selectOption('support');
  await button(window, 'Add Admin').click();
  await expect(page.getByText('Admin user added')).toBeVisible();
  expect(await room.bodySent('POST /admin/users')).toEqual({ firstName: 'Rana', lastName: 'Said', email: 'rana@x.com', password: 'for-rana-1', adminRole: 'support' });
  await button(page, 'Remove Salma Nour').click();
  await button(dialog(page, 'Remove Admin User'), 'Remove').click();
  await expect(page.getByText('Admin user removed')).toBeVisible();
  await room.sent('DELETE /admin/users/a2');
});

test('a security switch the server refuses goes back to where it was', async ({ page, room, enter }) => {
  await room.refuses('PATCH /admin/security-settings', 'Not allowed');
  await enter('/settings');
  await button(page, 'Security').click();
  const twoFactor = button(page, 'Toggle two-factor authentication');
  await expect(twoFactor).toHaveAttribute('aria-pressed', 'true');
  await twoFactor.click();
  await expect(page.getByText('Failed to update 2FA setting')).toBeVisible();
  await expect(twoFactor).toHaveAttribute('aria-pressed', 'true');
  expect(await room.bodySent('PATCH /admin/security-settings')).toEqual({ twoFactorRequired: false });
});

test('platform details are saved', async ({ page, room, enter }) => {
  await room.answers({ 'PATCH /admin/platform-config': {} });
  await enter('/settings');
  await field(page, 'Support Email').fill('help@x.com');
  await button(page, 'Save Changes').click();
  await expect(page.getByText('Platform config saved')).toBeVisible();
  expect(await room.bodySent('PATCH /admin/platform-config')).toMatchObject({ supportEmail: 'help@x.com', defaultCurrency: 'EGP' });
});
