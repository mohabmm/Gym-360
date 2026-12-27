import { readdirSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { test, expect } from '@playwright/test';
import { apiClient, DEFAULT_HOURS, mapOperatingHours } from '@gym360/ui';
import { fakeNetwork } from '../../../../test-support/hooks';
import { fetchGymSettings, mapSeasonal, mapSections, newSeasonalOverride, NOSHOW_ACTIONS, sameOverrides } from '../gym-settings';

test('a gym with nothing saved starts at 6:00 to 23:00 every day', () => {
  expect(DEFAULT_HOURS).toHaveLength(7);
  expect(DEFAULT_HOURS[6]).toEqual({ day: 'Saturday', openTime: '06:00', closeTime: '23:00', is24Hour: false, isClosed: false });
  expect([mapOperatingHours([]), mapOperatingHours(null), mapSections([]), mapSections(null), mapSeasonal([]), mapSeasonal(null)]).toEqual([null, null, null, null, null, null]);
});

const hours = (dayOfWeek: string, openTime: string, closeTime: string, isClosed = false) => ({ dayOfWeek, openTime, closeTime, isClosed });

test('saved hours land on their own day; days with nothing saved keep the usual hours', () => {
  const week = mapOperatingHours([hours('Friday', '14:00:00', '23:30:00'), hours('Monday', '', '', true)])!;
  expect(week[5]).toMatchObject({ day: 'Friday', openTime: '14:00', closeTime: '23:30', isClosed: false, is24Hour: false });
  expect(week[1]).toMatchObject({ day: 'Monday', openTime: '06:00', closeTime: '23:00', isClosed: true });
  expect(week[0]).toEqual(DEFAULT_HOURS[0]);
});

test('open round the clock is recognised in both ways it is saved', () => {
  const allDay = (open: string, close: string) => mapOperatingHours([hours('Sunday', open, close)])![0].is24Hour;
  expect([allDay('00:00', '23:59'), allDay('00:00', '00:00'), allDay('00:00', '22:00'), allDay('06:00', '23:59')]).toEqual([true, true, false, false]);
});

test('only floors that are active are ticked', () => {
  const floor = (sectionType: string, isActive: boolean) => ({ id: 'x', sectionType, name: null, isActive });
  expect(mapSections([floor('Womens', true), floor('Mens', false), floor('Kids', true)])).toEqual({ Mens: false, Womens: true, Mixed: false });
});

const fridayNight = { dayOfWeek: 'Friday', openTime: '20:00', closeTime: '02:00', isClosed: false };
const ramadan = { id: 's1', name: 'Ramadan', startDate: '2027-02-08', endDate: '2027-03-09', isActive: true, daySchedules: [fridayNight] };

test('the opening hours the gym set for Ramadan are kept when the list is read', () => {
  expect(mapSeasonal([ramadan])).toEqual([ramadan]);
  expect(newSeasonalOverride(new Date(2027, 0, 1)).daySchedules).toEqual([]);
});

test('walking through the special hours without changing them is not a change', () => {
  const renamed = { ...ramadan, name: 'Ramadan 2027' };
  const otherHours = { ...ramadan, daySchedules: [{ ...fridayNight, closeTime: '03:00' }] };
  expect([sameOverrides([ramadan], [{ ...ramadan }]), sameOverrides([ramadan], [renamed]), sameOverrides([ramadan], [otherHours]), sameOverrides([ramadan], [])])
    .toEqual([true, false, false, false]);
});

const SERVER_ACTIONS = path.resolve(__dirname, '../../../../../src/Modules/Gyms/GymApp.Modules.Gyms.Domain/Enums/NoshowAction.cs');

test('every action offered for repeated no-shows is one the server knows, and none is left out', () => {
  const known = [...readFileSync(SERVER_ACTIONS, 'utf8').matchAll(/^\s+(\w+) = \d+/gm)].map((m) => m[1]);
  expect(NOSHOW_ACTIONS.map((a) => a.value)).toEqual(known);
});

test('the settings of one gym are read together', async () => {
  const policy = { cancellationWindowHours: 12, noshowThreshold: 2, noshowWindowDays: 14, noshowAction: 'NotifyTrainer' };
  const sent = fakeNetwork(apiClient, { 'GET /gyms/g1/session-policy': policy, 'GET /gyms/g1/seasonal-hours': [{ ...ramadan, extra: 1 }], 'GET /gyms/g1/operating-hours': [hours('Sunday', '08:00', '20:00')] });
  const settings = await fetchGymSettings('g1');
  expect([settings.policy, settings.seasonal, settings.sections, settings.hours?.[0].openTime]).toEqual([policy, [ramadan], null, '08:00']);
  expect(sent.map((r) => r.url).sort()).toEqual(['/gyms/g1/operating-hours', '/gyms/g1/seasonal-hours', '/gyms/g1/sections', '/gyms/g1/session-policy']);
});

test('a new special-hours period starts today on the admin\'s clock, even just after midnight', () => {
  expect(newSeasonalOverride(new Date(2027, 0, 1, 0, 20))).toMatchObject({ startDate: '2027-01-01', endDate: '2027-01-01', isActive: true });
});

/** Every page of the site, as source. */
const siteCode = (folder: string) =>
  readdirSync(path.resolve(__dirname, '../..', folder), { recursive: true, encoding: 'utf8' })
    .filter((f) => /\.tsx?$/.test(f)).map((f) => readFileSync(path.resolve(__dirname, '../..', folder, f), 'utf8')).join('\n');

// The support page and the "daily active users" chart showed invented tickets and numbers as if they were real.
test('no page of the super admin shows made-up people, tickets or numbers', () => {
  for (const folder of ['app', 'components']) expect(siteCode(folder)).not.toMatch(/mock-data|FALLBACK_|Daily Active Users/);
});
