import { test, expect } from '@playwright/test';
import apiClient from '../api-client';
import { classesToday } from '../dashboard-stats';
import { useClasses, useCreateClass, useDeleteClass, useUpdateClass, type ClassMutationInput } from '../hooks/useClasses';
import { classCoach, groupByDay } from '../class-form';
import { GYM, fakeNetwork, runMutation, runQuery } from './support';

const URL = `/gyms/${GYM}/classes`;
const YOGA: ClassMutationInput = { name: 'Yoga', trainerId: 't1', capacity: 20, dayOfWeek: 6, startTime: '18:00', endTime: '19:15', isRecurring: true };

async function savedDuration(startTime: string, endTime: string) {
  const sent = fakeNetwork(apiClient);
  await runMutation(useCreateClass, { ...YOGA, startTime, endTime });
  return (sent[0].body as { schedule: { durationMinutes: number } }).schedule.durationMinutes;
}

test('a new class sends its day, start time, length, coach and places', async () => {
  const sent = fakeNetwork(apiClient);
  const { refreshed } = await runMutation(useCreateClass, YOGA);
  expect(sent).toEqual([{
    method: 'POST', url: URL,
    body: {
      name: 'Yoga', trainerId: 't1', capacity: 20, waitlistEnabled: true,
      schedule: { dayOfWeek: 6, startTime: '18:00:00', durationMinutes: 75, isRecurring: true },
    },
  }]);
  expect(refreshed).toEqual([['classes', GYM]]);
});

for (const [start, end, minutes] of [['18:00', '19:00', 60], ['09:15', '10:00', 45], ['23:00', '00:30', 90], ['22:00', '00:00', 120], ['18:00', '18:00', 60]] as const) {
  test(`a class from ${start} to ${end} is saved as ${minutes} minutes`, async () => {
    expect(await savedDuration(start, end)).toBe(minutes);
  });
}

test('start times are sent with seconds, the only form the server reads', async () => {
  const sent = fakeNetwork(apiClient);
  await runMutation(useUpdateClass, { ...YOGA, id: 'c1', startTime: '9:05:30' });
  await runMutation(useUpdateClass, { ...YOGA, id: 'c1', startTime: '' });
  const starts = sent.map((r) => (r.body as { schedule: { startTime: string } }).schedule.startTime);
  expect(starts).toEqual(['09:05:30', '00:00:00']);
  expect(sent[0]).toMatchObject({ method: 'PUT', url: `${URL}/c1` });
});

const row = (extra: object) => ({ id: 'c1', name: 'Yoga', trainerName: 'Sara', capacity: 20, bookedCount: 7, ...extra });

async function shownClass(extra: object) {
  fakeNetwork(apiClient, { [`GET ${URL}`]: { items: [row(extra)] } });
  return (await runQuery(() => useClasses())).data[0];
}

test('a class shows its day, its end time and how many places are taken', async () => {
  expect(await shownClass({ schedule: { dayOfWeek: 'Saturday', startTime: '18:00:00', durationMinutes: 75, isRecurring: true } })).toMatchObject({
    dayOfWeek: 6, startTime: '18:00:00', endTime: '19:15', enrolledCount: 7, capacity: 20, status: 'active', isRecurring: true,
  });
});

test('a class that runs past midnight ends in the small hours', async () => {
  expect((await shownClass({ startTime: '23:30', durationMinutes: 60, dayOfWeek: 4 })).endTime).toBe('00:30');
});

test('full and cancelled classes are told apart', async () => {
  expect((await shownClass({ status: 'Full' })).status).toBe('full');
  expect((await shownClass({ status: 'Cancelled' })).status).toBe('cancelled');
});

test('classes load only when the feature is on; deleting removes that class', async () => {
  const sent = fakeNetwork(apiClient, { [`GET ${URL}`]: [] });
  expect((await runQuery(() => useClasses(false))).enabled).toBe(false);
  expect((await runQuery(() => useClasses(true))).enabled).toBe(true);
  const { refreshed } = await runMutation(useDeleteClass, 'c1');
  expect(sent.at(-1)).toEqual({ method: 'DELETE', url: `${URL}/c1` });
  expect(refreshed).toEqual([['classes', GYM]]);
});

test("\"Today's Schedule\" shows only today's classes, earliest first", () => {
  const week = [
    { name: 'Sat evening', dayOfWeek: 6, startTime: '20:00' }, { name: 'Sun', dayOfWeek: 0, startTime: '08:00' },
    { name: 'Sat morning', dayOfWeek: 6, startTime: '08:00' },
  ];
  expect(classesToday(week, new Date(2026, 11, 26, 9)).map((c) => c.name)).toEqual(['Sat morning', 'Sat evening']);
  expect(classesToday(week, new Date(2026, 11, 27, 0, 10)).map((c) => c.name)).toEqual(['Sun']);
});

const coach = (id: string, status: string) => ({ id, status, name: id }) as never;

test('a new class goes to the coach the form shows: the first approved one, never one still waiting', () => {
  const coaches = [coach('waiting', 'pending_approval'), coach('omar', 'active'), coach('karim', 'active')];
  expect(classCoach('', coaches)).toBe('omar');
  expect(classCoach('karim', coaches)).toBe('karim');
  expect(classCoach('', [coach('waiting', 'pending_approval')])).toBe('');
});

test('classes are grouped by day in week order, the earliest first, and empty days are left out', () => {
  const classes = [{ id: 'b', dayOfWeek: 3, startTime: '18:00:00' }, { id: 'a', dayOfWeek: 0, startTime: '10:00:00' }, { id: 'c', dayOfWeek: 3, startTime: '08:00:00' }] as never;
  expect(groupByDay(classes).map((d) => [d.day, d.classes.map((c) => c.id)])).toEqual([['Sunday', ['a']], ['Wednesday', ['c', 'b']]]);
});
