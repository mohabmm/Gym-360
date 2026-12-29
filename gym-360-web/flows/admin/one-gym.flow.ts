import type { Page } from '@playwright/test';
import { expect, test } from '../support/admin';
import { GOLD, goldHousePage } from '../support/admin-data';
import { page as listPage } from '../support/pages';
import { ALI, OMAR, PAYMENT } from '../support/staff-data';
import { button, card, dialog, field, row, warning } from '../support/page';

test.beforeEach(async ({ room }) => {
  await room.answers(goldHousePage());
});

test('a gym shows its owner, its real plan and its payment state', async ({ page, enter }) => {
  await enter('/gyms/g1');
  await expect(page.getByText('Cairo | Code: GOLD | Owner: Samy Adel')).toBeVisible();
  await expect(page.getByText('Plan: Pro')).toBeVisible();
  await expect(page.getByText('Payment: overdue')).toBeVisible();
});

// The server refuses these to support, so the buttons could only fail.
test('support reads a gym and is offered no change to it', async ({ page, room, enter }) => {
  await room.answers({ ...settingsWith([]), 'GET /gyms/g1/staff': [] });
  await enter('/gyms/g1', 'support');
  await expect(page.getByText('Plan: Pro')).toBeVisible();
  for (const change of [/^Edit/, /Suspend/, /Delete/]) await expect(button(page, change)).toHaveCount(0);

  await button(page, 'Subscription & Features').click();
  await expect(page.getByText("Only the super admin sees and changes this gym's features.")).toBeVisible();
  await expect(page.getByRole('switch')).toHaveCount(0);
  expect(await room.calls('GET /admin/feature-flags/gyms/g1')).toEqual([]);
  await expect(button(page, 'Change Plan')).toHaveCount(0);

  await button(page, 'Staff').click();
  await expect(page.getByText(/No staff members at this gym yet/)).toBeVisible();
  await expect(button(page, /Add Staff/)).toHaveCount(0);

  await button(page, 'Settings').click();
  await expect(button(page, 'Save').first()).toBeDisabled();
});

test('support and analysts are not offered to suspend, add or delete anybody', async ({ page, enter }) => {
  await enter('/', 'analyst');
  await expect(page.getByText('1 gym with payment issues')).toBeVisible();
  await expect(button(page, /Bulk Suspend/)).toHaveCount(0);
  await enter('/gyms', 'support');
  await expect(row(page, 'Gold House')).toBeVisible();
  await expect(button(page, /Add Gym/)).toHaveCount(0);
  await enter('/users', 'support');
  await expect(row(page, 'samy@x.com')).toBeVisible();
  for (const change of [/Add Gym Owner/, /^Suspend/, /^Delete/]) await expect(button(page, change)).toHaveCount(0);
});

test('suspending needs a reason; a refusal can be read over the window', async ({ page, room, enter }) => {
  await room.refuses('POST /admin/gyms/g1/suspend', 'This gym paid an hour ago');
  await enter('/gyms/g1');
  await button(page, /Suspend/).click();
  const window = dialog(page, 'Suspend Gym');
  await expect(button(window, 'Suspend')).toBeDisabled();
  await window.getByRole('textbox').fill('Not paid for 45 days');
  await button(window, 'Suspend').click();
  await expect(warning(page, 'This gym paid an hour ago')).toBeVisible();
  await button(page, 'Dismiss').click();
  await expect(window).toBeVisible();
  await room.answers({ 'POST /admin/gyms/g1/suspend': {} });
  await button(window, 'Suspend').click();
  await expect(window).toHaveCount(0);
  expect(await room.bodySent('POST /admin/gyms/g1/suspend')).toEqual({ reason: 'Not paid for 45 days' });
});

