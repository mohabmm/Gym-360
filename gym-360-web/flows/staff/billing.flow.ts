import type { Page } from '@playwright/test';
import { answerBox, button, card, dialog, field, row } from '../support/page';
import { expect, test } from '../support/staff';
import { page as listPage } from '../support/pages';
import { PACKAGE, PAYMENT, TEMPLATE } from '../support/staff-data';

const PAY = 'POST /billing/payments';
const SELL = 'POST /billing/packages/assign';
const PLAN_1 = 'PUT /billing/plans/plan1';
const TPL_1 = 'PUT /billing/package-templates/tpl1';

test("the page shows this month's money and every payment", async ({ page, room, enter }) => {
  await room.answers({ 'GET /billing/revenue': { totalRevenue: 12500, currency: 'EGP' }, 'GET /billing/payments': listPage([PAYMENT, { ...PAYMENT, id: 'pay2', memberName: 'Mona Adel', status: 'Voided' }]) });
  await enter('manager', '/billing');
  await expect(card(page, 'Total Revenue (This Month)')).toContainText('12,500');
  await expect(card(page, 'Completed Payments')).toContainText('1');
  await expect(card(page, 'Voided Payments')).toContainText('1');
  await expect(row(page, 'Ali Hassan')).toContainText('session package');
  await expect(row(page, 'Ali Hassan')).toContainText('3,000');
  await expect(row(page, 'Mona Adel').getByRole('button')).toHaveCount(0);
});

test("the desk sees each payment, and not what the gym earns", async ({ page, room, enter }) => {
  await enter('receptionist', '/billing');
  await expect(row(page, 'Ali Hassan')).toContainText('3,000');
  await expect(card(page, 'Total Revenue (This Month)')).toHaveCount(0);
  expect(await room.calls('GET /billing/revenue')).toEqual([]);
});

/** Opens "Record Payment" and fills who pays and how much. */
async function paymentOf(page: Page, memberId: string, amount: string) {
  await button(page, /Record Payment/).click();
  const window = dialog(page, 'Record Payment');
  await field(window, 'Member').selectOption(memberId);
  await field(window, 'Amount').fill(amount);
  return window;
}

test('a payment is recorded for the member the desk picked', async ({ page, room, enter }) => {
  await room.answers({ [PAY]: 'pay9' });
  await enter('receptionist', '/billing');
  const window = await paymentOf(page, 'm1', '800');
  await field(window, 'Payment Method').selectOption('BankTransfer');
  await button(window, 'Record Payment').click();
  await expect(page.getByText(/Payment of .*800 recorded for Ali Hassan\./)).toBeVisible();
  expect(await room.bodySent(PAY)).toEqual({ paymentId: expect.any(String), gymId: 'gym-1', memberId: 'm1', amount: 800, paymentMethod: 'BankTransfer', purpose: 'Membership', recordedBy: 'desk-1' });
});

test('money for a package is recorded on the package the desk picked', async ({ page, room, enter }) => {
  await room.answers({ [PAY]: 'pay9' });
  await enter('receptionist', '/billing');
  const window = await paymentOf(page, 'm1', '900');
  await field(window, 'Payment Type').selectOption('SessionPackage');
  await button(window, 'Record Payment').click();
  await expect(page.getByText('Select the package this payment is for.')).toBeVisible();
  await field(window, 'For package').selectOption({ index: 1 });
  await button(window, 'Record Payment').click();
  await expect(page.getByText(/Payment of .*900 recorded for Ali Hassan\./)).toBeVisible();
  expect(await room.bodySent(PAY)).toMatchObject({ purpose: 'SessionPackage', referenceId: expect.any(String), amount: 900 });
});

/** Opens "Record Payment" for a package Ali has, with the money typed. */
async function packagePaymentOf(page: Page, amount: string) {
  const window = await paymentOf(page, 'm1', amount);
  await field(window, 'Payment Type').selectOption('SessionPackage');
  return window;
}

test('more money than the package has left to pay is asked about once, then recorded', async ({ page, room, enter }) => {
  await room.answers({ [PAY]: 'pay9', 'GET /billing/packages': [{ ...PACKAGE, paidAmount: 1000, moneyState: 'PartPaid' }] });
  await enter('receptionist', '/billing');
  const window = await packagePaymentOf(page, '3000');
  await expect(field(window, 'For package').getByRole('option').nth(1)).toContainText(/Paid .*1,000.* of .*3,000/);
  await field(window, 'For package').selectOption({ index: 1 });
  await button(window, 'Record Payment').click();
  await expect(window.getByRole('alert')).toContainText('2,000');
  expect(await room.calls(PAY)).toEqual([]);
  await button(window, 'Record it anyway').click();
  expect(await room.bodySent(PAY)).toMatchObject({ referenceId: 'pk1', amount: 3000 });
});

