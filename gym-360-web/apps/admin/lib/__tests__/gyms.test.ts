import { test, expect } from '@playwright/test';
import { apiClient, type Gym, type SubscriptionPlan } from '@gym360/ui';
import { ApiFailure, fakeNetwork, runMutation, runQuery } from '../../../../test-support/hooks';
import { confirmsGymName, errorMessage, gymStaffCount, planDefaultFor, pluralSuffix, summarizeGymPlan, usagePercent } from '../gym-detail';
import {
  useApproveGym, useBulkSuspendGyms, useCreateGymStaff, useDeleteGym, useGym, useGymMembers, useGyms, useGymStaff, useGymTrainers,
  usePendingGyms, useReactivateGym, useRejectGym, useSuspendGym,
} from '../hooks/use-gyms';

const FIRST = {
  id: 'g1', name: 'First', status: 'Active', paymentStatus: 'Paid', address: { city: 'Cairo' }, ownerName: 'Moe', memberCount: 450, trainerCount: 12,
};

async function listed(extra: object) {
  fakeNetwork(apiClient, { 'GET /gyms': { items: [{ ...FIRST, ...extra }] } });
  return (await runQuery(() => useGyms())).data.data[0];
}

test('the gyms list shows each gym\'s city, owner, members and coaches', async () => {
  expect(await listed({})).toMatchObject({ name: 'First', city: 'Cairo', ownerName: 'Moe', activeMemberCount: 450, activeTrainerCount: 12, status: 'active', paymentStatus: 'paid', planName: '', monthlyRevenue: 0 });
  expect(await listed({ ownerName: null, address: null, memberCount: undefined })).toMatchObject({ ownerName: '', city: '', activeMemberCount: 0 });
});

test('waiting and grace-period gyms carry the status the filters and the alerts look for', async () => {
  expect((await listed({ status: 'PendingApproval' })).status).toBe('pending');
  expect(await listed({ status: 'GracePeriod', paymentStatus: 'GracePeriod' })).toMatchObject({ status: 'grace_period', paymentStatus: 'warning' });
  expect(await listed({ status: 'Suspended', paymentStatus: 'Overdue' })).toMatchObject({ status: 'suspended', paymentStatus: 'overdue' });
});

test('the list asks for more than the first 20 gyms, so none is hidden', async () => {
  const sent = fakeNetwork(apiClient, { 'GET /gyms': [] });
  await runQuery(() => useGyms());
  expect(sent[0].params).toEqual({ page: 1, pageSize: 100 });
  await runQuery(() => useGyms({ pageSize: 30 }));
  expect(sent[1].params).toMatchObject({ pageSize: 30 });
});

test('one gym opens with empty lists where nothing was saved', async () => {
  fakeNetwork(apiClient, { 'GET /gyms/g1': { ...FIRST, status: 'GracePeriod' } });
  const { data, enabled } = await runQuery(() => useGym('g1'));
  expect(data.data).toMatchObject({ name: 'First', status: 'grace_period', activeMemberCount: 450, amenities: [], sections: [], operatingHours: [], seasonalHours: [], socialMedia: {} });
  expect(enabled).toBe(true);
  fakeNetwork(apiClient, { 'GET /gyms/': {} });
  expect((await runQuery(() => useGym(''))).enabled).toBe(false);
});

test("a gym's members and coaches are shown by name, with their status and join date", async () => {
  fakeNetwork(apiClient, {
    'GET /gyms/g1/members': { items: [{ memberId: 'm1', firstName: 'Ali', lastName: 'Hassan', email: 'a@x.com', status: 'Active', joinedAt: '2026-12-01' }, { memberId: 'm2', status: 'Active', isFrozen: true }] },
    'GET /gyms/g1/trainers': [{ trainerId: 't1', firstName: 'Omar', lastName: 'Adel', status: 'Approved', activeMemberCount: 9 }],
    'GET /gyms/g1/staff': { items: [{ id: 's1' }] },
  });
  const members = (await runQuery(() => useGymMembers('g1'))).data.data;
  expect(members[0]).toMatchObject({ id: 'm1', name: 'Ali Hassan', status: 'active', joinDate: '2026-12-01', email: 'a@x.com' });
  expect(members[1]).toMatchObject({ id: 'm2', name: '—', status: 'frozen' });
  expect((await runQuery(() => useGymTrainers('g1'))).data.data[0]).toMatchObject({ id: 't1', name: 'Omar Adel', status: 'active', activeMemberCount: 9 });
  expect((await runQuery(() => useGymStaff('g1'))).data.data).toEqual([{ id: 's1' }]);
});

