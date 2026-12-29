import { expect, test } from '@playwright/test';
import apiClient from '../api-client';
import { useActivePackages, useOwedPackages } from '../hooks/useBilling';
import { useMemberPackages, useQuickAssignTrainer } from '../hooks/useMembers';
import { assignPackageBody } from '../assign-package';
import { isOwed, leftToPay, moneyText, paymentWarning } from '../package-money';
import { GYM, fakeNetwork, runMutation, runQuery } from './support';

const PRICE = { totalPrice: 3000 };
const partPaid = { ...PRICE, paidAmount: 1000, moneyState: 'PartPaid' } as const;
const paid = { ...PRICE, paidAmount: 3000, moneyState: 'Paid' } as const;
const notPaid = { ...PRICE, paidAmount: 0, moneyState: 'NotPaid' } as const;
const notRecorded = { ...PRICE, paidAmount: 0, moneyState: 'NotRecorded' } as const;
const free = { totalPrice: 0, paidAmount: 0, moneyState: 'Free' } as const;

const plain = (text: string | null) => text?.replace(/[^\w ,.]/g, '').replace(/\s+/g, ' ').trim();

test('a package says what was paid of its price', () => {
  expect(plain(moneyText(partPaid))).toMatch(/^Paid .*1,000.* of .*3,000/);
  expect(moneyText(paid)).toBe('Paid in full');
  expect(plain(moneyText(notPaid)), 'the desk is about to ask for it').toMatch(/^Not paid yet .*3,000/);
  expect(moneyText(free)).toBe('Free');
});

// Sold before the site asked about money: it may well be paid, so it is not called a debt.
test('a package nobody wrote anything about is not called a debt', () => {
  expect(moneyText(notRecorded)).toBe('No payment recorded');
  expect([partPaid, notPaid].map(isOwed)).toEqual([true, true]);
  expect([paid, notRecorded, free, PRICE].map(isOwed)).toEqual([false, false, false, false]);
  expect(moneyText(PRICE)).toBeNull();
});

test('paying more than what is left asks once, naming what is left', () => {
  expect([partPaid, paid, notRecorded].map(leftToPay)).toEqual([2000, 0, 3000]);
  expect(paymentWarning(partPaid, 2000)).toBeNull();
  expect(paymentWarning(partPaid, 2000.01)).toContain('2,000');
  expect(paymentWarning(paid, 100)).toContain('already paid in full');
  expect(paymentWarning(free, 100)).toContain('free');
  expect(paymentWarning(undefined, 100)).toBeNull();
  expect(paymentWarning(PRICE, 9000)).toBeNull();
});

const SOLD = { id: 'k1', memberId: 'm1', memberName: 'Ali Hassan', name: '12 sessions', totalSessions: 12, remainingSessions: 0, expiresAt: null, status: 'Exhausted', totalPrice: 3000, paidAmount: 1000, moneyState: 'PartPaid' };

test('the packages page and the member page know what was paid', async () => {
  fakeNetwork(apiClient, { 'GET /billing/packages': [SOLD] });
  expect((await runQuery(useActivePackages)).data[0]).toMatchObject(partPaid);
  expect((await runQuery(() => useMemberPackages('m1'))).data[0]).toMatchObject(partPaid);
});

test("the member page knows that the member's coach left the gym", async () => {
  fakeNetwork(apiClient, { 'GET /billing/packages': [{ ...SOLD, coachLeft: true }, SOLD] });
  const { data } = await runQuery(() => useMemberPackages('m1'));
  expect(data.map((p) => p.coachLeft)).toEqual([true, false]);
});

// She trained every session and never paid the rest: she is not among the active packages.
test('who still owes is asked for over all packages, finished ones too, and only when looked at', async () => {
  const sent = fakeNetwork(apiClient, { 'GET /billing/packages': [SOLD] });
  const { data, key } = await runQuery(() => useOwedPackages(true));
  expect(sent).toEqual([{ method: 'GET', url: '/billing/packages', params: { owes: true, withLeft: true } }]);
  expect(data[0]).toMatchObject({ memberName: 'Ali Hassan', ...partPaid });
  expect(key).toEqual(['packages', GYM, 'owed']);
  expect((await runQuery(() => useOwedPackages(false))).enabled).toBe(false);
});

test('"not paid yet" is said to the server on both sale forms, so the package is listed as owed', async () => {
  const sale = { memberId: 'm1', trainerId: 't1', templateId: 'tpl1' };
  expect(assignPackageBody(GYM, { ...sale, paymentMethod: '' })).toMatchObject({ notPaidYet: true });
  expect(assignPackageBody(GYM, { ...sale, paymentMethod: 'Cash' }).notPaidYet).toBeUndefined();

  const sent = fakeNetwork(apiClient);
  const quick = { memberId: 'm1', trainerId: 't1', sessionCount: 4, totalPrice: 900 };
  await runMutation(useQuickAssignTrainer, { ...quick, notPaidYet: true });
  await runMutation(useQuickAssignTrainer, { ...quick, paymentMethod: 'Cash' });
  expect(sent.map((r) => (r.body as { notPaidYet?: boolean }).notPaidYet)).toEqual([true, undefined]);
});
