import type { Page } from '@playwright/test';
import { answerBox, button, dialog, field } from '../support/page';
import { expect, test } from '../support/staff';
import { TEMPLATE } from '../support/staff-data';

const NEW_PLAN = 'POST /billing/plans';
const PLAN_1 = 'PUT /billing/plans/plan1';
const TPL_1 = 'PUT /billing/package-templates/tpl1';

const openTab = async (page: Page, tab: 'Plans' | 'Packages') => button(page, tab).click();

test('a new membership plan: 30 days unless changed, and saved once however often "Save" is pressed', async ({ page, room, enter }) => {
  await room.answers({ [NEW_PLAN]: 'plan2' });
  await enter('manager', '/billing');
  await openTab(page, 'Plans');
  await button(page, /New Plan/).click();
  const window = dialog(page, 'New Plan');
  await field(window, 'Name').fill('Student');
  await field(window, 'Price').fill('500');
  await expect(window.getByRole('checkbox')).toHaveCount(0);
  await button(window, 'Save').dblclick();
  await expect(page.getByText('Plan created.')).toBeVisible();
  await expect(window).toHaveCount(0);
  const saved = await room.calls(NEW_PLAN);
  expect(saved.map((c) => c.body)).toEqual([{ gymId: 'gym-1', name: 'Student', durationDays: 30, price: 500, features: [] }]);
});

test('a plan is taken off sale after a question; a refusal says why', async ({ page, room, enter }) => {
  await room.refuses(PLAN_1, 'Still used by an offer');
  await enter('manager', '/billing');
  await openTab(page, 'Plans');
  const asked = answerBox(page);
  await button(page, /Deactivate/).click();
  await expect(page.getByText('Still used by an offer')).toBeVisible();
  expect(asked[0]).toContain('Existing members keep their plan');
  expect(await room.bodySent(PLAN_1)).toEqual({ isActive: false });
});

test('a package keeps its days when edited; more than 730 is stopped instead of becoming "no limit"', async ({ page, room, enter }) => {
  await room.answers({ [TPL_1]: {} });
  await enter('manager', '/billing');
  await openTab(page, 'Packages');
  await button(page, /Edit/).click();
  const window = dialog(page, 'Edit Template');
  await expect(field(window, 'Valid (days)')).toHaveValue('60');
  await field(window, 'Valid (days)').fill('800');
  await button(window, 'Save').click();
  await expect(page.getByText(/Valid days must be from 1 to 730/)).toBeVisible();
  expect(await room.calls(TPL_1)).toEqual([]);
  await field(window, 'Valid (days)').fill('730');
  await button(window, 'Save').click();
  await expect(page.getByText('Template updated.')).toBeVisible();
  expect(await room.bodySent(TPL_1)).toEqual({ name: '12 sessions', sessionCount: 12, pricePerSession: 250, validityDays: 730 });
});

test('a package with the days left empty has no limit', async ({ page, room, enter }) => {
  await room.answers({ [TPL_1]: {}, 'GET /billing/package-templates': [{ ...TEMPLATE, validityDays: null }] });
  await enter('manager', '/billing');
  await openTab(page, 'Packages');
  await expect(page.getByText('No limit')).toBeVisible();
  await button(page, /Edit/).click();
  await button(dialog(page, 'Edit Template'), 'Save').click();
  await expect(page.getByText('Template updated.')).toBeVisible();
  expect(await room.bodySent(TPL_1)).toMatchObject({ validityDays: null });
});

test('a hidden package is marked, and can be shown to members again', async ({ page, room, enter }) => {
  await room.answers({ [TPL_1]: {}, 'GET /billing/package-templates': [{ ...TEMPLATE, isActive: false }] });
  await enter('manager', '/billing');
  await openTab(page, 'Packages');
  await expect(page.getByText('Hidden from members')).toBeVisible();
  await expect(button(page, /Deactivate/)).toHaveCount(0);
  await button(page, 'Show to members').click();
  await expect(page.getByText('"12 sessions" is visible to members again.')).toBeVisible();
  expect(await room.bodySent(TPL_1)).toEqual({ isActive: true });
});
