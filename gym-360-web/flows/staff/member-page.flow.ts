import type { Page } from '@playwright/test';
import { answerBox, box, button, dialog, field } from '../support/page';
import { expect, test } from '../support/staff';
import { ALI, GYM, OMAR, PAYMENT, TEMPLATE } from '../support/staff-data';

const SELL = 'POST /billing/packages/assign';
const ASSIGN = 'POST /billing/packages/quick-assign';
const UNLOCKS = '/training/plan-unlocks';
const SESSION = { id: 's9', trainerId: 't1', scheduledAt: '2026-12-20T18:00:00Z', memberConfirmation: 'Confirmed', packageId: 'pk1' };

test.beforeEach(async ({ room }) => {
  await room.answers({
    [`GET ${GYM}/members/m1`]: ALI,
    'GET /billing/members/m1/payments': [{ ...PAYMENT, id: 'own', amount: 1750, purpose: 'Membership' }],
    [`GET ${UNLOCKS}`]: { traineeId: 'm1', coaches: [] },
  });
});

test("the page shows this member's details", async ({ page, enter }) => {
  await enter('receptionist', '/members/m1');
  await expect(page.getByRole('heading', { level: 1, name: 'Ali Hassan' })).toBeVisible();
  const details = box(page, 'Personal Information');
  for (const text of ['01001234567', 'ali@x.com', '29001011234567']) await expect(details).toContainText(text);
  // No tab that opens on nothing.
  for (const tab of ['Payments', 'Sessions']) await expect(button(page, tab)).toBeVisible();
  await expect(button(page, 'Progress')).toHaveCount(0);
});

test("the payments tab holds this member's own payments, not the gym's", async ({ page, enter }) => {
  await enter('receptionist', '/members/m1');
  await button(page, 'Payments').click();
  await expect(box(page, 'Payment History')).toContainText('1,750');
  await expect(box(page, 'Payment History')).not.toContainText('3,000');
});

test('the sessions tab shows what is used and what is left, with the coach, and the last sessions', async ({ page, room, enter }) => {
  await room.answers({ 'GET /scheduling/sessions': { items: [SESSION] } });
  await enter('receptionist', '/members/m1');
  await button(page, 'Sessions').click();
  await expect(box(page, 'Training Packages')).toContainText('7/12 used · 5 left');
  await expect(box(page, 'Training Packages')).toContainText('Omar Fathy');
  expect((await room.sent('GET /billing/packages')).query.memberId).toBe('m1');
  await expect(box(page, 'Latest sessions').getByRole('listitem')).toHaveText(/Dec 20, 2026[\s\S]*Omar Fathy/);
  expect((await room.sent('GET /scheduling/sessions')).query.memberId).toBe('m1');
});

test('a session recorded by mistake goes back to the package once the desk wrote why', async ({ page, room, enter }) => {
  await room.answers({
    'GET /scheduling/sessions': { items: [SESSION] },
    'POST /scheduling/sessions/s9/reverse': {},
  });
  await enter('receptionist', '/members/m1');
  await button(page, 'Sessions').click();
  await button(box(page, 'Latest sessions'), 'Take back').click();
  const window = dialog(page, 'Take this session back?');
  await expect(button(window, 'Take back')).toBeDisabled();
  await field(window, 'Reason').fill('Wrong member');
  await button(window, 'Take back').click();
  expect(await room.bodySent('POST /scheduling/sessions/s9/reverse')).toEqual({ reason: 'Wrong member' });
  await expect(page.getByText('Session reversed and returned to the package.')).toBeVisible();
});

/** Opens "Sell sessions" on Ali's page. */
async function saleWindow(page: Page) {
  await button(page, /Sell sessions/).click();
  return dialog(page, 'Sell sessions');
}

