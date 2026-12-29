import { test, expect } from '@playwright/test';
import apiClient from '../api-client';
import {
  useCreateMember, useDeleteMember, useLinkExistingMember, useLookupMember, useMember, useMemberPackages, useMembers,
  useMembersPaged, useQuickAssignTrainer, useUpdateMember,
} from '../hooks/useMembers';
import { ApiFailure, DESK, GYM, fakeNetwork, runMutation, runQuery } from './support';

const ALI = {
  memberId: 'm1', firstName: 'Ali', lastName: 'Hassan', email: 'ali@x.com', phoneNumber: '01001234567', status: 'Active',
  isFrozen: false, joinedAt: '2026-12-01T09:00:00Z', section: 'Mens', nationalId: '29001011234567', profilePhotoUrl: 'a.png',
};

const listOf = (...items: object[]) => ({ [`GET /gyms/${GYM}/members`]: { items } });

test('a member row shows the full name, phone, floor, join date and status', async () => {
  const sent = fakeNetwork(apiClient, listOf(ALI));
  const { data, key } = await runQuery(useMembers);
  expect(data[0]).toMatchObject({
    id: 'm1', name: 'Ali Hassan', phone: '01001234567', status: 'active', joinDate: '2026-12-01T09:00:00Z', section: 'Mens',
    nationalId: '29001011234567', email: 'ali@x.com', avatarUrl: 'a.png',
  });
  expect(sent[0]).toEqual({ method: 'GET', url: `/gyms/${GYM}/members`, params: { page: 1, pageSize: 200 } });
  expect(key).toEqual(['members', GYM]);
});

for (const [row, shown] of [
  [{ status: 'Active', isFrozen: true }, 'frozen'],
  [{ status: 'suspended' }, 'inactive'],
  [{ status: 'Inactive' }, 'inactive'],
  [{ status: 'SomethingNew' }, 'inactive'],
  [{ status: null }, 'inactive'],
] as const) {
  test(`a member who is ${JSON.stringify(row)} is shown as ${shown}, so the desk does not let them in by mistake`, async () => {
    fakeNetwork(apiClient, listOf({ ...ALI, ...row }));
    expect((await runQuery(useMembers)).data[0].status).toBe(shown);
  });
}

test('a member with only a first name has no stray spaces, and missing details stay empty', async () => {
  fakeNetwork(apiClient, listOf({ memberId: 'm2', firstName: 'Mona' }));
  expect((await runQuery(useMembers)).data[0]).toMatchObject({ name: 'Mona', phone: '', email: '', joinDate: '', section: '' });
});

test('a gym of more than 200 members: every one can be picked for a payment, a package or a visit', async () => {
  const url = `GET /gyms/${GYM}/members`;
  const everyone = Array.from({ length: 450 }, (_, i) => ({ ...ALI, memberId: `m${i}` }));
  const sent = fakeNetwork(apiClient, {
    [url]: ({ params }: { params?: { page?: number } }) => {
      const page = params?.page ?? 1;
      // Somebody joined while the pages were read: the last of one page comes again on the next.
      return { items: everyone.slice(Math.max((page - 1) * 200 - 1, 0), page * 200), page, totalPages: 3 };
    },
  });
  const { data } = await runQuery(useMembers);
  expect(data).toHaveLength(450);
  expect(data[449].id).toBe('m449');
  expect(sent.map((r) => r.params?.page)).toEqual([1, 2, 3]);
});

test('searching looks through the whole gym on the server, page by page', async () => {
  const url = `/gyms/${GYM}/members`;
  const sent = fakeNetwork(apiClient, { [`GET ${url}`]: { items: [ALI], page: 3, pageSize: 20, totalCount: 41, totalPages: 3 } });
  const { data } = await runQuery(() => useMembersPaged({ page: 3, pageSize: 20, search: '  ali ', status: 'frozen', section: 'Womens' }));
  expect(sent[0].params).toEqual({ page: 3, pageSize: 20, search: 'ali', status: 'frozen', section: 'Womens' });
  expect(data).toMatchObject({ page: 3, pageSize: 20, totalCount: 41, totalPages: 3 });
  expect(data.items[0].name).toBe('Ali Hassan');
});