test("deleting a gym for good needs its name typed", async ({ page, room, enter }) => {
  await room.answers({ 'DELETE /admin/gyms/g1': {} });
  await enter('/gyms/g1');
  await button(page, /Delete/).click();
  const window = dialog(page, 'Permanently delete gym');
  await window.getByRole('textbox').fill('Gold');
  await expect(button(window, 'Delete forever')).toBeDisabled();
  await window.getByRole('textbox').fill('gold house');
  await button(window, 'Delete forever').click();
  await expect(page).toHaveURL(/\/gyms$/);
  await room.sent('DELETE /admin/gyms/g1');
});

test('its price is that of its plan; a gym on none is not shown as paying EGP 0', async ({ page, room, enter }) => {
  await enter('/gyms/g1');
  await expect(card(page, 'Pays per Month')).toContainText('1,500');
  await room.refuses('GET /admin/gyms/g1/subscription', 'Not found', 404, 'Billing.SubscriptionNotFound');
  await page.reload();
  await expect(page.getByText('Plan: No Plan')).toBeVisible();
  await expect(card(page, 'Pays per Month')).toContainText('—');
  await room.refuses('GET /admin/gyms/g1/subscription', 'Down', 500);
  await page.reload();
  await expect(page.getByText('Plan: Unknown')).toBeVisible();
});

test('a suspended gym is let back in', async ({ page, room, enter }) => {
  await room.answers({ 'GET /gyms/g1': { ...GOLD, status: 'Suspended' }, 'POST /admin/gyms/g1/reactivate': {} });
  await enter('/gyms/g1');
  await button(page, /Reactivate/).click();
  await room.answers({ 'GET /gyms/g1': GOLD });
  await button(dialog(page, 'Reactivate Gym'), 'Reactivate').click();
  await expect(page.getByText('Status: active')).toBeVisible();
  await expect(button(page, /Suspend/)).toBeVisible();
});

test('its name is changed; a refusal keeps the window open', async ({ page, room, enter }) => {
  await room.refuses('PUT /gyms/g1', 'This name is taken');
  await enter('/gyms/g1');
  await button(page, /^Edit/).click();
  const window = dialog(page, 'Edit Gym');
  await field(window, 'Gym Name').fill('Golden House');
  await button(window, 'Save').click();
  await expect(warning(page, 'This name is taken')).toBeVisible();
  await room.answers({ 'PUT /gyms/g1': null, 'GET /gyms/g1': { ...GOLD, name: 'Golden House' } });
  await button(window, 'Save').click();
  await expect(page.getByRole('heading', { level: 1, name: 'Golden House' })).toBeVisible();
  expect(await room.bodySent('PUT /gyms/g1')).toEqual({ name: 'Golden House' });
});

test('a gym or a list that cannot be read says so, never "nobody here"', async ({ page, room, enter }) => {
  for (const people of ['members', 'trainers', 'staff']) await room.refuses(`GET /gyms/g1/${people}`, 'Down', 500);
  await enter('/gyms/g1');
  for (const tab of ['Members', 'Trainers', 'Staff']) {
    await button(page, tab).click();
    await expect(warning(page, 'Could not load this list.')).toBeVisible();
  }
  await room.refuses('GET /gyms/g1', 'Down', 500);
  await page.reload();
  await expect(warning(page, 'Could not load this gym.')).toBeVisible();
});

test('moving it to another plan needs a reason', async ({ page, room, enter }) => {
  await room.answers({ 'PUT /admin/gyms/g1/subscription/plan': {} });
  await enter('/gyms/g1');
  await button(page, 'Subscription & Features').click();
  await button(page, 'Change Plan').click();
  const window = dialog(page, 'Change Plan');
  await expect(field(window, 'New Plan')).toHaveValue('pro');
  await field(window, 'New Plan').selectOption('starter');
  await expect(button(window, 'Change Plan')).toBeDisabled();
  await field(window, 'Reason').fill('Smaller now');
  await button(window, 'Change Plan').click();
  await expect(window).toHaveCount(0);
  expect(await room.bodySent('PUT /admin/gyms/g1/subscription/plan')).toEqual({ planId: 'starter', reason: 'Smaller now' });
});

