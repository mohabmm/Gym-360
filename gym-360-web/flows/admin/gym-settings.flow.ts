import type { Page } from '@playwright/test';
import { expect, test } from '../support/admin';
import { goldHousePage } from '../support/admin-data';
import { button, field } from '../support/page';

const HOURS = 'GET /gyms/g1/operating-hours';
const POLICY = { gymId: 'g1', cancellationWindowHours: 12, noshowThreshold: 2, noshowWindowDays: 14, noshowAction: 'NotifyTrainer' };
const EID = { id: 'e1', name: 'Eid', startDate: '2027-03-10', endDate: '2027-03-12', isActive: true, daySchedules: [] };
const FRIDAY = { dayOfWeek: 'Friday', openTime: '14:00:00', closeTime: '22:00:00', isClosed: false };
const saved = {
  [HOURS]: [FRIDAY],
  'GET /gyms/g1/sections': [{ id: 's1', sectionType: 'Womens', name: null, isActive: true }],
  'GET /gyms/g1/seasonal-hours': [EID],
  'GET /gyms/g1/session-policy': POLICY,
};

test.beforeEach(async ({ room }) => {
  await room.answers({ ...goldHousePage(), ...saved });
});

const openSettings = async (page: Page) => {
  await button(page, 'Settings').last().click();
};
const save = (page: Page, card: string) =>
  button(page.locator('section').filter({ has: page.getByRole('heading', { name: card }) }), 'Save');

// Before, the page opened on made-up hours and rules: one Save then wiped the gym's own.
test('settings that did not load cannot be saved over; trying again brings the real ones', async ({ page, room, enter }) => {
  await room.refuses(HOURS, 'Down', 500);
  await enter('/gyms/g1');
  await openSettings(page);
  await expect(page.getByRole('alert')).toContainText("Could not load this gym's settings, so they cannot be changed now.");
  await expect(button(page, 'Save')).toHaveCount(0);
  await room.answers({ [HOURS]: [FRIDAY] });
  await button(page, 'Try again').click();
  await expect(page.getByLabel('Friday opens')).toHaveValue('14:00');
});

test('a day is closed and another opened round the clock; the other days stay as they were', async ({ page, room, enter }) => {
  await room.answers({ 'PUT /gyms/g1/operating-hours': null });
  await enter('/gyms/g1');
  await openSettings(page);
  await page.getByRole('group', { name: 'Friday' }).getByLabel('Closed').check();
  await expect(page.getByLabel('Friday opens')).toBeDisabled();
  await page.getByRole('group', { name: 'Sunday' }).getByLabel('24h').check();
  await page.getByLabel('Monday closes').fill('21:30');
  await save(page, 'Operating Hours').click();
  await expect(page.getByText('Operating hours saved')).toBeVisible();
  const { hours } = (await room.bodySent('PUT /gyms/g1/operating-hours')) as { hours: { dayOfWeek: string }[] };
  const day = (name: string) => hours.find((h) => h.dayOfWeek === name);
  expect([day('Friday'), day('Sunday'), day('Monday')]).toEqual([
    { dayOfWeek: 'Friday', openTime: '14:00', closeTime: '22:00', isClosed: true },
    { dayOfWeek: 'Sunday', openTime: '00:00', closeTime: '23:59', isClosed: false },
    { dayOfWeek: 'Monday', openTime: '06:00', closeTime: '21:30', isClosed: false },
  ]);
});

test('the no-show rules open as saved and are sent together', async ({ page, room, enter }) => {
  await room.answers({ 'PUT /gyms/g1/session-policy': null });
  await enter('/gyms/g1');
  await openSettings(page);
  await expect(field(page, 'No-show Window')).toHaveValue('14');
  await expect(field(page, 'Action on Threshold')).toHaveValue('NotifyTrainer');
  await field(page, 'No-show Threshold').fill('4');
  await field(page, 'No-show Window').fill('20');
  await save(page, 'Session Policy').click();
  await expect(page.getByText('Session policy saved')).toBeVisible();
  expect(await room.bodySent('PUT /gyms/g1/session-policy')).toEqual({ cancellationWindowHours: 12, noshowThreshold: 4, noshowWindowDays: 20, noshowAction: 'NotifyTrainer' });
});

test("the gym's floors open as saved; opening one more keeps the first", async ({ page, room, enter }) => {
  await room.answers({ 'PUT /gyms/g1/sections': null });
  await enter('/gyms/g1');
  await openSettings(page);
  await expect(page.getByRole('checkbox', { name: /Women's Floor/ })).toBeChecked();
  await expect(page.getByRole('checkbox', { name: /^Men's Floor/ })).not.toBeChecked();
  await page.getByRole('checkbox', { name: /Mixed Floor/ }).check();
  await save(page, 'Gym Sections').click();
  await expect(page.getByText('Sections saved')).toBeVisible();
  expect(await room.bodySent('PUT /gyms/g1/sections')).toEqual({ sections: ['Womens', 'Mixed'] });
});

test('special hours: a day is moved, then the period is removed', async ({ page, room, enter }) => {
  await room.answers({ 'PUT /gyms/g1/seasonal-hours': null });
  await enter('/gyms/g1');
  await openSettings(page);
  const firstDay = page.locator('input[type=date]').first();
  await firstDay.fill('2027-03-09');
  await firstDay.blur();
  await expect(page.getByText('Override saved')).toBeVisible();
  expect(await room.bodySent('PUT /gyms/g1/seasonal-hours')).toEqual({ overrides: [{ ...EID, startDate: '2027-03-09' }] });
  await button(page, 'Remove').click();
  await expect(page.getByText('No seasonal overrides configured.')).toBeVisible();
  await expect(page.getByText('Override removed')).toBeVisible();
  expect(await room.bodySent('PUT /gyms/g1/seasonal-hours')).toEqual({ overrides: [] });
});
