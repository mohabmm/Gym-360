import { test, expect } from '@playwright/test';
import apiClient from '../api-client';
import { startOfGymDay } from '../gym-day';
import { useCheckIns } from '../hooks/useCheckIns';
import { atTime, fakeNetwork, GYM, runQuery, type SentRequest } from './support';

const URL = `GET /gyms/${GYM}/check-ins`;

for (const [what, now, start] of [
  ['a winter evening', '2026-12-27T18:00:00Z', '2026-12-26T22:00:00Z'],
  ['just after midnight', '2026-12-31T22:10:00Z', '2026-12-31T22:00:00Z'],
  ['a summer morning', '2026-07-01T06:00:00Z', '2026-06-30T21:00:00Z'],
  ['the night the clock goes forward', '2026-04-24T09:00:00Z', '2026-04-23T22:00:00Z'],
  ['the day after the clock goes back', '2026-10-30T09:00:00Z', '2026-10-29T22:00:00Z'],
]) {
  test(`the gym's day starts at midnight in Cairo, whatever the computer's clock: ${what}`, () => {
    expect(startOfGymDay(new Date(now)).toISOString()).toBe(new Date(start).toISOString());
  });
}

test('yesterday starts one gym day earlier, also across the clock change', () => {
  expect(startOfGymDay(new Date('2026-12-27T18:00:00Z'), 1).toISOString()).toBe('2026-12-25T22:00:00.000Z');
  expect(startOfGymDay(new Date('2026-04-24T09:00:00Z'), 1).toISOString()).toBe('2026-04-22T22:00:00.000Z');
});

/** The server's own paging of a day with `total` visits. */
const busyDay = (total: number) => ({ params }: SentRequest) => {
  const { page, pageSize } = params as { page: number; pageSize: number };
  const ids = Array.from({ length: total }, (_, i) => i).slice((page - 1) * pageSize, page * pageSize);
  return { items: ids.map((i) => ({ id: `c${i}`, method: 'QR', checkedInAt: '2026-12-27T10:00:00Z' })), page, pageSize, totalCount: total, totalPages: Math.ceil(total / pageSize) };
};

test('a day with 230 visits counts 230, not the last 100', async () => {
  const sent = fakeNetwork(apiClient, { [URL]: busyDay(230) });
  const { data } = await atTime(new Date('2026-12-27T18:00:00Z'), () => runQuery(() => useCheckIns()));
  expect(data).toHaveLength(230);
  expect(sent.map((r) => r.params)).toEqual([1, 2, 3].map((page) => ({ from: '2026-12-26T22:00:00.000Z', page, pageSize: 100 })));
});

test('a visit that slips to the next page while the list is read is counted once', async () => {
  const pages = [['c3', 'c2'], ['c2', 'c1']];
  fakeNetwork(apiClient, { [URL]: ({ params }: SentRequest) => ({ items: pages[Number(params?.page) - 1].map((id) => ({ id })), totalPages: 2 }) });
  expect((await runQuery(() => useCheckIns())).data.map((c) => c.id)).toEqual(['c3', 'c2', 'c1']);
});

test('the dashboard also reads yesterday, to compare', async () => {
  const sent = fakeNetwork(apiClient, { [URL]: busyDay(1) });
  await atTime(new Date('2026-12-27T18:00:00Z'), () => runQuery(() => useCheckIns(true, 1)));
  expect(sent[0].params).toMatchObject({ from: '2026-12-25T22:00:00.000Z' });
});

test('a check-in keeps the time the member walked in', async () => {
  fakeNetwork(apiClient, { [URL]: { items: [{ id: 'c1', memberId: 'm1', memberName: 'Ali Hassan', method: 'QR', checkedInAt: '2026-12-26T18:05:00Z' }], totalPages: 1 } });
  expect((await runQuery(() => useCheckIns())).data[0]).toMatchObject({ id: 'c1', memberName: 'Ali Hassan', method: 'QR', checkInTime: '2026-12-26T18:05:00Z' });
  expect((await runQuery(() => useCheckIns(false))).enabled).toBe(false);
});
