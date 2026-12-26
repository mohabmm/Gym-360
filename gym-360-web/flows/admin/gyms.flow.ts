import type { Page } from '@playwright/test';
import { expect, test } from '../support/admin';
import { goldHousePage, NEW_GYM, OWNER } from '../support/admin-data';
import { button, dialog, field, row } from '../support/page';

test('gyms can be filtered by state and city, and found by name', async ({ page, enter }) => {
  await enter('/gyms');
  await expect(page.getByText('2 gyms across Egypt')).toBeVisible();
  await expect(row(page, 'Gold House')).toContainText('212');
  await page.locator('main select').first().selectOption('suspended');
  await expect(row(page, 'Silver House')).toBeVisible();
  await expect(row(page, 'Gold House')).toHaveCount(0);
  await page.locator('main select').first().selectOption('all');
  await page.locator('main select').nth(1).selectOption('Cairo');
  await expect(row(page, 'Silver House')).toHaveCount(0);
});

test('a gym is added for an existing owner; a refusal is shown in the form', async ({ page, room, enter }) => {
  await room.refuses('POST /gyms', 'This owner has reached their gym limit');
  await enter('/gyms');
  await button(page, /Add Gym/).click();
  const window = dialog(page, 'Add Gym');
  await field(window, 'Gym Name').fill('New House');
  await field(window, 'City').fill('Mansoura');
  await expect(button(window, 'Create Gym')).toBeDisabled();
  await field(window, 'Owner').selectOption(OWNER.id);
  await button(window, 'Create Gym').click();
  await expect(window).toContainText('This owner has reached their gym limit');
  await room.answers({ 'POST /gyms': 'g9' });
  await button(window, 'Create Gym').click();
  await expect(window).toHaveCount(0);
  expect(await room.bodySent('POST /gyms')).toMatchObject({ ownerId: 'u1', name: 'New House', address: { city: 'Mansoura' }, contact: { email: 'samy@x.com' } });
});

