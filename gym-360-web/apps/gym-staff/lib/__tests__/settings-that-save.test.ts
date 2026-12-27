import { test, expect } from '@playwright/test';
import { DEFAULT_HOURS } from '@gym360/ui';
import { addAmenity, amenityChoices, COMMON_AMENITIES, hasAmenity, toggleAmenity } from '../amenities';
import apiClient from '../api-client';
import { useAddExercise, useExercises } from '../hooks/useExercises';
import { useUpdateGym } from '../hooks/useGym';
import { useOperatingHours, useSaveOperatingHours } from '../hooks/useOperatingHours';
import { DESK, GYM, fakeNetwork, runMutation, runQuery } from './support';

const HOURS = `/gyms/${GYM}/operating-hours`;

test('opening hours come from the gym, and a gym that saved none is not shown as open all day', async () => {
  fakeNetwork(apiClient, { [`GET ${HOURS}`]: [{ dayOfWeek: 'Friday', openTime: '14:00', closeTime: '23:30', isClosed: false }] });
  const { data } = await runQuery(useOperatingHours);
  expect(data[5]).toEqual({ day: 'Friday', openTime: '14:00', closeTime: '23:30', is24Hour: false, isClosed: false });
  fakeNetwork(apiClient, { [`GET ${HOURS}`]: [] });
  expect((await runQuery(useOperatingHours)).data).toBeNull();
});

test('saving the week sends all seven days, an all-day one from midnight to midnight', async () => {
  const sent = fakeNetwork(apiClient);
  const week = DEFAULT_HOURS.map((d) => ({ ...d, is24Hour: d.day === 'Sunday', isClosed: d.day === 'Friday' }));
  const { refreshed } = await runMutation(useSaveOperatingHours, week);
  const { hours } = sent[0].body as { hours: object[] };
  expect([sent[0].method, sent[0].url, hours.length]).toEqual(['PUT', HOURS, 7]);
  expect(hours[0]).toEqual({ dayOfWeek: 'Sunday', openTime: '00:00', closeTime: '23:59', isClosed: false });
  expect(hours[5]).toEqual({ dayOfWeek: 'Friday', openTime: '06:00', closeTime: '23:00', isClosed: true });
  expect(refreshed).toEqual([['operating-hours', GYM]]);
});

test('saving the amenities sends them alone, so the name and address stay as they are', async () => {
  const sent = fakeNetwork(apiClient);
  await runMutation(useUpdateGym, { amenities: ['Pool'] });
  expect(sent).toEqual([{ method: 'PUT', url: `/gyms/${GYM}`, body: { amenities: ['Pool'] } }]);
});

test('an amenity is ticked, unticked and added once, whatever the capitals', () => {
  expect(toggleAmenity(['Pool'], 'Sauna')).toEqual(['Pool', 'Sauna']);
  expect(toggleAmenity(['pool', 'Sauna'], 'Pool')).toEqual(['Sauna']);
  expect([hasAmenity(['wifi'], 'WiFi'), hasAmenity([], 'WiFi')]).toEqual([true, false]);
  expect(addAmenity(['Pool'], '  Cafe ')).toEqual(['Pool', 'Cafe']);
  expect([addAmenity(['Pool'], 'POOL'), addAmenity(['Pool'], ' '), addAmenity([], 'wifi')]).toEqual([['Pool'], ['Pool'], ['WiFi']]);
});

test("the form lists the common amenities, then the gym's own", () => {
  const labels = amenityChoices(['Cafe', 'pool']).map((a) => a.label);
  expect(labels).toHaveLength(COMMON_AMENITIES.length + 1);
  expect(labels.at(-1)).toBe('Cafe');
});

test("the exercises are the server's: the shared library and the gym's own", async () => {
  const squat = { id: 'e1', name: 'Squat', nameAr: null, muscleGroups: ['Legs'], equipment: 'Barbell', category: 'Strength', scope: 'Global' };
  const sent = fakeNetwork(apiClient, { 'GET /training/exercises': { items: [squat, { ...squat, id: 'e2', scope: 'GymSpecific' }] } });
  const { data } = await runQuery(useExercises);
  expect(data.map((e) => [e.id, e.nameAr, e.isCustom])).toEqual([['e1', '', false], ['e2', '', true]]);
  expect(sent[0].params).toMatchObject({ gymId: GYM, page: 1 });
});

test("a custom exercise is saved for this gym only", async () => {
  const sent = fakeNetwork(apiClient, { 'POST /training/exercises': 'e9' });
  const sled = { name: ' Sled push ', nameAr: '', muscleGroup: 'Legs', equipment: 'Other', category: 'Strength' };
  const { refreshed } = await runMutation(useAddExercise, sled);
  expect(sent[0].body).toEqual({
    name: 'Sled push', nameAr: null, muscleGroups: ['Legs'], equipment: 'Other', category: 'Strength', scope: 'GymSpecific', gymId: GYM, createdBy: DESK.id,
  });
  expect(refreshed).toEqual([['exercises', GYM]]);
});