test("the desk sells one of the gym's packages: its sessions and its price are already there", async ({ page, room, enter }) => {
  await room.answers({ [SELL]: 'pk9' });
  await enter('receptionist', '/members/m1');
  const window = await saleWindow(page);
  await expect(field(window, 'Trainer').getByRole('option')).toHaveText(['Select a trainer…', 'Omar Fathy — Strength']);
  await expect(field(window, 'Package').getByRole('option')).toHaveText([/12 sessions — 12 sessions, .*3,000/, 'Another number of sessions', 'Free trial']);
  await expect(field(window, 'Package')).toHaveValue('tpl1');
  await expect(field(window, 'Total price')).toHaveCount(0);
  await button(window, 'Sell').click();
  await expect(window.getByRole('alert')).toContainText('Pick a trainer first.');
  await field(window, 'Trainer').selectOption('t1');
  await field(window, 'Payment method').selectOption('Card');
  await button(window, 'Sell').click();
  await expect(page.getByText('Sold: 12 sessions.')).toBeVisible();
  expect(await room.bodySent(SELL)).toEqual({ gymId: 'gym-1', trainerId: 't1', memberId: 'm1', templateId: 'tpl1', paymentMethod: 'Card' });
});

test('what the member asked for in the app is picked already, with their coach', async ({ page, room, enter }) => {
  const summer = { ...TEMPLATE, id: 'tpl2', name: 'Summer', sessionCount: 24, totalPrice: 5000 };
  await room.answers({
    'GET /billing/package-templates': [TEMPLATE, summer],
    'GET /billing/package-interest': [{
      id: 'l1', memberId: 'm1', memberName: 'Ali Hassan', memberPhone: '01001234567', trainerId: 't1', trainerName: 'Omar Fathy', source: 'TrialRecap',
      recommendedSessions: 12, requestedSessions: 24, requestedPackageName: 'Summer', requestedTemplateId: 'tpl2', state: 'pending', createdAt: '2026-12-20T10:00:00Z',
    }],
  });
  await enter('receptionist', '/members/m1');
  const window = await saleWindow(page);
  await expect(field(window, 'Package')).toHaveValue('tpl2');
  await expect(field(window, 'Trainer')).toHaveValue('t1');
  await expect(window).toContainText('Asked for: Summer');
});

test('any other number of sessions is sold with its own price', async ({ page, room, enter }) => {
  await room.answers({ [ASSIGN]: 'pk9' });
  await enter('receptionist', '/members/m1');
  const window = await saleWindow(page);
  await field(window, 'Trainer').selectOption('t1');
  await field(window, 'Package').selectOption({ label: 'Another number of sessions' });
  await field(window, /^Sessions$/).fill('10');
  await field(window, 'Total price').fill('3600');
  await field(window, 'Payment method').selectOption({ label: 'Mobile Wallet / InstaPay' });
  await button(window, 'Sell').click();
  await expect(page.getByText('Sold: 10 sessions.')).toBeVisible();
  expect(await room.bodySent(ASSIGN)).toEqual({ gymId: 'gym-1', trainerId: 't1', memberId: 'm1', sessionCount: 10, totalPrice: 3600, paymentMethod: 'Online', assignedBy: 'desk-1' });
});

test('sessions sold before the member paid are said to the server as not paid yet', async ({ page, room, enter }) => {
  await room.answers({ [SELL]: 'pk9' });
  await enter('receptionist', '/members/m1');
  const window = await saleWindow(page);
  await field(window, 'Trainer').selectOption('t1');
  await field(window, 'Payment method').selectOption({ label: 'Not paid yet' });
  await button(window, 'Sell').click();
  const body = await room.bodySent(SELL);
  expect(body).toMatchObject({ templateId: 'tpl1', notPaidYet: true });
  expect(body).not.toHaveProperty('paymentMethod');
});

test('a price below zero is stopped; without a price the sessions are free, after a question', async ({ page, room, enter }) => {
  await room.answers({ [ASSIGN]: 'pk9', [`GET ${GYM}/trainers`]: [OMAR, { ...OMAR, trainerId: 't3', firstName: 'Hany', status: 'Suspended' }] });
  await enter('receptionist', '/members/m1');
  const window = await saleWindow(page);
  await expect(field(window, 'Trainer').getByRole('option', { name: /Hany/ })).toHaveCount(0);
  await field(window, 'Trainer').selectOption('t1');
  await field(window, 'Package').selectOption({ label: 'Another number of sessions' });
  await field(window, /^Sessions$/).fill('4');
  await field(window, 'Total price').fill('-100');
  await button(window, 'Sell').click();
  await expect(window.getByRole('alert')).toContainText('Price must be a non-negative number.');
  expect(await room.calls(ASSIGN)).toEqual([]);
  await field(window, 'Total price').fill('');
  await expect(field(window, 'Payment method')).toHaveCount(0);
  const asked = answerBox(page);
  await button(window, 'Sell').click();
  await expect(window).toHaveCount(0);
  expect(asked[0]).toContain('will be free');
  expect(await room.bodySent(ASSIGN)).toEqual({ gymId: 'gym-1', trainerId: 't1', memberId: 'm1', sessionCount: 4, assignedBy: 'desk-1' });
});

