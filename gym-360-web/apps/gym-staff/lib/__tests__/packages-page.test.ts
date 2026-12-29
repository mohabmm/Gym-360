import { expect, test } from '@playwright/test';
import apiClient from '../api-client';
import { assignPackageBody, receivedOf, SALE_PAYMENT_METHODS } from '../assign-package';
import { useDeletePackageTemplate, useOwedPackages } from '../hooks/useBilling';
import { useQuickAssignTrainer } from '../hooks/useMembers';
import { useCorrectPackagePayment, usePackagePayments, useReceivePackageMoney } from '../hooks/usePackageMoney';
import { useFinishedPackages } from '../hooks/usePt';
import { moneyText, priceText } from '../package-money';
import { formOf, templateBody, templateProblem } from '../package-template';
import { packageText, payChoices } from '../package-text';
import { stillOpen } from '../../components/members/MemberModals';
import type { MemberPackage } from '../hooks/useMembers';
import { ApiFailure, GYM, fakeNetwork, renderHook, runMutation, runQuery } from './support';

const EN = packageText('en');
const AR = packageText('ar');
const plain = (text: string) => text.replace(/\s+/g, ' ');

const ACCOUNT = '/billing/packages/k1/payments';

test('money received for a package goes to that package, with what the page showed as paid', async () => {
  const sent = fakeNetwork(apiClient);
  const { refreshed } = await runMutation(() => useReceivePackageMoney('k1'), { amount: 500, paymentMethod: 'Cash', paidBefore: 1000 });
  expect(sent).toEqual([{
    method: 'POST', url: ACCOUNT, body: { paymentId: expect.any(String), amount: 500, paymentMethod: 'Cash', paidBefore: 1000 },
  }]);
  expect(refreshed).toEqual([['payments'], ['revenue'], ['packages']]);
});

// The answer was lost and the desk pressed again: the same number tells the server it has this money.
test('money sent again after a lost answer has the same number; other money has its own', async () => {
  let down = true;
  const sent = fakeNetwork(apiClient, { [`POST ${ACCOUNT}`]: () => (down ? new ApiFailure(504) : 'p1') });
  const { result } = renderHook(() => useReceivePackageMoney('k1'));
  const receive = (amount: number) => result.mutateAsync({ amount, paymentMethod: 'Cash', paidBefore: 0 }).catch(() => null);
  await receive(500);
  down = false;
  await receive(500);
  await receive(500);
  const numbers = sent.map((r) => (r.body as { paymentId: string }).paymentId);
  expect(numbers[1]).toBe(numbers[0]);
  expect(numbers[2]).not.toBe(numbers[1]);
});

test('the account of a package lists what was written down', async () => {
  const sent = fakeNetwork(apiClient, { [`GET ${ACCOUNT}`]: [{ id: 'p1', amount: 500 }] });
  const { data, key } = await runQuery(() => usePackagePayments('k1'));
  expect([data, key]).toEqual([[{ id: 'p1', amount: 500 }], ['packages', GYM, 'account', 'k1']]);
  expect(sent[0].url).toBe(ACCOUNT);
});

test('a wrong payment is cancelled with its reason, and what was really received takes its place', async () => {
  const sent = fakeNetwork(apiClient);
  await runMutation(() => useCorrectPackagePayment('k1'), { paymentId: 'p1', reason: 'typed 5000', instead: { amount: 500, paymentMethod: 'Card' } });
  await runMutation(() => useCorrectPackagePayment('k1'), { paymentId: 'p1', reason: 'never paid' });
  expect(sent.map((r) => r.url)).toEqual([`${ACCOUNT}/p1/correct`, `${ACCOUNT}/p1/correct`]);
  expect(sent[0].body).toEqual({ reason: 'typed 5000', amount: 500, paymentMethod: 'Card', paymentId: expect.any(String) });
  expect(sent[1].body).toEqual({ reason: 'never paid' });
});

test('a part can be received at the moment of the sale, on both sale forms', async () => {
  expect([receivedOf('', 3000), receivedOf('3000', 3000), receivedOf('1000.50', 3000)]).toEqual([{}, {}, { paidAmount: 1000.5 }]);
  expect([receivedOf('0', 3000), receivedOf('-5', 3000), receivedOf('3001', 3000), receivedOf('abc', 3000)]).toEqual([null, null, null, null]);

  const sale = { memberId: 'm1', trainerId: 't1', templateId: 'tpl1', paymentMethod: 'Cash', paidAmount: 1000 };
  expect(assignPackageBody(GYM, sale)).toMatchObject({ paymentMethod: 'Cash', paidAmount: 1000 });
  const sent = fakeNetwork(apiClient);
  await runMutation(useQuickAssignTrainer, { memberId: 'm1', trainerId: 't1', sessionCount: 4, totalPrice: 900, paymentMethod: 'Cash', paidAmount: 300 });
  expect(sent[0].body).toMatchObject({ totalPrice: 900, paidAmount: 300 });
});