test('"All" filters and a blank search are not sent, so nobody is hidden', async () => {
  const sent = fakeNetwork(apiClient, { [`GET /gyms/${GYM}/members`]: [ALI, ALI] });
  const { data } = await runQuery(() => useMembersPaged({ page: 1, pageSize: 20, search: '   ', status: 'all', section: '' }));
  expect(sent[0].params).toEqual({ page: 1, pageSize: 20 });
  expect(data).toMatchObject({ page: 1, pageSize: 20, totalCount: 2, totalPages: 1 });
});

test('a member page asks for that member only, and says "not found" when there is none', async () => {
  fakeNetwork(apiClient, { [`GET /gyms/${GYM}/members/m1`]: ALI });
  expect((await runQuery(() => useMember('m1'))).data?.name).toBe('Ali Hassan');
  fakeNetwork(apiClient, { [`GET /gyms/${GYM}/members/m1`]: null });
  expect((await runQuery(() => useMember('m1'))).data).toBeNull();
});

test('nothing is asked for before a gym is chosen', async () => {
  const none = { user: { ...DESK, gymId: undefined } };
  fakeNetwork(apiClient, { 'GET /billing/packages': [] });
  expect((await runQuery(() => useMembersPaged({ page: 1, pageSize: 20 }), none)).enabled).toBe(false);
  expect((await runQuery(useMembers, none)).enabled).toBe(false);
  expect((await runQuery(() => useMemberPackages('m1'), none)).enabled).toBe(false);
  expect((await runQuery(() => useMemberPackages(''))).enabled).toBe(false);
  expect((await runQuery(() => useMemberPackages('m1'))).enabled).toBe(true);
});

const MONA = { firstName: ' Mona ', lastName: ' Ahmed  Ali ', email: ' mona@x.com ', phone: '01112223334', section: 'Womens' };
const CREATE = 'POST /identity/users/staff-create';

test('adding a member keeps both names as typed, trims the email and sends the national ID only when given', async () => {
  const sent = fakeNetwork(apiClient, { [CREATE]: { userId: 'u1' } });
  const { refreshed } = await runMutation(useCreateMember, MONA);
  expect(sent).toEqual([{
    method: 'POST', url: '/identity/users/staff-create',
    body: { firstName: 'Mona', lastName: 'Ahmed Ali', phone: '01112223334', email: 'mona@x.com', section: 'Womens' },
  }]);
  expect(refreshed).toEqual([['members', GYM]]);
  await runMutation(useCreateMember, { ...MONA, nationalId: '29001011234567' });
  expect(sent[1].body).toMatchObject({ nationalId: '29001011234567' });
});

for (const [typed, sentName] of [
  [{ firstName: 'عبد الرحمن', lastName: 'محمد' }, { firstName: 'عبد الرحمن', lastName: 'محمد' }],
  [{ firstName: 'دينا', lastName: '' }, { firstName: 'دينا', lastName: '' }],
]) {
  test(`«${typed.firstName}» is added as typed: not cut at the space, not written twice`, async () => {
    const sent = fakeNetwork(apiClient, { [CREATE]: { userId: 'u1' } });
    await runMutation(useCreateMember, { ...MONA, ...typed });
    expect(sent[0].body).toMatchObject(sentName);
  });
}

test('adding a member is not called a success when the server gives no account back', async () => {
  fakeNetwork(apiClient, { [CREATE]: null });
  await expect(runMutation(useCreateMember, MONA)).rejects.toThrow('did not return a user id');
  fakeNetwork(apiClient, { [CREATE]: 'u1' });
  await expect(runMutation(useCreateMember, MONA)).resolves.toBeTruthy();
});

test("the desk is handed the new member's own first password and number", async () => {
  fakeNetwork(apiClient, { [CREATE]: { userId: 'u1', initialPassword: 'own-pass', memberNumber: '0042' } });
  expect((await runMutation(useCreateMember, MONA)).data).toEqual({ userId: 'u1', initialPassword: 'own-pass', memberNumber: '0042' });
});