test('a free trial takes no money', async ({ page, room, enter }) => {
  await room.answers({ [ASSIGN]: 'pk9' });
  await enter('receptionist', '/members/m1');
  const window = await saleWindow(page);
  await field(window, 'Trainer').selectOption('t1');
  await field(window, 'Package').selectOption({ label: 'Free trial' });
  await expect(field(window, 'Total price')).toHaveCount(0);
  await field(window, /^Sessions$/).fill('2');
  await button(window, 'Give the trial').click();
  await expect(page.getByText('Free trial given: 2 sessions.')).toBeVisible();
  const body = await room.bodySent(ASSIGN);
  expect(body).toMatchObject({ sessionCount: 2, isTrial: true });
  expect(body).not.toHaveProperty('totalPrice');
});

test('a second free trial is refused with the reason, and the window stays open', async ({ page, room, enter }) => {
  await room.refuses(ASSIGN, 'This trainee already had a free trial.', 409, 'Billing.Trial.AlreadyExists');
  await enter('receptionist', '/members/m1');
  const window = await saleWindow(page);
  await field(window, 'Trainer').selectOption('t1');
  await field(window, 'Package').selectOption({ label: 'Free trial' });
  await button(window, 'Give the trial').click();
  await expect(window.getByRole('alert')).toContainText('This trainee already had a free trial.');
});

test('editing saves the new phone; a refusal keeps what was typed', async ({ page, room, enter }) => {
  await room.refuses(`PATCH ${GYM}/members/m1`, 'Phone is used by another member', 409);
  await enter('receptionist', '/members/m1');
  await button(page, /Edit/).click();
  const window = dialog(page, 'Edit Profile');
  // The server changes the name and the phone only: nothing else is offered.
  await expect(window.locator('input')).toHaveCount(3);
  await expect(field(window, 'First name')).toHaveValue('Ali');
  await expect(field(window, 'Last name')).toHaveValue('Hassan');
  await field(window, 'Phone').fill('01234567890');
  await button(window, 'Save Changes').click();
  await expect(page.getByText('Phone is used by another member')).toBeVisible();
  await expect(field(window, 'Phone')).toHaveValue('01234567890');
  await room.answers({ [`PATCH ${GYM}/members/m1`]: {} });
  await button(window, 'Save Changes').click();
  await expect(page.getByText('Member updated.')).toBeVisible();
  expect(await room.bodySent(`PATCH ${GYM}/members/m1`)).toEqual({ firstName: 'Ali', lastName: 'Hassan', phone: '01234567890' });
});

test('an emptied name is not said to be saved', async ({ page, room, enter }) => {
  await enter('receptionist', '/members/m1');
  await button(page, /Edit/).click();
  const window = dialog(page, 'Edit Profile');
  await field(window, 'First name').fill(' ');
  await button(window, 'Save Changes').click();
  await expect(page.getByText('Name and phone are required.')).toBeVisible();
  expect(await room.calls(`PATCH ${GYM}/members/m1`)).toEqual([]);
});

const NEW_PASSWORD = 'POST /identity/users/m1/first-password';

test('a member whose password was lost gets a new one, after a warning', async ({ page, room, enter }) => {
  await room.answers({ [NEW_PASSWORD]: { userId: 'm1', email: 'ali@x.com', initialPassword: 'new-pass' } });
  await enter('receptionist', '/members/m1');
  await button(page, 'New password').click();
  const window = dialog(page, 'New password for Ali Hassan');
  await expect(window).toContainText('Their old password stops working');
  expect(await room.calls(NEW_PASSWORD)).toEqual([]);
  await button(window, 'Make a password').click();
  await expect(window).toHaveCount(0);
  for (const text of ['ali@x.com', 'new-pass']) await expect(page.getByText(text, { exact: true }).last()).toBeVisible();
  expect(await room.bodySent(NEW_PASSWORD)).toEqual({});
});

