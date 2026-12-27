import { readFile } from 'node:fs/promises';
import type { Page } from '@playwright/test';
import { expect, test } from '../support/admin';
import { GOLD, goldHousePage, NEW_GYM, OWNER } from '../support/admin-data';
import { page as listPage } from '../support/pages';
import { button, dialog, field, row, warning } from '../support/page';

test('gyms can be filtered by state and city, and found by name', async ({ page, enter }) => {
  await enter('/gyms');
  await expect(page.getByText('2 gyms across Egypt')).toBeVisible();
  await expect(row(page, 'Gold House')).toContainText('212');
  await page.locator('main select').first().selectOption('suspended');
  await expect(row(page, 'Silver House')).toBeVisible();
  await expect(row(page, 'Gold House')).toHaveCount(0);
  await page.locator('main select').first().selectOption('all');
  await page.locator('main select').nth(1).selectOption('Cairo');
  await expect(row(page, 'Silver House')).toHaveCount(0);
});

test('gyms are found by the plan they are on and by when they joined; each shows what it pays', async ({ page, enter }) => {
  await enter('/gyms');
  await expect(row(page, 'Gold House')).toContainText('1,500');
  await page.locator('main select').nth(2).selectOption('Starter');
  await expect(row(page, 'Silver House')).toContainText('700');
  await expect(row(page, 'Gold House')).toHaveCount(0);
  await page.locator('main select').nth(2).selectOption('all');
  await button(page, /Select date range/).click();
  await button(page, 'Last year').click();
  await expect(row(page, 'Gold House')).toBeVisible();
  await button(page, 'Clear date').click();
  await expect(button(page, /Select date range/)).toBeVisible();
});

test('the list is sorted by a column, and a gym opens from its row', async ({ page, room, enter }) => {
  await room.answers(goldHousePage());
  await enter('/gyms');
  await page.getByRole('columnheader', { name: 'Members' }).click();
  await expect(page.getByRole('row').nth(1)).toContainText('Gold House');
  await page.getByRole('columnheader', { name: 'Members' }).click();
  await expect(page.getByRole('row').nth(1)).toContainText('Silver House');
  await row(page, 'Gold House').click();
  await expect(page).toHaveURL(/\/gyms\/g1$/);
});

test('more gyms than fit are read page by page', async ({ page, room, enter }) => {
  await room.answers({ 'GET /gyms': listPage(Array.from({ length: 12 }, (_, i) => ({ ...GOLD, id: `n${i}`, name: `House ${i + 1}` }))) });
  await enter('/gyms');
  await expect(page.locator('main')).toContainText('Showing 10 of 12 results');
  const [back, next] = [page.locator('main button:has(svg.lucide-chevron-left)'), page.locator('main button:has(svg.lucide-chevron-right)')];
  await expect(back).toBeDisabled();
  await next.click();
  await expect(page.locator('main')).toContainText('Page 2 of 2');
  await expect(row(page, 'House 12')).toBeVisible();
  await expect(next).toBeDisabled();
  await back.click();
  await expect(row(page, 'House 12')).toHaveCount(0);
  const [file] = await Promise.all([page.waitForEvent('download'), button(page, 'Export').click()]);
  expect(await readFile(await file.path(), 'utf8')).toContain('House 12');
});

test('gyms that cannot be read are not "no gyms"', async ({ page, room, enter }) => {
  await room.refuses('GET /gyms', 'Down', 500);
  await enter('/gyms');
  await expect(warning(page, 'Failed to load gyms.')).toBeVisible();
  await expect(page.locator('main')).not.toContainText('0 gyms');
});

test('a gym is added for an existing owner; a refusal is shown in the form', async ({ page, room, enter }) => {
  await room.refuses('POST /gyms', 'This owner has reached their gym limit');
  await enter('/gyms');
  await button(page, /Add Gym/).click();
  const window = dialog(page, 'Add Gym');
  await field(window, 'Gym Name').fill('New House');
  await field(window, 'City').fill('Mansoura');
  await expect(button(window, 'Create Gym')).toBeDisabled();
  await field(window, 'Owner').selectOption(OWNER.id);
  await button(window, 'Create Gym').click();
  await expect(window).toContainText('This owner has reached their gym limit');
  await room.answers({ 'POST /gyms': 'g9' });
  await button(window, 'Create Gym').click();
  await expect(window).toHaveCount(0);
  expect(await room.bodySent('POST /gyms')).toMatchObject({ ownerId: 'u1', name: 'New House', address: { city: 'Mansoura' }, contact: { email: 'samy@x.com' } });
});

const approve = async (page: Page) => {
  await button(page, /Approve/).click();
  await field(dialog(page, 'Approve Bronze House'), 'Assign Plan').selectOption('starter');
  await button(dialog(page, 'Approve Bronze House'), 'Approve & Create').click();
};