test("the member's packages did not load: nothing is recorded, and the desk can try again", async ({ page, room, enter }) => {
  await room.refuses('GET /billing/packages', 'Away', 400);
  await enter('receptionist', '/billing');
  const window = await packagePaymentOf(page, '3000');
  await expect(window.getByRole('alert')).toContainText('Could not load');
  await button(window, 'Record Payment').click();
  expect(await room.calls(PAY)).toEqual([]);
  await room.answers({ 'GET /billing/packages': [PACKAGE] });
  await button(window, 'Try again').click();
  await expect(field(window, 'For package')).toBeVisible();
});

test('the packages list can show only who still owes', async ({ page, room, enter }) => {
  await room.answers({ 'GET /billing/packages': [{ ...PACKAGE, paidAmount: 0, moneyState: 'NotPaid' }] });
  await enter('receptionist', '/billing');
  await button(page, 'Packages').click();
  await expect(row(page, 'Ali Hassan')).toContainText('Not paid yet');
  await page.getByLabel('Only who still owes').check();
  await expect(page.getByRole('heading', { name: 'Still to pay (1)' })).toBeVisible();
  expect((await room.calls('GET /billing/packages')).at(-1)?.query).toMatchObject({ owes: 'true' });
});

test('a double click on "Record Payment" takes the money once', async ({ page, room, enter }) => {
  await room.answers({ [PAY]: 'pay9' });
  await enter('receptionist', '/billing');
  const window = await paymentOf(page, 'm1', '800');
  await button(window, 'Record Payment').dblclick();
  await expect(window).toHaveCount(0);
  expect(await room.calls(PAY)).toHaveLength(1);
});

test('a refused payment says why and keeps what was typed; the next one starts empty', async ({ page, room, enter }) => {
  await room.refuses(PAY, 'This member left the gym');
  await enter('receptionist', '/billing');
  const window = await paymentOf(page, 'm2', '450');
  await field(window, 'Payment Type').selectOption('Product');
  await button(window, 'Record Payment').click();
  await expect(page.getByText('This member left the gym')).toBeVisible();
  await expect(field(window, 'Amount')).toHaveValue('450');
  await room.answers({ [PAY]: 'pay9' });
  await button(window, 'Record Payment').click();
  await expect(page.getByText(/recorded for Mona Adel/)).toBeVisible();
  expect(await room.bodySent(PAY)).toMatchObject({ memberId: 'm2', amount: 450, purpose: 'Product' });
  await button(page, /Record Payment/).click();
  await expect(field(window, 'Amount')).toHaveValue('');
  await expect(field(window, 'Member')).toHaveValue('');
});

test('no member or no amount: nothing is recorded', async ({ page, room, enter }) => {
  await enter('receptionist', '/billing');
  await button(page, /Record Payment/).click();
  const window = dialog(page, 'Record Payment');
  await button(window, 'Record Payment').click();
  await expect(page.getByText('Select a member.')).toBeVisible();
  await field(window, 'Member').selectOption('m1');
  await field(window, 'Amount').fill('-5');
  await button(window, 'Record Payment').click();
  await expect(page.getByText('Enter a valid amount.')).toBeVisible();
  expect(await room.calls(PAY)).toEqual([]);
});

test('voiding a payment needs a reason', async ({ page, room, enter }) => {
  await room.answers({ 'POST /billing/payments/pay1/void': {} });
  await enter('receptionist', '/billing');
  answerBox(page, '   ');
  await button(page, /Void/).click();
  expect(await room.calls('POST /billing/payments/pay1/void')).toEqual([]);
  const asked = answerBox(page, 'Paid twice');
  await button(page, /Void/).click();
  await expect(page.getByText('Payment voided.')).toBeVisible();
  expect(asked[0]).toMatch(/3,000 for Ali Hassan/);
  expect(await room.bodySent('POST /billing/payments/pay1/void')).toEqual({ reason: 'Paid twice' });
});

test('a payment the server refuses is not shown as voided', async ({ page, room, enter }) => {
  await room.refuses('POST /billing/payments/pay1/void', 'Only the owner can void after 24 hours', 403);
  await enter('receptionist', '/billing');
  answerBox(page, 'Mistake');
  await button(page, /Void/).click();
  await expect(page.getByText(/Only the owner can void after 24 hours|permission/)).toBeVisible();
  await expect(page.getByText('Payment voided.')).toHaveCount(0);
});

