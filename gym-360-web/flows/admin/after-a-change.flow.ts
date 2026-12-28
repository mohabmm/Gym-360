import type { Page } from '@playwright/test';
import { expect, test } from '../support/admin';
import { FEATURE, GOLD, goldHousePage, HELPER, ME, OWNER, PRO, SILVER, STARTER } from '../support/admin-data';
import { page as listPage } from '../support/pages';
import { box, button, dialog, field, row } from '../support/page';

// What an admin just saved is what every page shows, without opening the site again.

/** Goes to another page from the menu, so what was read before is still remembered. */
const goTo = (page: Page, name: string) => page.locator('aside').getByRole('link', { name, exact: true }).click();

const GYM_PLANS = 'GET /admin/gyms/plans';
const payingPro = (planName: string, monthlyPriceEgp: number) => ({ [GYM_PLANS]: [{ gymId: 'g1', planName, monthlyPriceEgp }] });

// Its gyms were still counted under the old name and price: "0 gyms, EGP 0".
test('a plan with a new name and price keeps its gyms, who pay the new price everywhere', async ({ page, room, enter }) => {
  await room.answers({ 'PUT /admin/plans/pro': {} });
  await enter('/subscriptions');
  await expect(row(page, 'Gold House')).toContainText('1,500');
  await button(page, 'Edit Pro').click();
  const window = dialog(page, 'Edit Pro Plan');
  await field(window, 'Monthly Price').fill('1700');
  await room.answers({ ...payingPro('Pro Max', 1700), 'GET /admin/plans': [STARTER, { ...PRO, name: 'Pro Max', monthlyPriceEgp: 1700 }] });
  await button(window, 'Save Changes').click();
  await expect(box(page, 'Pro Max')).toContainText(/Gyms1Plan Prices per Month.*1,700/);
  await expect(row(page, 'Gold House')).toContainText(/Pro Max.*1,700/);
  await goTo(page, 'Gyms');
  await expect(row(page, 'Gold House')).toContainText(/Pro Max.*1,700/);
});

test('a gym moved to another plan is on it on its own page and in the list', async ({ page, room, enter }) => {
  await room.answers({ ...goldHousePage(), 'PUT /admin/gyms/g1/subscription/plan': {} });
  await enter('/gyms');
  await row(page, 'Gold House').click();
  await button(page, 'Subscription & Features').click();
  await button(page, 'Change Plan').click();
  const window = dialog(page, 'Change Plan');
  await field(window, 'New Plan').selectOption('starter');
  await field(window, 'Reason').fill('Smaller now');
  await room.answers({ ...payingPro('Starter', 700), 'GET /admin/gyms/g1/subscription': { id: 's1', gymId: 'g1', planId: 'starter', planName: 'Starter' } });
  await button(window, 'Change Plan').click();
  await expect(page.getByText('Plan: Starter')).toBeVisible();
  await goTo(page, 'Gyms');
  await expect(row(page, 'Gold House')).toContainText(/Starter.*700/);
});

// The admin did not see it and could add the same gym a second time.
test("a new owner's first gym, which opens by itself, is in the list of gyms", async ({ page, room, enter }) => {
  await room.answers({ 'POST /admin/owners': { userId: 'u9', ownerId: 'o9' } });
  await enter('/gyms');
  await expect(page.getByText('2 gyms across Egypt')).toBeVisible();
  await goTo(page, 'Users');
  await button(page, /Add Gym Owner/).click();
  const window = dialog(page, 'Add Gym Owner');
  const typed = { 'First Name': 'Tarek', 'Last Name': 'Aly', 'Login Email': 'tarek@x.com', Password: 'pass-word-1', 'Company / Brand Name': 'Bronze', 'Billing Email': 'bills@x.com' };
  for (const [label, value] of Object.entries(typed)) await field(window, label).fill(value);
  await room.answers({ 'GET /gyms': listPage([GOLD, SILVER, { ...GOLD, id: 'g9', name: 'Bronze' }]), 'GET /admin/users': [ME, HELPER, OWNER, { ...OWNER, id: 'u9', email: 'tarek@x.com' }] });
  await button(window, 'Create Owner').click();
  await expect(row(page, 'tarek@x.com')).toBeVisible();
  await goTo(page, 'Gyms');
  await expect(row(page, 'Bronze')).toBeVisible();
});

