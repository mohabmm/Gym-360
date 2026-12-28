import { test, expect } from '@playwright/test';
import apiClient from '../api-client';
import {
  useActivePackages, useAssignPackage, useCreatePayment, useMemberPayments, useMembershipPlans, useMyPlanFeatures,
  useMySubscription, usePayments, useSessionPackageTemplates, useVoidPayment,
} from '../hooks/useBilling';
import { useConversations } from '../hooks/useChat';
import { useMemberPackages, useQuickAssignTrainer } from '../hooks/useMembers';
import { useRevenue } from '../hooks/useRevenue';
import { ApiFailure, DESK, GYM, atTime, fakeNetwork, renderHook, runMutation, runQuery } from './support';

const PAYMENT = {
  id: 'p1', memberId: 'm1', memberName: 'Ali Hassan', amount: 1500, status: 'Completed', purpose: 'SessionPackage',
  paymentMethod: 'BankTransfer', paidAt: '2026-12-26T10:00:00Z', createdAt: '2026-12-25T10:00:00Z',
};

test('a payment shows the member, the money, how it was paid and the day it was paid', async () => {
  const sent = fakeNetwork(apiClient, { 'GET /billing/payments': { items: [PAYMENT, { ...PAYMENT, id: 'p2', memberName: null, paidAt: null }] } });
  const { data } = await runQuery(() => usePayments(50));
  expect(data[0]).toEqual({
    id: 'p1', memberName: 'Ali Hassan', amount: 1500, status: 'completed', method: 'bank_transfer', type: 'session_package',
    createdAt: '2026-12-26T10:00:00Z',
  });
  expect(data[1]).toMatchObject({ memberName: '—', createdAt: '2026-12-25T10:00:00Z' });
  expect(sent).toEqual([{ method: 'GET', url: '/billing/payments', params: { page: 1, pageSize: 50 } }]);
});

test("a member's page asks for that member's payments only, never the whole gym's", async () => {
  const sent = fakeNetwork(apiClient, { 'GET /billing/members/m1/payments': [PAYMENT] });
  const { data, key } = await runQuery(() => useMemberPayments('m1'));
  expect(sent).toEqual([{ method: 'GET', url: '/billing/members/m1/payments' }]);
  expect(data.map((p) => [p.memberName, p.type])).toEqual([['Ali Hassan', 'session_package']]);
  expect(key).toEqual(['payments', GYM, 'member', 'm1']);
});

test("a member's payments wait until there is a member and the finance feature is on", async () => {
  fakeNetwork(apiClient, {});
  expect((await runQuery(() => useMemberPayments(''))).enabled).toBe(false);
  expect((await runQuery(() => useMemberPayments('m1', false))).enabled).toBe(false);
  expect((await runQuery(() => useMemberPayments('m1', true))).enabled).toBe(true);
});

test('recording a payment sends the gym, the member, the money and who took it, then refreshes the money screens', async () => {
  const sent = fakeNetwork(apiClient);
  const { refreshed } = await runMutation(useCreatePayment, { memberId: 'm1', amount: 500, method: 'Cash', type: 'Membership' });
  expect(sent).toEqual([{
    method: 'POST', url: '/billing/payments',
    body: { paymentId: expect.any(String), gymId: GYM, memberId: 'm1', amount: 500, paymentMethod: 'Cash', purpose: 'Membership', recordedBy: DESK.id },
  }]);
  expect(refreshed).toEqual([['payments'], ['revenue'], ['packages']]);
});

// The site offered "Session Package" and the server refused it every time: nobody said which package.
test('money for a package names the package', async () => {
  const sent = fakeNetwork(apiClient);
  await runMutation(useCreatePayment, { memberId: 'm1', amount: 900, method: 'Cash', type: 'SessionPackage', packageId: 'k1' });
  expect(sent[0].body).toMatchObject({ purpose: 'SessionPackage', referenceId: 'k1' });
});

test('voiding a payment sends the reason and takes the money out of the revenue screens too', async () => {
  const sent = fakeNetwork(apiClient);
  const { refreshed } = await runMutation(useVoidPayment, { id: 'p1', reason: 'paid twice' });
  expect(sent).toEqual([{ method: 'POST', url: '/billing/payments/p1/void', body: { reason: 'paid twice' } }]);
  expect(refreshed).toEqual([['payments'], ['revenue'], ['packages']]);
});

test('selling a package sends the gym, the coach, the member and the package', async () => {
  const sent = fakeNetwork(apiClient);
  const { refreshed } = await runMutation(useAssignPackage, { memberId: 'm1', trainerId: 't1', templateId: 'tpl1', paymentMethod: 'Card' });
  expect(sent).toEqual([{
    method: 'POST', url: '/billing/packages/assign', body: { gymId: GYM, trainerId: 't1', memberId: 'm1', templateId: 'tpl1', paymentMethod: 'Card' },
  }]);
  expect(refreshed).toEqual([['payments'], ['revenue'], ['packages']]);
});

test('a package sold on one page shows on the other: the gym list and the member list are refreshed together', async () => {
  fakeNetwork(apiClient, {});
  const [all, hers] = [(await runQuery(useActivePackages)).key, (await runQuery(() => useMemberPackages('m1'))).key];
  const { refreshed } = await runMutation(useQuickAssignTrainer, { memberId: 'm1', trainerId: 't1', sessionCount: 4 });
  for (const key of [all, hers]) {
    expect(refreshed.some((r) => (r as string[]).every((part, i) => key[i] === part)), String(key)).toBe(true);
  }
});