test('a member from an old list with no email is given one first', async ({ page, room, enter }) => {
  await room.answers({
    [`GET ${GYM}/members/m1`]: { ...ALI, email: 'imported-101-abc@gymapp.local' },
    [NEW_PASSWORD]: { userId: 'm1', email: 'ali.new@x.com', initialPassword: 'new-pass' },
  });
  await enter('receptionist', '/members/m1');
  await button(page, 'New password').click();
  const window = dialog(page, 'New password for Ali Hassan');
  await button(window, 'Make a password').click();
  await expect(window).toContainText('A valid email is required');
  await field(window, 'Email').fill('ali.new@x.com');
  await button(window, 'Make a password').click();
  await expect(page.getByText('new-pass', { exact: true })).toBeVisible();
  expect(await room.bodySent(NEW_PASSWORD)).toEqual({ email: 'ali.new@x.com' });
});

test('only the owner can remove a member, after a warning', async ({ page, room, enter }) => {
  await room.answers({ [`DELETE ${GYM}/members/m1`]: {} });
  await enter('owner', '/members/m1');
  await button(page, /Remove/).click();
  await expect(dialog(page, 'Remove Member')).toContainText('Remove Ali Hassan from this gym?');
  await expect(dialog(page, 'Remove Member')).toContainText('5 sessions are still left.');
  await expect(dialog(page, 'Remove Member')).toContainText('1,000');
  expect(await room.calls(`DELETE ${GYM}/members/m1`)).toEqual([]);
  await button(dialog(page, 'Remove Member'), 'Remove').click();
  await expect(page).toHaveURL(/\/members$/);
  await room.sent(`DELETE ${GYM}/members/m1`);
});

test('the desk has no remove button', async ({ page, enter }) => {
  await enter('receptionist', '/members/m1');
  await expect(button(page, /Edit/)).toBeVisible();
  await expect(button(page, /Remove/)).toHaveCount(0);
});

const COACH = { trainerId: 't1', trainerName: 'Omar Fathy', unlocked: false, length: 'OneWeek', changedAt: null, limitedPlan: null };

test("the desk opens a 30-day program for a member's coach", async ({ page, room, enter }) => {
  await room.answers({ [`GET ${UNLOCKS}`]: { traineeId: 'm1', coaches: [COACH] }, [`PUT ${UNLOCKS}`]: { ...COACH, unlocked: true, length: 'ThirtyDays' } });
  await enter('receptionist', '/members/m1');
  const programs = page.getByTestId('monthly-programs-card');
  await expect(programs).toContainText('No plan right now');
  await programs.getByRole('button').nth(1).click();
  expect(await room.bodySent(`PUT ${UNLOCKS}`)).toEqual({ trainerId: 't1', traineeId: 'm1', unlocked: true, length: 'ThirtyDays' });
});

test('a program opened by mistake is locked again; one that could not be saved says so', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${UNLOCKS}`]: { traineeId: 'm1', coaches: [{ ...COACH, unlocked: true }] } });
  await room.refuses(`PUT ${UNLOCKS}`, 'Not now', 500);
  await enter('receptionist', '/members/m1');
  const lock = page.getByTestId('monthly-programs-card').getByRole('button', { name: 'Lock' });
  await lock.click();
  await expect(page.getByText('Could not save. Try again.')).toBeVisible();
  await room.answers({ [`PUT ${UNLOCKS}`]: COACH });
  await lock.click();
  await expect(page.getByText('Program locked.')).toBeVisible();
  expect(await room.bodySent(`PUT ${UNLOCKS}`)).toMatchObject({ trainerId: 't1', traineeId: 'm1', unlocked: false });
});

test('a member who does not exist says so', async ({ page, room, enter }) => {
  await room.refuses(`GET ${GYM}/members/zz`, 'Member not found', 404);
  await room.answers({ 'GET /billing/members/zz/payments': [] });
  await enter('receptionist', '/members/zz');
  await expect(page.getByRole('heading', { name: 'Member Not Found' })).toBeVisible();
});
