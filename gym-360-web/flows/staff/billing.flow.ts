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
  await expect(row(page, 'Ali Hassan')).toContainText('Session Package');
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
  expect((await room.calls('GET /billing/packages')).at(-1)?.query).toMatchObject({ owes: 'true', withLeft: 'true' });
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

/** Opens the sale window on the packages page. */
async function saleOn(page: Page) {
  await button(page, /Sell a package/).click();
  return dialog(page, 'Sell a package');
}

/** The member is found by typing; the coach and the package are picked from their lists. */
async function pickSale(window: ReturnType<typeof dialog>) {
  await field(window, 'Member').fill('0100');
  await expect(window.getByRole('option', { name: /Mona Adel/ })).toHaveCount(0);
  await window.getByRole('option', { name: /Ali Hassan.*01001234567/ }).click();
  for (const [label, value] of [['Coach', 't1'], ['Package', 'tpl1']]) await field(window, label).selectOption(value);
}

test('a package is sold with the member, the coach and the package', async ({ page, room, enter }) => {
  await room.answers({ [SELL]: 'pk9' });
  await enter('receptionist', '/packages');
  await expect(row(page, 'Ali Hassan')).toContainText('12 sessions');
  await expect(row(page, 'Ali Hassan')).toContainText('5 left of 12');
  const window = await saleOn(page);
  await button(window, 'Sell a package').click();
  await expect(window.getByRole('alert')).toContainText('Pick the member, the coach and the package.');
  await pickSale(window);
  await field(window, 'Paid by').selectOption('Card');
  await button(window, 'Sell a package').click();
  await expect(page.getByText('Package sold.')).toBeVisible();
  expect(await room.bodySent(SELL)).toEqual({ gymId: 'gym-1', memberId: 'm1', trainerId: 't1', templateId: 'tpl1', paymentMethod: 'Card' });
});

test('a part of the price can be received with the sale, never more than the price', async ({ page, room, enter }) => {
  await room.answers({ [SELL]: 'pk9' });
  await enter('receptionist', '/packages');
  const window = await saleOn(page);
  await pickSale(window);
  await field(window, 'Received now').fill('4000');
  await button(window, 'Sell a package').click();
  await expect(window.getByRole('alert')).toContainText('not more than the price');
  await field(window, 'Received now').fill('1000');
  await button(window, 'Sell a package').click();
  expect(await room.bodySent(SELL)).toMatchObject({ paymentMethod: 'Cash', paidAmount: 1000 });
});

test('a refused sale says why and keeps what was picked', async ({ page, room, enter }) => {
  await room.refuses(SELL, 'This member already has an open package with this coach.');
  await enter('receptionist', '/packages');
  const window = await saleOn(page);
  await pickSale(window);
  await button(window, 'Sell a package').click();
  await expect(window.getByRole('alert')).toContainText('This member already has an open package with this coach.');
  await expect(field(window, 'Package')).toHaveValue('tpl1');
  await expect(window).toContainText('01001234567');
  await expect(page.getByText('Package sold.')).toHaveCount(0);
});

const RECEIVE = 'POST /billing/packages/pk1/payments';

test('the desk receives the rest of a package, and sees what was written down', async ({ page, room, enter }) => {
  await room.answers({ [RECEIVE]: 'pay9', 'GET /billing/packages/pk1/payments': [{ id: 'pay1', amount: 2000, currency: 'EGP', paymentMethod: 'Cash', status: 'Completed', paidAt: '2026-12-20T10:00:00Z', recordedByName: 'Nour Samir', voidReason: null, voidedAt: null, voidedByName: null }] });
  await enter('receptionist', '/packages');
  await button(row(page, 'Ali Hassan'), 'Received the money').click();
  const window = dialog(page, /Ali Hassan/);
  await expect(window).toContainText('by Nour Samir');
  await expect(field(window, 'Amount')).toHaveValue('1000');
  await button(window, 'Write it down').click();
  await expect(page.getByText('Written down.')).toBeVisible();
  expect(await room.bodySent(RECEIVE)).toEqual({ paymentId: expect.any(String), amount: 1000, paymentMethod: 'Cash', paidBefore: 2000 });
});