// The switches here wrote to a list no app reads any more: the admin turned goals on and nothing happened.
test("a feature switched on the gym's own page is the switch the apps read", async ({ page, room, enter }) => {
  await room.answers({ 'PUT /admin/feature-flags/gyms/g1/overrides/communication.chat': {} });
  await enter('/gyms/g1');
  await button(page, 'Subscription & Features').click();
  await page.getByRole('switch').click();
  await button(page, 'Confirm').click();
  expect(await room.bodySent('PUT /admin/feature-flags/gyms/g1/overrides/communication.chat')).toEqual({ enabled: true, reason: null });
});

test('its people have names', async ({ page, room, enter }) => {
  await room.answers({
    'GET /gyms/g1/members': listPage([ALI]),
    'GET /gyms/g1/trainers': [OMAR],
    'GET /gyms/g1/staff': [],
  });
  await enter('/gyms/g1');
  await button(page, 'Members').click();
  await expect(row(page, 'ali@x.com')).toContainText('Ali Hassan');
  await button(page, 'Trainers').click();
  await expect(row(page, 'Strength')).toContainText('Omar Fathy');
  await button(page, 'Staff').click();
  await expect(page.getByText(/No staff members at this gym yet/)).toBeVisible();
});

test('a manager is created for the gym', async ({ page, room, enter }) => {
  await room.answers({ 'GET /gyms/g1/staff': [], 'POST /admin/gyms/g1/staff/create': { userId: 'u9', initialPassword: 'first-pass' } });
  await enter('/gyms/g1');
  await button(page, 'Staff').click();
  await button(page, /Add Staff/).click();
  const window = dialog(page, 'Add Staff to Gold House');
  for (const [label, value] of [['First Name', 'Huda'], ['Last Name', 'Samir'], ['Login Email', 'huda@x.com']]) await field(window, label).fill(value);
  await field(window, 'Staff Role').selectOption('Manager');
  await button(window, 'Create Staff').click();
  await expect(window).toHaveCount(0);
  const login = dialog(page, 'Huda Samir was added');
  for (const text of ['huda@x.com', 'first-pass']) await expect(login).toContainText(text);
  await button(login, 'Done').click();
  expect(await room.bodySent('POST /admin/gyms/g1/staff/create')).toMatchObject({ firstName: 'Huda', lastName: 'Samir', email: 'huda@x.com', staffSubRole: 'Manager' });
});

test("its limits are the ones that count now, not its plan's", async ({ page, enter }) => {
  await enter('/gyms/g1');
  await button(page, 'Subscription & Features').click();
  await expect(page.getByText('212/Unlimited')).toBeVisible();
  await expect(page.getByText('9/20')).toBeVisible();
  await expect(page.getByText(/Its features set gives it other limits than its plan/)).toBeVisible();
});

test('a gym that does not write its money down here says so, and nothing failed', async ({ page, room, enter }) => {
  await room.refuses('GET /billing/payments', 'This feature is off', 403, 'FEATURE_DISABLED:gym.finance');
  await enter('/gyms/g1');
  await button(page, 'Revenue').click();
  await expect(page.getByText('Money is switched off for this gym')).toBeVisible();
  await expect(page.getByText('Failed to load revenue data.')).toHaveCount(0);
});

test('its revenue counts completed payments only', async ({ page, room, enter }) => {
  await room.answers({ 'GET /billing/payments': listPage([PAYMENT, { ...PAYMENT, id: 'p2', receiptNumber: 'R-2', amount: 500, status: 'Voided' }].map((p) => ({ ...p, paidAt: new Date().toISOString() }))) });
  await enter('/gyms/g1');
  await button(page, 'Revenue').click();
  await expect(page.locator('div:has(> p:text-is("This Month"))')).toContainText('3,000');
  await expect(row(page, 'R-1')).toContainText('Session Package');
  expect((await room.sent('GET /billing/payments')).query.gymId).toBe('g1');
});