test.describe('one gym', () => {
  test.beforeEach(async ({ room }) => { await room.answers(goldHousePage()); });

  test('shows its owner, its real plan and its payment state', async ({ page, enter }) => {
    await enter('/gyms/g1');
    await expect(page.getByText('Cairo | Code: GOLD | Owner: Samy Adel')).toBeVisible();
    await expect(page.getByText('Plan: Pro')).toBeVisible();
    await expect(page.getByText('Payment: overdue')).toBeVisible();
  });

  test('suspending needs a reason; a refusal can be read over the window', async ({ page, room, enter }) => {
    await room.refuses('POST /admin/gyms/g1/suspend', 'This gym paid an hour ago');
    await enter('/gyms/g1');
    await button(page, /Suspend/).click();
    const window = dialog(page, 'Suspend Gym');
    await expect(button(window, 'Suspend')).toBeDisabled();
    await window.getByRole('textbox').fill('Not paid for 45 days');
    await button(window, 'Suspend').click();
    await expect(page.getByRole('alert').filter({ hasText: 'This gym paid an hour ago' })).toBeVisible();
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

  test('its people have names', async ({ page, room, enter }) => {
    await room.answers({
      'GET /gyms/g1/members': { items: [{ memberId: 'm1', firstName: 'Ali', lastName: 'Hassan', email: 'ali@x.com', status: 'Active', joinedAt: '2026-12-01T10:00:00Z' }] },
      'GET /gyms/g1/trainers': { items: [{ trainerId: 't1', firstName: 'Omar', lastName: 'Fathy', specializations: ['Strength'], status: 'Approved', activeMemberCount: 9, rating: 4.5 }] },
      'GET /gyms/g1/staff': { items: [] },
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
    await room.answers({ 'GET /gyms/g1/staff': { items: [] }, 'POST /admin/gyms/g1/staff/create': { userId: 'u9' } });
    await enter('/gyms/g1');
    await button(page, 'Staff').click();
    await button(page, /Add Staff/).click();
    const window = dialog(page, 'Add Staff to Gold House');
    for (const [label, value] of [['First Name', 'Huda'], ['Last Name', 'Samir'], ['Login Email', 'huda@x.com'], ['Password', 'pass-word-1']]) await field(window, label).fill(value);
    await field(window, 'Staff Role').selectOption('Manager');
    await button(window, 'Create Staff').click();
    await expect(window).toHaveCount(0);
    expect(await room.bodySent('POST /admin/gyms/g1/staff/create')).toMatchObject({ firstName: 'Huda', lastName: 'Samir', email: 'huda@x.com', staffSubRole: 'Manager' });
  });

  test('its revenue counts completed payments only', async ({ page, room, enter }) => {
    const paid = { id: 'p1', memberId: 'm1', memberName: 'Ali Hassan', amount: 3000, currency: 'EGP', paymentMethod: 'Cash', purpose: 'SessionPackage', status: 'Completed', receiptNumber: 'R-1', paidAt: new Date().toISOString(), createdAt: new Date().toISOString() };
    await room.answers({ 'GET /billing/payments': { items: [paid, { ...paid, id: 'p2', receiptNumber: 'R-2', amount: 500, status: 'Voided' }] } });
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
  const settingsOf = (policy: object) => ({
    'GET /gyms/g1/operating-hours': [], 'GET /gyms/g1/sections': [], 'GET /gyms/g1/seasonal-hours': [], 'GET /gyms/g1/session-policy': policy,
  });

  test('its session rules open as saved; a refused change says why', async ({ page, room, enter }) => {
    await room.answers(settingsOf({ cancellationWindowHours: 12, noshowThreshold: 2, noshowWindowDays: 30, noshowAction: 'FlagOnly' }));
    await room.refuses('PUT /gyms/g1/session-policy', 'Only the owner can deduct sessions');
    await enter('/gyms/g1');
    await openSettings(page);
    await expect(field(page, 'Cancellation Window')).toHaveValue('12');
    await field(page, 'Action on Threshold').selectOption('DeductSession');
    await button(page, 'Save').nth(1).click();
    await expect(page.getByRole('alert').filter({ hasText: 'Only the owner can deduct sessions' })).toBeVisible();
    expect(await room.bodySent('PUT /gyms/g1/session-policy')).toEqual({ cancellationWindowHours: 12, noshowThreshold: 2, noshowWindowDays: 30, noshowAction: 'DeductSession' });
  });

  test('special hours: the name typed by the admin is what is saved', async ({ page, room, enter }) => {
    await room.answers({ ...settingsOf({ cancellationWindowHours: 12, noshowThreshold: 2, noshowWindowDays: 30, noshowAction: 'FlagOnly' }), 'PUT /gyms/g1/seasonal-hours': {} });
    await enter('/gyms/g1');
    await openSettings(page);
    await button(page, /Add override/).click();
    await page.getByPlaceholder('e.g., Ramadan 2026').fill('Eid');
    await page.getByPlaceholder('e.g., Ramadan 2026').blur();
    await expect.poll(async () => ((await room.bodySent('PUT /gyms/g1/seasonal-hours')) as { overrides: { name: string }[] }).overrides[0].name).toBe('Eid');
  });
});

const approve = async (page: Page) => {
  await button(page, /Approve/).click();
  await field(dialog(page, 'Approve Bronze House'), 'Assign Plan').selectOption('starter');
  await button(dialog(page, 'Approve Bronze House'), 'Approve & Create').click();
};

test('a new gym is approved and put on the chosen plan', async ({ page, room, enter }) => {
  await room.answers({ 'POST /admin/gyms/g3/approve': {}, 'PUT /admin/gyms/g3/subscription/plan': {} });
  await enter('/gyms/onboarding');
  await expect(page.getByText('1 pending approval requests')).toBeVisible();
  await expect(page.locator('main')).toContainText('Tarek Aly');
  await approve(page);
  await expect(dialog(page, 'Approve Bronze House')).toHaveCount(0);
  await room.sent('POST /admin/gyms/g3/approve');
  expect(await room.bodySent('PUT /admin/gyms/g3/subscription/plan')).toEqual({ planId: 'starter', reason: 'Onboarding approval' });
});

test('a gym someone else already approved is not approved twice', async ({ page, room, enter }) => {
  await room.refuses('POST /admin/gyms/g3/approve', 'Not pending', 409, 'Gyms.NotPendingApproval');
  await enter('/gyms/onboarding');
  await approve(page);
  await expect(page.getByText(/"Bronze House" is no longer pending/)).toBeVisible();
  expect(await room.calls('PUT /admin/gyms/g3/subscription/plan')).toEqual([]);
});

test('rejecting a gym needs a reason, which is sent', async ({ page, room, enter }) => {
  await room.answers({ 'POST /admin/gyms/g3/reject': {}, 'GET /gyms/pending': [NEW_GYM] });
  await enter('/gyms/onboarding');
  await button(page, /Reject/).click();
  const window = dialog(page, 'Reject Bronze House');
  await expect(button(window, 'Reject Application')).toBeDisabled();
  await window.getByRole('textbox').fill('No commercial register');
  await button(window, 'Reject Application').click();
  await expect(window).toHaveCount(0);
  expect(await room.bodySent('POST /admin/gyms/g3/reject')).toEqual({ reason: 'No commercial register' });
});