test('a new gym is approved and put on the chosen plan', async ({ page, room, enter }) => {
  await room.answers({ 'POST /admin/gyms/g3/approve': {}, 'PUT /admin/gyms/g3/subscription/plan': {} });
  await enter('/gyms/onboarding');
  await expect(page.getByText('1 pending approval requests')).toBeVisible();
  await expect(page.locator('main')).toContainText('Tarek Aly');
  await button(page, /Approve/).click();
  await expect(dialog(page, 'Approve Bronze House')).toContainText('No email is sent. Tell Tarek Aly yourself');
  await button(dialog(page, 'Approve Bronze House'), 'Cancel').click();
  await approve(page);
  await expect(dialog(page, 'Approve Bronze House')).toHaveCount(0);
  await room.sent('POST /admin/gyms/g3/approve');
  expect(await room.bodySent('PUT /admin/gyms/g3/subscription/plan')).toEqual({ planId: 'starter', reason: 'Onboarding approval' });
});

test('a gym someone else already approved is not approved twice', async ({ page, room, enter }) => {
  await room.refuses('POST /admin/gyms/g3/approve', 'Not pending', 409, 'Gyms.NotPendingApproval');
  await enter('/gyms/onboarding');
  await approve(page);
  await expect(page.getByText(/"Bronze House" is no longer pending/)).toBeVisible();
  expect(await room.calls('PUT /admin/gyms/g3/subscription/plan')).toEqual([]);
});

test('rejecting a gym needs a reason, which is sent', async ({ page, room, enter }) => {
  await room.answers({ 'POST /admin/gyms/g3/reject': {}, 'GET /gyms/pending': [NEW_GYM] });
  await enter('/gyms/onboarding');
  await button(page, /Reject/).click();
  const window = dialog(page, 'Reject Bronze House');
  await expect(button(window, 'Reject Application')).toBeDisabled();
  await window.getByRole('textbox').fill('No commercial register');
  await button(window, 'Reject Application').click();
  await expect(window).toHaveCount(0);
  expect(await room.bodySent('POST /admin/gyms/g3/reject')).toEqual({ reason: 'No commercial register' });
});

test('a gym approved while its plan was refused is reported so: the admin must set the plan', async ({ page, room, enter }) => {
  await room.answers({ 'POST /admin/gyms/g3/approve': {} });
  await room.refuses('PUT /admin/gyms/g3/subscription/plan', 'The plan is switched off');
  await enter('/gyms/onboarding');
  await approve(page);
  await expect(warning(page, 'Bronze House is approved, but its plan was not set (The plan is switched off).')).toBeVisible();
  await expect(dialog(page, 'Approve Bronze House')).toHaveCount(0);
  await button(page, 'Dismiss').click();
  await expect(warning(page, 'Bronze House')).toHaveCount(0);
});

test('a refused approval is said in the window, and the gym starts on Pro unless another plan is picked', async ({ page, room, enter }) => {
  await room.refuses('POST /admin/gyms/g3/approve', 'The owner is suspended');
  await enter('/gyms/onboarding');
  await button(page, /Approve/).click();
  const window = dialog(page, 'Approve Bronze House');
  await expect(field(window, 'Assign Plan')).toHaveValue('pro');
  await button(window, 'Approve & Create').click();
  await expect(window.getByRole('alert')).toHaveText('The owner is suspended');
  await room.answers({ 'POST /admin/gyms/g3/approve': {}, 'PUT /admin/gyms/g3/subscription/plan': {}, 'GET /gyms/pending': [] });
  await button(window, 'Approve & Create').click();
  await expect(page.getByText('No pending gym applications.')).toBeVisible();
  expect(await room.bodySent('PUT /admin/gyms/g3/subscription/plan')).toMatchObject({ planId: 'pro' });
});

test('a reason typed for one gym is not offered for the next', async ({ page, room, enter }) => {
  await room.answers({ 'GET /gyms/pending': [NEW_GYM, { ...NEW_GYM, id: 'g4', name: 'Iron House' }] });
  await room.refuses('POST /admin/gyms/g4/reject', 'Not pending', 409, 'Gyms.NotPendingApproval');
  await enter('/gyms/onboarding');
  await button(page, /Reject/).first().click();
  await dialog(page, 'Reject Bronze House').getByRole('textbox').fill('No commercial register');
  await button(dialog(page, 'Reject Bronze House'), 'Cancel').click();
  await button(page, /Reject/).last().click();
  const window = dialog(page, 'Reject Iron House');
  await expect(window.getByRole('textbox')).toHaveValue('');
  await window.getByRole('textbox').fill('A copy');
  await button(window, 'Reject Application').click();
  await expect(warning(page, '"Iron House" is no longer pending')).toBeVisible();
});

test('waiting gyms that cannot be read are not "all caught up"', async ({ page, room, enter }) => {
  await room.refuses('GET /gyms/pending', 'Down', 500);
  await enter('/gyms/onboarding');
  await expect(warning(page, 'Could not load the gyms waiting for approval.')).toBeVisible();
  await expect(page.getByText('All caught up!')).toHaveCount(0);
});