test('a phone already registered is looked up and that person is linked, not created twice', async () => {
  const sent = fakeNetwork(apiClient, {
    [CREATE]: new ApiFailure(409, { errors: [{ code: 'DUPLICATE', message: 'Phone already registered.' }] }),
    'GET /identity/users/staff-lookup': { userId: 'u9', firstName: 'Mona' },
    'POST /identity/users/staff-link-existing': { userId: 'u9', memberNumber: '0031', email: 'mona@x.com' },
  });
  await expect(runMutation(useCreateMember, MONA)).rejects.toMatchObject({ message: 'Phone already registered.', response: { status: 409 } });
  expect((await runMutation(useLookupMember, { phone: '01112223334', email: 'mona@x.com' })).data).toMatchObject({ userId: 'u9' });
  const { data, refreshed } = await runMutation(useLinkExistingMember, { phone: '01112223334', email: 'mona@x.com', section: 'Womens' });
  expect(data).toMatchObject({ memberNumber: '0031', email: 'mona@x.com' });
  expect(sent.slice(1)).toEqual([
    { method: 'GET', url: '/identity/users/staff-lookup', params: { phone: '01112223334', email: 'mona@x.com' } },
    { method: 'POST', url: '/identity/users/staff-link-existing', body: { phone: '01112223334', email: 'mona@x.com', section: 'Womens' } },
  ]);
  expect(refreshed).toEqual([['members', GYM]]);
});

test('editing and removing a member touch that member and refresh the list and their page', async () => {
  const sent = fakeNetwork(apiClient);
  const both = [['members', GYM], ['members', GYM, 'm1']];
  expect((await runMutation(useUpdateMember, { id: 'm1', firstName: 'عبد الرحمن', lastName: 'محمد', phone: '01000000000' })).refreshed).toEqual(both);
  expect((await runMutation(useDeleteMember, 'm1')).refreshed).toEqual(both);
  expect(sent).toEqual([
    { method: 'PATCH', url: `/gyms/${GYM}/members/m1`, body: { firstName: 'عبد الرحمن', lastName: 'محمد', phone: '01000000000' } },
    { method: 'DELETE', url: `/gyms/${GYM}/members/m1` },
  ]);
  await expect(runMutation(useDeleteMember, 'm1', { user: { id: 'x' } })).rejects.toThrow('No gym selected.');
});

test("a member's packages show the sessions left, the coach and the price", async () => {
  const row = { id: 'k1', trainerId: 't1', name: '12 sessions', totalSessions: 12, remainingSessions: 3, pricePerSession: 250, totalPrice: 3000, currency: 'EGP', status: 'Exhausted', expiresAt: '2027-01-30', createdAt: '2026-12-01', coachLeft: false };
  const sent = fakeNetwork(apiClient, { 'GET /billing/packages': { items: [row, { id: 'k2', trainerId: 't1', name: 'Trial' }] } });
  const { data } = await runQuery(() => useMemberPackages('m1'));
  expect(sent[0].params).toEqual({ memberId: 'm1' });
  expect(data[0]).toEqual(row);
  expect(data[1]).toMatchObject({ totalSessions: 0, remainingSessions: 0, totalPrice: 0, currency: 'EGP', status: 'Active', expiresAt: null });
});

const SALE = { memberId: 'm1', trainerId: 't1', sessionCount: 8, totalPrice: 2000, paymentMethod: 'Cash' };

test('giving a member a coach sends the sessions, the price and who sold it, then refreshes the balance and the money', async () => {
  const sent = fakeNetwork(apiClient);
  const { refreshed } = await runMutation(useQuickAssignTrainer, SALE);
  expect(sent).toEqual([{ method: 'POST', url: '/billing/packages/quick-assign', body: { ...SALE, gymId: GYM, assignedBy: DESK.id } }]);
  for (const key of [['packages'], ['packages', GYM, 'member', 'm1'], ['payments'], ['revenue'], ['members', GYM, 'm1']]) {
    expect(refreshed).toContainEqual(key);
  }
});

test('a free trial is marked as a trial; a paid package never is', async () => {
  const sent = fakeNetwork(apiClient);
  await runMutation(useQuickAssignTrainer, { memberId: 'm1', trainerId: 't1', sessionCount: 1, isTrial: true });
  await runMutation(useQuickAssignTrainer, { ...SALE, isTrial: false });
  expect(sent[0].body).toMatchObject({ isTrial: true, sessionCount: 1 });
  expect(sent[1].body).not.toHaveProperty('isTrial');
});

test('no sale goes out without a gym or without knowing who is selling', async () => {
  const sent = fakeNetwork(apiClient);
  await expect(runMutation(useQuickAssignTrainer, SALE, { user: { id: 'desk-1' } })).rejects.toThrow('No gym selected.');
  await expect(runMutation(useQuickAssignTrainer, SALE, { user: { gymId: GYM } })).rejects.toThrow('No active session.');
  expect(sent).toEqual([]);
});