test('a package is sold with the member, the coach and the template', async ({ page, room, enter }) => {
  await room.answers({ [SELL]: 'pk9' });
  await enter('receptionist', '/billing');
  await button(page, 'Packages').click();
  await expect(row(page, 'Ali Hassan')).toContainText('12 sessions');
  await expect(row(page, 'Ali Hassan')).toContainText('5 left of 12');
  await button(page, /Assign to member/).click();
  const window = dialog(page, 'Assign Package to Member');
  await button(window, 'Assign').click();
  await expect(page.getByText('Select a member, a trainer and a template.')).toBeVisible();
  await field(window, 'Member').selectOption('m1');
  await field(window, 'Trainer').selectOption('t1');
  await field(window, 'Template').selectOption('tpl1');
  await field(window, 'Paid by').selectOption('Card');
  await button(window, 'Assign').click();
  await expect(page.getByText('Package assigned.')).toBeVisible();
  expect(await room.bodySent(SELL)).toEqual({ gymId: 'gym-1', memberId: 'm1', trainerId: 't1', templateId: 'tpl1', paymentMethod: 'Card' });
});

test('a refused sale says why and keeps what was picked', async ({ page, room, enter }) => {
  await room.refuses(SELL, 'This member already has an open package with this coach.');
  await enter('receptionist', '/billing');
  await button(page, 'Packages').click();
  await button(page, /Assign to member/).click();
  const window = dialog(page, 'Assign Package to Member');
  for (const [label, value] of [['Member', 'm1'], ['Trainer', 't1'], ['Template', 'tpl1']]) await field(window, label).selectOption(value);
  await button(window, 'Assign').click();
  await expect(page.getByText('This member already has an open package with this coach.')).toBeVisible();
  await expect(field(window, 'Template')).toHaveValue('tpl1');
  await expect(page.getByText('Package assigned.')).toHaveCount(0);
});

test('in Arabic the desk reads how many sessions are left, not a bare 5/12', async ({ page, enter }) => {
  await enter('receptionist', '/billing', { lang: 'ar' });
  await button(page, 'Packages').click();
  await expect(row(page, 'Ali Hassan')).toContainText('باقي 5 من 12');
});

test('only approved coaches and packages on sale are offered', async ({ page, room, enter }) => {
  await room.answers({ 'GET /billing/package-templates': [TEMPLATE, { ...TEMPLATE, id: 'old', name: 'Old offer', isActive: false }] });
  await enter('receptionist', '/billing');
  await button(page, 'Packages').click();
  await button(page, /Assign to member/).click();
  const window = dialog(page, 'Assign Package to Member');
  await expect(field(window, 'Trainer').getByRole('option')).toHaveText(['Select trainer...', 'Omar Fathy']);
  await expect(field(window, 'Template').getByRole('option')).toHaveCount(2);
});

test('a new package: sessions, price per session and how long it is valid', async ({ page, room, enter }) => {
  await room.answers({ 'POST /billing/package-templates': 'tpl2' });
  await enter('manager', '/billing');
  await button(page, 'Packages').click();
  await button(page, /New Template/).click();
  const window = dialog(page, 'New Template');
  for (const [label, value] of [['Name', '8 sessions'], ['Sessions', '8'], ['Price/session', '300'], ['Valid (days)', '45']]) await field(window, label).fill(value);
  await expect(window).toContainText('2,400');
  await button(window, 'Save').click();
  await expect(page.getByText('Template created.')).toBeVisible();
  expect(await room.bodySent('POST /billing/package-templates')).toMatchObject({ name: '8 sessions', sessionCount: 8, pricePerSession: 300, validityDays: 45 });
});

test('a package is hidden from members after a question', async ({ page, room, enter }) => {
  await room.answers({ [TPL_1]: {} });
  await enter('manager', '/billing');
  await button(page, 'Packages').click();
  const asked = answerBox(page);
  await button(page, /Deactivate/).click();
  await expect(page.getByText('Template deactivated.')).toBeVisible();
  expect(asked[0]).toContain('Active member packages keep working');
  expect(await room.bodySent(TPL_1)).toEqual({ isActive: false });
});

test('a membership plan: a new price is saved, and an empty name is not', async ({ page, room, enter }) => {
  await room.answers({ [PLAN_1]: {} });
  await enter('manager', '/billing');
  await button(page, 'Plans').click();
  await expect(page.getByText('for 30 days')).toBeVisible();
  await expect(page.getByText(/active members/)).toHaveCount(0);
  await button(page, /Edit/).click();
  const window = dialog(page, 'Edit Plan');
  await field(window, 'Name').fill(' ');
  await button(window, 'Save').click();
  await expect(page.getByText('Plan name required.')).toBeVisible();
  await field(window, 'Name').fill('Monthly');
  await field(window, 'Price').fill('950');
  await button(window, 'Save').click();
  await expect(page.getByText('Plan updated.')).toBeVisible();
  expect(await room.bodySent(PLAN_1)).toMatchObject({ name: 'Monthly', price: 950, durationDays: 30, isActive: true });
});
