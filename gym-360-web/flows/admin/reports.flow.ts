import { readFile } from 'node:fs/promises';
import { expect, test } from '../support/admin';
import { ANALYTICS } from '../support/admin-data';
import { button, card, row, warning } from '../support/page';

test('platform numbers come from the server; a failed load does not look like zeros', async ({ page, room, enter }) => {
  await enter('/analytics');
  await expect(card(page, 'Total Members')).toContainText('252');
  await expect(card(page, 'Plan Prices per Month')).toContainText('2,200');
  await room.refuses('GET /admin/analytics', 'Down', 500);
  await page.reload();
  await expect(page.getByText('Failed to load analytics. Please refresh the page.')).toBeVisible();
  await expect(card(page, 'Total Members')).toHaveCount(0);
});

test('churn: the rate, and the gyms at risk with the reason', async ({ page, room, enter }) => {
  await room.answers({
    'GET /admin/analytics/churn': { metrics: { churnRate: 4, churnRateChange: 0, atRiskCount: 1, atRiskChange: 0, avgLifetimeValue: 9000, lifetimeValueChange: 0 }, churnByPlan: [{ plan: 'Pro', rate: 4 }], churnOverTime: [], atRiskGyms: ANALYTICS.atRiskGyms, cohortData: [] },
  });
  await enter('/analytics/churn', 'analyst');
  await expect(card(page, 'Gyms whose subscription ended')).toContainText('4%');
  await expect(row(page, 'Gold House')).toContainText('No visits for 10 days');
  await expect(page.getByText(/sample data/)).toHaveCount(0);
});

test('the gym report downloads as a sheet Excel can read', async ({ page, enter }) => {
  await enter('/reports');
  await expect(row(page, 'Gold House')).toContainText('212');
  const [file] = await Promise.all([page.waitForEvent('download'), button(page, /Export CSV/).click()]);
  expect(file.suggestedFilename()).toMatch(/^gym-report-\d{4}-\d{2}-\d{2}\.csv$/);
  const text = await readFile(await file.path(), 'utf8');
  expect(text.charCodeAt(0)).toBe(0xfeff);
  expect(text.slice(1).split('\n')).toEqual(['Gym,City,Plan,Members,Trainers,Plan Price per Month (EGP),Payment,Status', 'Gold House,Cairo,Pro,212,9,1500,overdue,active', 'Silver House,Giza,Starter,40,9,700,paid,suspended']);
});

test('a report that could not be read is not an empty one', async ({ page, room, enter }) => {
  await room.refuses('GET /admin/gyms/plans', 'Down', 500);
  await enter('/reports');
  await expect(warning(page, 'Could not load the gyms for this report.')).toBeVisible();
  await expect(page.getByText('No gyms to report on yet.')).toHaveCount(0);
});

test('churn: what is not measured yet is a dash, not a zero', async ({ page, room, enter }) => {
  const nothing = { churnRate: 0, churnRateChange: 0, atRiskCount: 0, atRiskChange: 0, avgLifetimeValue: 0, lifetimeValueChange: 0 };
  await room.answers({ 'GET /admin/analytics/churn': { metrics: nothing, churnByPlan: [], churnOverTime: [], atRiskGyms: [], cohortData: [] } });
  await enter('/analytics/churn');
  await expect(card(page, 'Gyms whose subscription ended')).toContainText('0%');
  await expect(card(page, 'Avg. Lifetime Value')).toContainText('—');
  await expect(page.locator('main')).toContainText('Which gyms are at risk is not measured yet.');
});

test('the exercise library lists the shared exercises and filters by muscle', async ({ page, room, enter }) => {
  const exercise = { id: 'e1', name: 'Squat', nameAr: 'سكوات', muscleGroups: ['Legs'], equipment: 'Barbell', category: 'Strength', demoMediaUrl: 'https://x.com/v', isActive: true };
  await room.answers({ 'GET /training/exercises': { items: [exercise, { ...exercise, id: 'e2', name: 'Bench press', nameAr: null, muscleGroups: ['Chest'], demoMediaUrl: null }] } });
  await enter('/content');
  await expect(page.getByText('Exercise library with 2 exercises')).toBeVisible();
  await expect(row(page, 'Squat')).toContainText('سكوات');
  await expect(button(page, 'Open demo for Bench press')).toBeDisabled();
  await page.locator('main select').first().selectOption('Legs');
  await expect(row(page, 'Bench press')).toHaveCount(0);
});