test('a sold package shows its name and how many sessions are left out of how many', async () => {
  const sent = fakeNetwork(apiClient, {
    'GET /billing/packages': [{ id: 'k1', memberName: 'Ali Hassan', name: '12 sessions', totalSessions: 12, remainingSessions: 5, expiresAt: null, status: 'Active' }],
  });
  const { data } = await runQuery(useActivePackages);
  expect(data[0]).toMatchObject({ memberName: 'Ali Hassan', templateName: '12 sessions', remaining: 5, total: 12 });
  // "Active Packages": used-up and expired ones stay out of the list and its count.
  expect(sent[0].params).toMatchObject({ status: 'Active' });
});

test('the revenue chart asks for each of the last six months, day 1 to the last day', async () => {
  const income: Record<string, number> = { '2026-11-01': 9000, '2026-12-01': 12000 };
  const sent = fakeNetwork(apiClient, {
    'GET /billing/revenue': ({ params }: { params?: Record<string, unknown> }) => ({ totalRevenue: income[String(params?.from)] ?? 0, currency: 'EGP' }),
  });
  const { data } = await atTime(new Date(2026, 11, 27, 10), () => runQuery(() => useRevenue()));
  expect(data.map((m) => m.revenue)).toEqual([0, 0, 0, 0, 9000, 12000]);
  const months = sent.filter((r) => r.url === '/billing/revenue').map((r) => r.params);
  expect(months).toHaveLength(6);
  expect(months[0]).toEqual({ from: '2026-07-01', to: '2026-07-31' });
  expect(months[5]).toEqual({ from: '2026-12-01', to: '2026-12-31' });
});

test("the gym's income is asked for by the owner and the manager only, never for the desk", async () => {
  fakeNetwork(apiClient, { 'GET /billing/revenue': { totalRevenue: 1 } });
  const asked = async (staffSubRole?: string, on = true) => (await runQuery(() => useRevenue(on), { user: { ...DESK, staffSubRole } })).enabled;
  expect([await asked('owner'), await asked('manager'), await asked('receptionist'), await asked(undefined)]).toEqual([true, true, false, false]);
  expect(await asked('owner', false)).toBe(false);
});

test('Save pressed again after a lost answer sends the same payment, not a second one', async () => {
  let down = true;
  const sent = fakeNetwork(apiClient, { 'POST /billing/payments': () => (down ? new ApiFailure(504) : 'p1') });
  const { result } = renderHook(useCreatePayment);
  const pay = (amount: number) => result.mutateAsync({ memberId: 'm1', amount, method: 'Cash', type: 'Membership' });
  await expect(pay(500)).rejects.toThrow();
  down = false;
  await pay(500);
  await pay(500);
  await pay(700);
  const [lost, again, second, other] = sent.map((r) => (r.body as { paymentId: string }).paymentId);
  expect(again).toBe(lost);
  expect(new Set([again, second, other]).size).toBe(3);
});

test('six months counted back from February reach into the year before', async () => {
  const sent = fakeNetwork(apiClient, { 'GET /billing/revenue': { totalRevenue: 1 } });
  await atTime(new Date(2027, 1, 3, 0, 30), () => runQuery(() => useRevenue()));
  const months = sent.filter((r) => r.url === '/billing/revenue').map((r) => r.params);
  expect(months[0]).toEqual({ from: '2026-09-01', to: '2026-09-30' });
  expect(months[5]).toEqual({ from: '2027-02-01', to: '2027-02-28' });
});

test('an owner who switches gym never sees the other gym\'s money, packages or chats', async () => {
  fakeNetwork(apiClient, {});
  const hooks = [
    () => usePayments(50), () => useRevenue(), useActivePackages, useMembershipPlans, useSessionPackageTemplates,
    useConversations, useMySubscription, useMyPlanFeatures,
  ] as (() => { data: unknown })[];
  for (const hook of hooks) {
    const first = await runQuery(hook);
    const second = await runQuery(hook, { user: { ...DESK, gymId: 'gym-2' } });
    expect(first.key).toContain(GYM);
    expect(second.key).not.toEqual(first.key);
  }
});

test('"My Subscription" lists the features the plan turns on, not the ones it leaves out', async () => {
  fakeNetwork(apiClient, {
    'GET /billing/plan-features': {
      planCode: 'pro', memberLimit: 500, trainerLimit: 20, staffLimit: 10,
      features: [{ featureCode: 'classes', isEnabled: true }, { featureCode: 'data_import', isEnabled: false }],
    },
  });
  const { data } = await runQuery(useMyPlanFeatures);
  expect(data).toEqual({ planCode: 'pro', enabledFeatures: ['classes'], memberLimit: 500, trainerLimit: 20, staffLimit: 10 });
});

test('a gym with no subscription is told so instead of failing', async () => {
  fakeNetwork(apiClient, { 'GET /billing/my-subscription': null, 'GET /billing/plan-features': null });
  expect((await runQuery(useMySubscription)).data).toBeNull();
  expect((await runQuery(useMyPlanFeatures)).data).toBeNull();
});

test("a refused payment keeps the server's own reason", async () => {
  fakeNetwork(apiClient, { 'POST /billing/payments/p1/void': new ApiFailure(400, { errors: [{ code: 'X', message: 'Already voided.' }] }) });
  await expect(runMutation(useVoidPayment, { id: 'p1', reason: 'x' })).rejects.toThrow('Already voided.');
});