test('gyms waiting for approval show who to call', async () => {
  fakeNetwork(apiClient, {
    'GET /gyms/pending': [{ id: 1, name: 'New', ownerName: 'Sara', contact: { email: 's@x.com', phone: '0100' }, address: { city: 'Giza', state: 'Dokki' }, createdAt: '2026-12-20' }, { id: 2, name: 'Bare', ownerEmail: 'b@x.com', ownerPhone: '0111', city: 'Tanta', district: 'Center' }],
  });
  const { data } = await runQuery(usePendingGyms);
  expect(data.data[0]).toEqual({ id: '1', name: 'New', ownerName: 'Sara', ownerEmail: 's@x.com', ownerPhone: '0100', city: 'Giza', district: 'Dokki', requestedPlan: '', submittedAt: '2026-12-20', notes: undefined });
  expect(data.data[1]).toMatchObject({ ownerName: '', ownerEmail: 'b@x.com', ownerPhone: '0111', city: 'Tanta', district: 'Center' });
  fakeNetwork(apiClient, { 'GET /gyms/pending': null });
  expect((await runQuery(usePendingGyms)).data.data).toEqual([]);
});

test('approve, reject, suspend, reactivate and delete each act on the right gym', async () => {
  const sent = fakeNetwork(apiClient);
  const pendingToo = [['gyms', 'pending'], ['gyms']];
  expect((await runMutation(useApproveGym, { gymId: 'g1' })).refreshed).toEqual(pendingToo);
  expect((await runMutation(useRejectGym, { gymId: 'g1', reason: 'fake' })).refreshed).toEqual(pendingToo);
  expect((await runMutation(useSuspendGym, { gymId: 'g1', reason: 'unpaid' })).refreshed).toEqual([['gyms']]);
  await runMutation(useReactivateGym, { gymId: 'g1' });
  await runMutation(useDeleteGym, { gymId: 'g1' });
  expect(sent).toEqual([
    { method: 'POST', url: '/admin/gyms/g1/approve' }, { method: 'POST', url: '/admin/gyms/g1/reject', body: { reason: 'fake' } },
    { method: 'POST', url: '/admin/gyms/g1/suspend', body: { reason: 'unpaid' } }, { method: 'POST', url: '/admin/gyms/g1/reactivate' },
    { method: 'DELETE', url: '/admin/gyms/g1' },
  ]);
});

test('suspending many gyms goes on after one fails and says how many worked', async () => {
  fakeNetwork(apiClient, { 'POST /admin/gyms/g2/suspend': new ApiFailure(500) });
  expect((await runMutation(useBulkSuspendGyms, { gymIds: ['g1', 'g2', 'g3'], reason: 'unpaid' })).data).toEqual({ successCount: 2, failCount: 1 });
});

test('a new staff account is created in that gym; a blank phone is left out', async () => {
  const sent = fakeNetwork(apiClient, { 'POST /admin/gyms/g1/staff/create': { userId: 'u1' } });
  const nada = { email: 'n@x.com', password: 'pw123456', firstName: 'Nada', lastName: 'Ali', staffSubRole: 'Manager' as const };
  const { refreshed } = await runMutation(() => useCreateGymStaff('g1'), { ...nada, phone: '  ' });
  await runMutation(() => useCreateGymStaff('g1'), { ...nada, phone: ' 0100 ' });
  expect(sent.map((r) => r.body)).toEqual([nada, { ...nada, phone: '0100' }]);
  expect(refreshed).toEqual([['gyms'], ['gyms', 'g1', 'staff'], ['admin-users']]);
});

const PRO = { id: 'pro', name: 'Pro', monthlyPriceEgp: 1500 } as SubscriptionPlan;
const gym = (extra: object) => ({ ...FIRST, ...extra }) as unknown as Gym;

test("a gym's plan is found by name, else it says there is none", () => {
  expect(summarizeGymPlan(gym({ planName: 'Pro' }), [PRO])).toEqual({ planNameLower: 'pro', planLabel: 'Pro', ownerName: 'Moe', plan: PRO });
  expect(summarizeGymPlan(gym({ planName: '', ownerName: '' }), [{ ...PRO, name: '' }])).toEqual({ planNameLower: '', planLabel: 'No Plan', ownerName: '—', plan: undefined });
});

test('a feature is on by default only when the gym\'s plan turns it on', () => {
  const matrix = { pro: { f1: true, f2: false } };
  expect([planDefaultFor(matrix, PRO, 'f1'), planDefaultFor(matrix, PRO, 'f2'), planDefaultFor(matrix, PRO, 'f9'), planDefaultFor(matrix, undefined, 'f1'), planDefaultFor({}, PRO, 'f1')]).toEqual([true, false, false, false, false]);
});

test('deleting a gym needs its name typed; capitals and spaces around do not matter', () => {
  expect([confirmsGymName(' first GYM ', 'First Gym'), confirmsGymName('First', 'First Gym'), confirmsGymName('', 'First Gym')]).toEqual([true, false, false]);
});

test('usage bars stop at full and never divide by zero', () => {
  expect([usagePercent(50, 200), usagePercent(300, 200), usagePercent(0, 0), usagePercent(1, 1)]).toEqual([25, 100, 0, 100]);
  expect([gymStaffCount(gym({ activeStaffCount: 3 })), gymStaffCount(gym({ staffCount: 2 })), gymStaffCount(gym({}))]).toEqual([3, 2, undefined]);
  expect([pluralSuffix(1), pluralSuffix(0), pluralSuffix(2)]).toEqual(['', 's', 's']);
  expect([errorMessage(new Error('No.'), 'Failed'), errorMessage('x', 'Failed')]).toEqual(['No.', 'Failed']);
});
