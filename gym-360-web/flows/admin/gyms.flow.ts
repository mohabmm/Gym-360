import type { Page } from '@playwright/test';
import { expect, test } from '../support/admin';
import { NEW_GYM, OWNER } from '../support/admin-data';
import { button, dialog, field, row } from '../support/page';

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