test('who finished a paid package without a new one is listed, and only when it is asked for', async () => {
  const sent = fakeNetwork(apiClient, { 'GET /billing/packages/finished': [{ packageId: 'k1' }] });
  const { data, key } = await runQuery(() => useFinishedPackages());
  expect([data, sent[0].url]).toEqual([[{ packageId: 'k1' }], '/billing/packages/finished']);
  expect(key.slice(0, 2), 'a sale takes them off the list').toEqual(['packages', GYM]);
  expect((await runQuery(() => useFinishedPackages(false))).enabled).toBe(false);
});

test('what somebody who was removed still owes stays on the list, marked', async () => {
  fakeNetwork(apiClient, { 'GET /billing/packages': [{ id: 'k1', memberId: 'm1', memberName: 'Ali', memberLeft: true, name: 'x' }, { id: 'k2', name: 'x' }] });
  const { data } = await runQuery(() => useOwedPackages(true));
  expect(data.map((p) => [p.memberId, p.memberLeft])).toEqual([['m1', true], ['', false]]);
});

const pkg = (part: Partial<MemberPackage>) => ({ status: 'Active', remainingSessions: 0, totalPrice: 3000, ...part }) as MemberPackage;

// D-42: "This cannot be undone" was all it said about somebody with 7 sessions left and 3,200 to pay.
test('removing a member says the sessions left and the money still to come', () => {
  const lines = stillOpen([pkg({ remainingSessions: 7, moneyState: 'PartPaid', paidAmount: 500 }), pkg({ status: 'Exhausted', moneyState: 'NotPaid', totalPrice: 700 })], AR);
  expect(lines[0]).toContain('7 حصص');
  expect(lines[1]).toContain('3,200');
  expect(stillOpen([pkg({ moneyState: 'Paid', status: 'Exhausted' })], EN)).toEqual([]);
});

const typed = { id: '', name: ' 10 sessions ', sessionCount: '10', totalPrice: '1800', validityDays: '' };

test('a price template is typed with the price of the whole package', () => {
  expect(templateProblem(typed, EN)).toBeNull();
  expect(templateBody(typed, false)).toEqual({ name: '10 sessions', sessionCount: 10, totalPrice: 1800, pricePerSession: 180 });
  const wrong = [{ name: ' ' }, { sessionCount: '0' }, { sessionCount: '2.5' }, { totalPrice: '' }, { validityDays: '731' }];
  expect(wrong.map((w) => templateProblem({ ...typed, ...w }, EN)))
    .toEqual([EN.nameNeeded, EN.sessionsNeeded, EN.sessionsNeeded, EN.priceNeeded, EN.badValidity]);
});

// D-22: days were asked for and promised while nothing ever ended a package by its date.
test('days go along only in a gym where packages end by date; an emptied box takes them off', () => {
  const kept = formOf({ id: 't1', name: 'x', sessionCount: 10, pricePerSession: 180, totalPrice: 1800, validityDays: 40, isActive: true });
  expect(kept).toMatchObject({ sessionCount: '10', totalPrice: '1800', validityDays: '40' });
  expect(templateBody(kept, true)).toMatchObject({ validityDays: 40 });
  expect(templateBody({ ...kept, validityDays: '' }, true)).toMatchObject({ clearValidity: true });
  expect(Object.keys(templateBody({ ...kept, validityDays: '' }, false))).not.toContain('clearValidity');
});

test('a package nobody bought can be deleted', async () => {
  const sent = fakeNetwork(apiClient);
  const { refreshed } = await runMutation(useDeletePackageTemplate, 't1');
  expect(sent).toEqual([{ method: 'DELETE', url: '/billing/package-templates/t1' }]);
  expect(refreshed).toEqual([['package-templates']]);
});

// D-7: 4500.50 was shown as 4,501.
test('a price is shown to the piaster, in both languages', () => {
  expect([plain(priceText(4500.5)), plain(priceText(4500))]).toEqual(['EGP 4,500.50', 'EGP 4,500']);
  expect(moneyText({ totalPrice: 3000, paidAmount: 1000, moneyState: 'PartPaid' }, AR)).toContain('مدفوع');
  expect(moneyText({ totalPrice: 3000, moneyState: 'Paid' }, AR)).toBe('مدفوعة بالكامل');
});

test('every way to pay has a name in both languages', () => {
  const ways = SALE_PAYMENT_METHODS.map((m) => m.value);
  for (const text of [EN, AR]) expect(payChoices(text).map((c) => c.id)).toEqual(ways);
});