test('plans, features and their switches show what was just saved', async ({ page, room, enter }) => {
  const matrix = (plans: object[], features: object[], on: boolean) =>
    ({ 'GET /admin/plans/feature-matrix': { plans, features, matrix: [{ planId: 'starter', featureId: 'f1', isEnabled: on }, { planId: 'pro', featureId: 'f1', isEnabled: true }] } });
  await room.answers({ 'PUT /admin/plans/pro': {}, 'POST /admin/features': 'f2', 'PUT /admin/plans/starter/features/f1': {}, 'DELETE /admin/plans/pro': null });
  await enter('/plans');
  await button(page, 'Edit Pro').click();
  await room.answers(matrix([STARTER, { ...PRO, monthlyPriceEgp: 1800 }], [FEATURE], false));
  await button(dialog(page, 'Edit Plan'), 'Save Changes').click();
  await expect(page.getByText('EGP 1800/mo')).toBeVisible();

  await button(page, /Add Feature/).click();
  const added = dialog(page, 'Add Feature');
  await field(added, 'Feature Name').fill('Reels');
  await field(added, 'Feature Code').fill('reels');
  await room.answers(matrix([STARTER, PRO], [FEATURE, { ...FEATURE, id: 'f2', code: 'reels', name: 'Reels' }], false));
  await button(added, 'Create Feature').click();
  await expect(button(page, 'Edit Reels')).toBeVisible();
  await button(page, /Add Feature/).click();
  await expect(field(added, 'Feature Name')).toHaveValue('');
  await button(added, 'Cancel').click();

  const starterHasIt = button(page, 'Toggle Data import').first();
  await expect(starterHasIt).toHaveAttribute('aria-pressed', 'false');
  await room.answers(matrix([STARTER, PRO], [FEATURE], true));
  await starterHasIt.click();
  await expect(starterHasIt).toHaveAttribute('aria-pressed', 'true');

  await button(page, 'Delete Pro').click();
  await room.answers(matrix([STARTER, { ...PRO, isActive: false }], [FEATURE], true));
  await button(dialog(page, 'Delete Plan'), 'Delete').click();
  await expect(page.getByText('Switched off: no new gyms')).toBeVisible();
});

test('a plan switched off is not offered to another gym, and can be switched on again', async ({ page, room, enter }) => {
  const off = { ...STARTER, isActive: false };
  await room.answers({ ...goldHousePage(), 'GET /admin/plans': [off, PRO], 'GET /admin/plans/feature-matrix': { plans: [off, PRO], features: [FEATURE], matrix: [] }, 'PUT /admin/plans/starter': {} });
  await enter('/gyms');
  await row(page, 'Gold House').click();
  await button(page, 'Subscription & Features').click();
  await button(page, 'Change Plan').click();
  await expect(dialog(page, 'Change Plan').getByRole('option')).toHaveText([/Pro/]);
  await button(dialog(page, 'Change Plan'), 'Cancel').click();

  await goTo(page, 'Plans & Features');
  await button(page, 'Edit Starter').click();
  await dialog(page, 'Edit Plan').getByLabel('Active').check();
  await button(dialog(page, 'Edit Plan'), 'Save Changes').click();
  expect((await room.sent('PUT /admin/plans/starter')).body).toMatchObject({ isActive: true });
});

test('a person suspended or deleted is shown so at once', async ({ page, room, enter }) => {
  await room.answers({ 'PATCH /admin/users/u1/status': {}, 'DELETE /admin/users/u1': {} });
  await enter('/users');
  await button(page, 'Suspend Samy Adel').click();
  await room.answers({ 'GET /admin/users': [ME, { ...OWNER, status: 'suspended' }] });
  await button(dialog(page, 'Suspend Samy Adel?'), 'Suspend').click();
  await expect(button(page, 'Activate Samy Adel')).toBeVisible();
  await button(page, 'Delete Samy Adel').click();
  const window = dialog(page, 'Permanently delete Samy Adel?');
  await window.getByRole('textbox').fill('samy@x.com');
  await room.answers({ 'GET /admin/users': [ME] });
  await button(window, 'Delete forever').click();
  await expect(row(page, 'samy@x.com')).toHaveCount(0);
});

test('the admin team is shown as it is now, and the next new admin starts from an empty form', async ({ page, room, enter }) => {
  await room.answers({ 'POST /admin/users': 'a9', 'DELETE /admin/users/a2': {} });
  await enter('/settings');
  await button(page, 'Admin Team').click();
  await button(page, /Add Admin/).click();
  const window = dialog(page, 'Add Admin User');
  for (const [label, value] of [['First Name', 'Rana'], ['Last Name', 'Said'], ['Email', 'rana@x.com'], ['Password', 'pass-word-1']]) await field(window, label).fill(value);
  await room.answers({ 'GET /admin/users': [ME, HELPER, { ...HELPER, id: 'a9', firstName: 'Rana', email: 'rana@x.com' }] });
  await button(window, 'Add Admin').click();
  await expect(row(page, 'rana@x.com')).toBeVisible();
  await button(page, /Add Admin/).click();
  await expect(field(window, 'Password')).toHaveValue('');
  await button(window, 'Cancel').click();
  await button(page, 'Remove Salma Nour').click();
  await room.answers({ 'GET /admin/users': [ME] });
  await button(dialog(page, 'Remove Admin User'), 'Remove').click();
  await expect(row(page, 'salma@x.com')).toHaveCount(0);
});
