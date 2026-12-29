import { test, expect } from '@playwright/test';
import apiClient from '../api-client';
import {
  useApproveTrainer, useCreateTrainer, useRejectTrainer, useTrainer, useTrainerClients, useTrainers, useTrainerSessions, useUpdateTrainerProfile,
} from '../hooks/useTrainers';
import { ApiFailure, GYM, fakeNetwork, runMutation, runQuery } from './support';

const URL = `/gyms/${GYM}/trainers`;
const OMAR = { trainerId: 't1', firstName: 'Omar', lastName: 'Adel', email: 'omar@x.com', phoneNumber: '0100', status: 'Approved', specializations: ['Strength'], activeMemberCount: 9, rating: 4.5, monthlyScore: 80 };

async function shown(extra: object) {
  fakeNetwork(apiClient, { [`GET ${URL}`]: { items: [{ ...OMAR, ...extra }] } });
  return (await runQuery(useTrainers)).data[0];
}

test('a coach card shows the name, contacts, clients, rating and score', async () => {
  expect(await shown({})).toMatchObject({
    id: 't1', name: 'Omar Adel', email: 'omar@x.com', phone: '0100', status: 'active', specializations: ['Strength'], activeMemberCount: 9, rating: 4.5, monthlyScore: 80,
  });
});

for (const [server, page] of [['Approved', 'active'], ['Pending', 'pending_approval'], ['Suspended', 'suspended'], ['Inactive', 'inactive'], ['Else', 'inactive']]) {
  test(`a coach the server calls ${server} is ${page}`, async () => {
    expect((await shown({ status: server })).status).toBe(page);
  });
}

test('a made-up placeholder email is never shown as a real one', async () => {
  expect((await shown({ email: '0100@placeholder.gymapp.local' })).email).toBeUndefined();
  expect(await shown({ firstName: null, lastName: null, rating: null, specializations: null })).toMatchObject({ name: '', rating: 0, specializations: [] });
});

test('one coach is read by id; the demo aliases t1, t2 are not asked for', async () => {
  fakeNetwork(apiClient, { [`GET ${URL}/abc`]: OMAR, [`GET ${URL}/t2`]: OMAR });
  const found = await runQuery(() => useTrainer('abc'));
  expect([found.data?.name, found.enabled]).toEqual(['Omar Adel', true]);
  expect((await runQuery(() => useTrainer('t2'))).enabled).toBe(false);
  fakeNetwork(apiClient, { [`GET ${URL}/abc`]: null });
  expect((await runQuery(() => useTrainer('abc'))).data).toBeNull();
});

const CREATE = 'POST /identity/users/staff-create-trainer';

test('adding a coach creates the account, puts them in this gym and hands back the first password', async () => {
  const sent = fakeNetwork(apiClient, { [CREATE]: { userId: 'u1', initialPassword: 'pw' } });
  const { data, refreshed } = await runMutation(useCreateTrainer, { firstName: ' Omar ', lastName: 'Adel  Said ', email: 'omar@x.com', phone: '0100' });
  expect(sent).toEqual([
    { method: 'POST', url: '/identity/users/staff-create-trainer', body: { firstName: 'Omar', lastName: 'Adel Said', phone: '0100', email: 'omar@x.com' } },
    { method: 'POST', url: URL, body: { trainerId: 'u1' } },
  ]);
  expect(data).toEqual({ userId: 'u1', initialPassword: 'pw' });
  expect(refreshed).toEqual([['trainers', GYM]]);
});

// The account is made and its password is not said again: a slip after it hid it for good.
test("a new coach the gym's list refuses still comes back with their password, and the reason", async () => {
  const busy = new ApiFailure(409, { errors: [{ code: 'Gyms.ChangedMeanwhile.Conflict', message: 'Please try again.' }] });
  fakeNetwork(apiClient, { [CREATE]: { userId: 'u1', initialPassword: 'pw' }, [`POST ${URL}`]: busy });
  expect((await runMutation(useCreateTrainer, { firstName: 'Omar', lastName: '', email: 'o@x.com', phone: '0' })).data)
    .toEqual({ userId: 'u1', initialPassword: 'pw', listError: 'Please try again.' });
  fakeNetwork(apiClient, { [CREATE]: { userId: 'u1', initialPassword: null }, [`POST ${URL}`]: busy });
  await expect(runMutation(useCreateTrainer, { firstName: 'Omar', lastName: '', email: 'o@x.com', phone: '0' })).rejects.toThrow();
});