test('the other desk took the money first: the window shows the numbers of now, and says why nothing was written', async ({ page, room, enter }) => {
  const PAID = [{ id: 'pay1', amount: 2000, currency: 'EGP', paymentMethod: 'Cash', status: 'Completed', paidAt: '2026-12-20T10:00:00Z', recordedByName: 'Nour Samir', voidReason: null, voidedAt: null, voidedByName: null }];
  await room.answers({ 'GET /billing/packages/pk1/payments': PAID });
  await room.refuses(RECEIVE, 'Somebody else recorded a payment meanwhile.', 409);
  await enter('receptionist', '/packages');
  await button(row(page, 'Ali Hassan'), 'Received the money').click();
  const window = dialog(page, /Ali Hassan/);
  await expect(field(window, 'Amount')).toHaveValue('1000');
  await room.answers({
    'GET /billing/packages': [{ ...PACKAGE, paidAmount: 2600 }],
    'GET /billing/packages/pk1/payments': [...PAID, { ...PAID[0], id: 'pay2', amount: 600 }],
  });
  await button(window, 'Write it down').click();
  await expect(field(window, 'Amount')).toHaveValue('400');
  await expect(window.getByRole('alert')).toBeVisible();
  await expect(window).toContainText('2,600');
});

test('a sale that a request filled in is not open again after a reload', async ({ page, room, enter }) => {
  await room.answers({ [SELL]: 'pk9' });
  await enter('receptionist', '/packages?memberId=m1&trainerId=t1&templateId=tpl1');
  const window = dialog(page, 'Sell a package');
  await expect(window).toContainText('01001234567');
  await button(window, 'Sell a package').click();
  await expect(page.getByText('Package sold.')).toBeVisible();
  await expect(page).toHaveURL(/\/packages$/);
  await page.reload();
  await expect(row(page, 'Ali Hassan')).toBeVisible();
  await expect(window).toHaveCount(0);
  expect(await room.calls(SELL)).toHaveLength(1);
});

test('one of many packages is found by the name or the phone of its member, and a wrong sale by its words', async ({ page, room, enter }) => {
  const many = Array.from({ length: 45 }, (_, i) => ({ ...PACKAGE, id: `p${i}`, memberId: `n${i}`, memberName: `Member${i + 1}` }));
  await room.answers({ 'GET /billing/packages': [...many, PACKAGE] });
  await enter('manager', '/packages');
  await expect(page.getByRole('heading', { name: 'Active packages (46)' })).toBeVisible();
  await expect(row(page, 'Ali Hassan')).toHaveCount(0);
  await button(page, 'Next page').click();
  await expect(row(page, /Member30/)).toBeVisible();
  await page.getByRole('searchbox').fill('01001234567');
  await expect(row(page, 'Ali Hassan')).toContainText('12 sessions');
  await expect(row(page, /Member30/)).toHaveCount(0);
  await button(row(page, 'Ali Hassan'), 'Wrong sale? Cancel or correct').click();
  await expect(dialog(page, 'What was wrong with this sale?')).toBeVisible();
});

test('in Arabic the desk reads how many sessions are left, not a bare 5/12', async ({ page, enter }) => {
  await enter('receptionist', '/packages', { lang: 'ar' });
  await expect(row(page, 'Ali Hassan')).toContainText('باقي 5 من 12');
});

test('only approved coaches and packages on sale are offered', async ({ page, room, enter }) => {
  await room.answers({ 'GET /billing/package-templates': [TEMPLATE, { ...TEMPLATE, id: 'old', name: 'Old offer', isActive: false }] });
  await enter('receptionist', '/packages');
  const window = await saleOn(page);
  await expect(field(window, 'Coach').getByRole('option')).toHaveText(['…', 'Omar Fathy']);
  await expect(field(window, 'Package').getByRole('option')).toHaveCount(2);
});

test('a new package is typed with its sessions and the price of all of it', async ({ page, room, enter }) => {
  await room.answers({ 'POST /billing/package-templates': 'tpl2' });
  await enter('manager', '/packages');
  await button(page, 'New template').click();
  const window = dialog(page, 'New template');
  for (const [label, value] of [['Name', '8 sessions'], ['Sessions', '8'], ['Price of the package', '2400']]) await field(window, label).fill(value);
  await expect(window).toContainText('300');
  await button(window, 'New template').click();
  await expect(page.getByText('Saved.')).toBeVisible();
  expect(await room.bodySent('POST /billing/package-templates')).toMatchObject({ name: '8 sessions', sessionCount: 8, pricePerSession: 300, totalPrice: 2400 });
});

test('a package is hidden from members', async ({ page, room, enter }) => {
  await room.answers({ [TPL_1]: {} });
  await enter('manager', '/packages');
  await button(page, 'Hide').click();
  await expect(page.getByText('Saved.')).toBeVisible();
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
