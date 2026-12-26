import { test, expect } from '@playwright/test';
import apiClient from '../api-client';
import { useSetTrainerRate, useTrainerEarnings, useTrainerRate } from '../hooks/useTrainerEarnings';
import { ApiFailure, GYM, atTime, fakeNetwork, runMutation, runQuery } from './support';

const EARNINGS = 'GET /billing/trainers/t1/earnings';

async function earningsAskedAt(now: Date) {
  const sent = fakeNetwork(apiClient, { [EARNINGS]: { totalSessions: 3 } });
  await atTime(now, () => runQuery(() => useTrainerEarnings(GYM, 't1', true)));
  return sent[0].params;
}

test("a coach's month starts on day 1, not on the last day of the month before", async () => {
  expect(await earningsAskedAt(new Date(2026, 11, 27, 10))).toEqual({ gymId: GYM, from: '2026-12-01', to: '2026-12-27' });
});

test('just after midnight on New Year the coach starts a new month and a new year', async () => {
  expect(await earningsAskedAt(new Date(2027, 0, 1, 0, 30))).toEqual({ gymId: GYM, from: '2027-01-01', to: '2027-01-01' });
});

test('a coach without a rate yet shows "no rate", but a server failure is not hidden as "no rate"', async () => {
  const url = `GET /gyms/${GYM}/trainers/t1/rate`;
  fakeNetwork(apiClient, { [url]: new ApiFailure(404) });
  expect((await runQuery(() => useTrainerRate(GYM, 't1'))).data).toBeNull();
  fakeNetwork(apiClient, { [url]: new ApiFailure(500) });
  await expect(runQuery(() => useTrainerRate(GYM, 't1'))).rejects.toThrow('500');
  fakeNetwork(apiClient, { [url]: { ratePerSession: 150 } });
  expect((await runQuery(() => useTrainerRate(GYM, 't1'))).data).toEqual({ ratePerSession: 150 });
});

test('pay is only asked for when the finance tab is open and the gym and coach are known', async () => {
  fakeNetwork(apiClient, { [EARNINGS]: {} });
  const enabled = async (gym: string, coach: string, on: boolean) => [
    (await runQuery(() => useTrainerRate(gym, coach, on))).enabled,
    (await runQuery(() => useTrainerEarnings(gym, coach, on))).enabled,
  ];
  fakeNetwork(apiClient, { [EARNINGS]: {}, 'GET /billing/trainers//earnings': {}, [`GET /gyms/${GYM}/trainers/t1/rate`]: {}, 'GET /gyms//trainers/t1/rate': {}, [`GET /gyms/${GYM}/trainers//rate`]: {} });
  expect(await enabled(GYM, 't1', true)).toEqual([true, true]);
  expect(await enabled(GYM, 't1', false)).toEqual([false, false]);
  expect(await enabled('', 't1', true)).toEqual([false, false]);
  expect(await enabled(GYM, '', true)).toEqual([false, false]);
});

test("saving a coach's rate sends the new price per session and closes the window", async () => {
  const sent = fakeNetwork(apiClient);
  let closed = false;
  const { refreshed } = await runMutation(() => useSetTrainerRate(GYM, 't1', () => { closed = true; }), 175);
  expect(sent).toEqual([{ method: 'PUT', url: `/gyms/${GYM}/trainers/t1/rate`, body: { ratePerSession: 175 } }]);
  expect(refreshed).toEqual([['trainer-rate', GYM, 't1']]);
  expect(closed).toBe(true);
});