test('a coach who already has an account has no new password; no account back is an error', async () => {
  fakeNetwork(apiClient, { [CREATE]: { id: 'u1' } });
  expect((await runMutation(useCreateTrainer, { firstName: 'Omar', lastName: '', email: 'o@x.com', phone: '0' })).data).toEqual({ userId: 'u1', initialPassword: null });
  const sent = fakeNetwork(apiClient, { [CREATE]: null });
  await expect(runMutation(useCreateTrainer, { firstName: 'Omar', lastName: '', email: 'o@x.com', phone: '0' })).rejects.toThrow('did not return a user id');
  expect(sent).toHaveLength(1);
});

test('approving and rejecting a coach go to that coach, with the reason for a rejection', async () => {
  const sent = fakeNetwork(apiClient);
  await runMutation(useApproveTrainer, 't1');
  await runMutation(useRejectTrainer, { trainerId: 't2', reason: 'No certificate' });
  expect(sent).toEqual([
    { method: 'POST', url: `${URL}/t1/approve` },
    { method: 'POST', url: `${URL}/t2/reject`, body: { reason: 'No certificate' } },
  ]);
});

test("a coach's clients and sessions", async () => {
  const sent = fakeNetwork(apiClient, {
    [`GET ${URL}/t1/clients`]: [
      { memberId: 'm1', firstName: 'Ali', lastName: 'Hassan', email: 'ali@x.com', phoneNumber: '011', memberNumber: '7', joinedAt: '2026-12-01' },
      { memberId: 'm2', email: 'x@placeholder.gymapp.local', joinedAt: '2026-12-02' },
    ],
    'GET /scheduling/sessions': { items: [{ id: 's1', memberId: 'm1', scheduledAt: '2026-12-26T18:00:00Z', status: 'Completed', sessionType: 'InPerson' }] },
  });
  expect((await runQuery(() => useTrainerClients('t1'))).data).toEqual([
    { id: 'm1', name: 'Ali Hassan', email: 'ali@x.com', phone: '011', memberNumber: '7', joinedAt: '2026-12-01' },
    { id: 'm2', name: '—', email: undefined, phone: undefined, memberNumber: undefined, joinedAt: '2026-12-02' },
  ]);
  expect((await runQuery(() => useTrainerSessions('t1'))).data).toEqual([
    { id: 's1', memberId: 'm1', scheduledStart: '2026-12-26T18:00:00Z', status: 'Completed', type: 'InPerson' },
  ]);
  expect(sent[1].params).toEqual({ gymId: GYM, trainerId: 't1', page: 1, pageSize: 50 });
});

test('clients and sessions wait for their tab to be opened', async () => {
  fakeNetwork(apiClient, { [`GET ${URL}//clients`]: [], 'GET /scheduling/sessions': [] });
  expect((await runQuery(() => useTrainerClients(''))).enabled).toBe(false);
  expect((await runQuery(() => useTrainerSessions(''))).enabled).toBe(false);
});

test("saving a coach's profile keeps the server's reason when it is refused", async () => {
  const sent = fakeNetwork(apiClient);
  const { refreshed } = await runMutation(() => useUpdateTrainerProfile('t1'), { bio: 'Coach', specializations: ['HIIT'] });
  expect(sent[0]).toEqual({ method: 'PUT', url: `${URL}/t1/profile`, body: { bio: 'Coach', specializations: ['HIIT'] } });
  expect(refreshed).toEqual([['trainers', GYM], ['trainers', GYM, 't1']]);
  fakeNetwork(apiClient, { [`PUT ${URL}/t1/profile`]: new ApiFailure(400, { errors: [{ code: 'X', message: 'Bio is too long.' }] }) });
  await expect(runMutation(() => useUpdateTrainerProfile('t1'), { bio: 'x' })).rejects.toThrow('Bio is too long.');
});