const openSettings = async (page: Page) => {
  await button(page, 'Settings').click();
  await expect(page.getByRole('heading', { name: 'Session Policy' })).toBeVisible();
};
const POLICY = { gymId: 'g1', cancellationWindowHours: 12, noshowThreshold: 2, noshowWindowDays: 30, noshowAction: 'FlagOnly' };
const RAMADAN = {
  id: 'r1', name: 'Ramadan 2027', startDate: '2027-02-08', endDate: '2027-03-09', isActive: true,
  daySchedules: [{ dayOfWeek: 'Friday', openTime: '20:00', closeTime: '02:00', isClosed: false }],
};
const settingsWith = (overrides: object[]) => ({
  'GET /gyms/g1/operating-hours': [], 'GET /gyms/g1/sections': [], 'GET /gyms/g1/seasonal-hours': overrides, 'GET /gyms/g1/session-policy': POLICY,
});

test('its session rules open as saved; a refused change says why', async ({ page, room, enter }) => {
  await room.answers(settingsWith([]));
  await room.refuses('PUT /gyms/g1/session-policy', "'Cancellation Window Hours' must be less than or equal to '168'.");
  await enter('/gyms/g1');
  await openSettings(page);
  await expect(field(page, 'Cancellation Window')).toHaveValue('12');
  await expect(field(page, 'Action on Threshold').getByRole('option')).toHaveText(['Flag only', 'Notify the coach', 'Suspend booking']);
  await field(page, 'Cancellation Window').fill('200');
  await field(page, 'Action on Threshold').selectOption('SuspendBooking');
  await button(page, 'Save').nth(1).click();
  await expect(warning(page, "must be less than or equal to '168'")).toBeVisible();
  expect(await room.bodySent('PUT /gyms/g1/session-policy')).toEqual({ cancellationWindowHours: 200, noshowThreshold: 2, noshowWindowDays: 30, noshowAction: 'SuspendBooking' });
});

const SPECIAL = 'PUT /gyms/g1/seasonal-hours';
const overrideName = (page: Page) => page.getByPlaceholder('e.g., Ramadan 2026');

test('special hours: the name typed by the admin is what is saved', async ({ page, room, enter }) => {
  await room.answers({ ...settingsWith([]), [SPECIAL]: null });
  await enter('/gyms/g1');
  await openSettings(page);
  await button(page, /Add override/).click();
  await overrideName(page).fill('Eid');
  await overrideName(page).blur();
  await expect.poll(async () => ((await room.bodySent(SPECIAL)) as { overrides: { name: string }[] }).overrides[0].name).toBe('Eid');
});

test('the Ramadan hours the gym set survive the admin: nothing is sent without a change, and a rename keeps them', async ({ page, room, enter }) => {
  await room.answers({ ...settingsWith([RAMADAN]), [SPECIAL]: null });
  await enter('/gyms/g1');
  await openSettings(page);
  await overrideName(page).focus();
  for (let i = 0; i < 9; i++) await page.keyboard.press('Tab');
  await overrideName(page).fill('Ramadan');
  await overrideName(page).blur();
  await expect(page.getByText('Override saved')).toBeVisible();
  const sent = await room.calls(SPECIAL);
  expect(sent.map((call) => call.body)).toEqual([{ overrides: [{ ...RAMADAN, name: 'Ramadan' }] }]);
});

test('special hours the server refuses go back to what is saved', async ({ page, room, enter }) => {
  await room.answers(settingsWith([RAMADAN]));
  await room.refuses(SPECIAL, 'End date must be on or after start date.');
  await enter('/gyms/g1');
  await openSettings(page);
  const lastDay = page.locator('input[type=date]').last();
  await lastDay.fill('2027-01-01');
  await lastDay.blur();
  await expect(warning(page, 'End date must be on or after start date.')).toBeVisible();
  await expect(lastDay).toHaveValue('2027-03-09');
});
