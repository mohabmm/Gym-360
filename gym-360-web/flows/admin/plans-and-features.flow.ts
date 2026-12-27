import { expect, test } from '../support/admin';
import { CHAT_FLAG, flagPage } from '../support/admin-data';
import { button, dialog, field, row } from '../support/page';

const FLAG = '/admin/feature-flags/gyms/g1';
const GOLD_FLAGS = {
  gymId: 'g1', name: 'Gold House', presetCode: 'business',
  flags: [{ feature: CHAT_FLAG, enabled: false, source: 'override', hasOverride: true, presetValue: true, reason: null, updatedAtUtc: null }],
};

test('deleting a plan only switches it off, and the admin is told that gyms on it keep it', async ({ page, room, enter }) => {
  await room.refuses('DELETE /admin/plans/pro', 'The specified membership plan was not found.', 404, 'Billing.PlanNotFound');
  await enter('/plans');
  await button(page, 'Delete Pro').click();
  const window = dialog(page, 'Delete Plan');
  await expect(window).toContainText('Pro will be switched off, so no gym can be put on it any more. Gyms already on it keep it.');
  await button(window, 'Delete').click();
  await expect(page.getByRole('alert').filter({ hasText: 'was not found' })).toBeVisible();
  await button(page, 'Dismiss').click();
  await expect(window).toBeVisible();
  await room.answers({ 'DELETE /admin/plans/pro': null });
  await button(window, 'Delete').click();
  await expect(window).toHaveCount(0);
});

test("a plan's new price and limits are saved; its code cannot change", async ({ page, room, enter }) => {
  await room.answers({ 'PUT /admin/plans/pro': {} });
  await enter('/plans');
  await button(page, 'Edit Pro').click();
  const window = dialog(page, 'Edit Plan');
  await expect(field(window, 'Plan Code')).toBeDisabled();
  await field(window, 'Monthly Price').fill('1800');
  await field(window, 'Member Limit').fill('600');
  await button(window, 'Save Changes').click();
  await expect(window).toHaveCount(0);
  expect(await room.bodySent('PUT /admin/plans/pro')).toMatchObject({ name: 'Pro', monthlyPrice: 1800, memberLimit: 600 });
});

test('a feature switched for a plan waits to be deployed', async ({ page, room, enter }) => {
  await room.answers({ 'PUT /admin/plans/starter/features/f1': {}, 'POST /admin/deploy/all': {} });
  await enter('/plans');
  await button(page, 'Toggle Data import').first().click();
  await expect(page.getByText('1 pending changes need to be deployed to take effect')).toBeVisible();
  expect(await room.bodySent('PUT /admin/plans/starter/features/f1')).toEqual({ isEnabled: true, limitValue: null });
  await button(page, /Deploy Now/).click();
  await button(dialog(page, 'Deploy Configuration Changes'), 'Deploy Now').click();
  await expect(page.getByText(/pending changes need to be deployed/)).toHaveCount(0);
  await room.sent('POST /admin/deploy/all');
});

test('a switch the server refuses does not count as a change', async ({ page, room, enter }) => {
  await room.refuses('PUT /admin/plans/starter/features/f1', 'Starter cannot have this');
  await enter('/plans');
  await button(page, 'Toggle Data import').first().click();
  await expect(page.getByRole('alert').filter({ hasText: 'Starter cannot have this' })).toBeVisible();
  await expect(page.getByText(/pending changes need to be deployed/)).toHaveCount(0);
});

test('subscriptions: each plan with its price, and a new plan can be made', async ({ page, room, enter }) => {
  await room.answers({ 'POST /admin/plans': 'new' });
  await enter('/subscriptions');
  await expect(page.locator('main')).toContainText('1,500');
  await expect(row(page, 'Gold House')).toContainText('overdue');
  await button(page, /Create Plan/).click();
  const window = dialog(page, 'Create Plan');
  await expect(button(window, 'Create Plan')).toBeDisabled();
  for (const [label, value] of [['Plan Name', 'Mini'], ['Plan Code', 'mini'], ['Monthly Price', '300'], ['Max Members', '50']]) await field(window, label).fill(value);
  await button(window, 'Create Plan').click();
  await expect(window).toHaveCount(0);
  expect(await room.bodySent('POST /admin/plans')).toMatchObject({ code: 'mini', name: 'Mini', monthlyPrice: 300, memberLimit: 50 });
});

test('turning one feature on for one gym says who is affected, and is saved for that gym only', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${FLAG}`]: GOLD_FLAGS, [`PUT ${FLAG}/overrides/communication.chat`]: {} });
  await enter('/feature-flags');
  await page.getByRole('link', { name: 'Gold House' }).click();
  await expect(page).toHaveURL(/\/feature-flags\/gyms\/g1$/);
  await page.getByRole('switch', { name: 'Chat' }).click();
  const window = dialog(page, 'Change this flag for this gym?');
  await expect(window).toContainText('“Chat” will be turned ON for Gold House only');
  await button(window, 'Confirm').click();
  await expect(page.getByRole('status')).toContainText('Saved.');
  expect(await room.bodySent(`PUT ${FLAG}/overrides/communication.chat`)).toEqual({ enabled: true, reason: null });
});

test('going back to the preset removes the exception', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${FLAG}`]: GOLD_FLAGS, [`DELETE ${FLAG}/overrides/communication.chat`]: {} });
  await enter('/feature-flags/gyms/g1');
  await button(page, /Reset to preset/).click();
  await button(dialog(page, 'Reset to preset?'), 'Confirm').click();
  await room.sent(`DELETE ${FLAG}/overrides/communication.chat`);
});

test('several gyms move to a preset together', async ({ page, room, enter }) => {
  await room.answers({ 'PUT /admin/feature-flags/gyms/preset': { affectedGyms: 2 } });
  await enter('/feature-flags');
  await page.getByRole('checkbox', { name: 'Gold House' }).check();
  await page.getByRole('checkbox', { name: 'Silver House' }).check();
  await expect(page.getByText('2 selected')).toBeVisible();
  await page.locator('main select').last().selectOption('pt_module');
  await button(page, /Apply preset/).click();
  await expect(dialog(page, 'Change preset?')).toContainText('2 gym(s) will switch to “PT module”');
  await button(dialog(page, 'Change preset?'), 'Confirm').click();
  expect(await room.bodySent('PUT /admin/feature-flags/gyms/preset')).toEqual({ gymIds: ['g1', 'g2'], presetCode: 'pt_module' });
});

test('a change that failed is not shown as saved', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${FLAG}`]: GOLD_FLAGS });
  await room.refuses(`PUT ${FLAG}/overrides/communication.chat`, 'Down', 500);
  await enter('/feature-flags/gyms/g1');
  await page.getByRole('switch', { name: 'Chat' }).click();
  await button(dialog(page, 'Change this flag for this gym?'), 'Confirm').click();
  await expect(page.getByRole('status')).toContainText('Something went wrong. Please try again.');
});

test('editing a preset warns how many gyms it touches and sends only what changed', async ({ page, room, enter }) => {
  await room.answers({ 'PUT /admin/feature-flags/presets/business': {} });
  await enter('/feature-flags/presets');
  await expect(page.getByText('Warning: 4 gym(s) use this preset and will be affected.')).toBeVisible();
  await page.getByRole('switch', { name: 'Chat' }).first().click();
  await button(page, 'Save').first().click();
  await expect(dialog(page, 'Save preset changes?')).toContainText('1 flag change(s) will apply to 4 gym(s)');
  await button(dialog(page, 'Save preset changes?'), 'Confirm').click();
  expect(await room.bodySent('PUT /admin/feature-flags/presets/business')).toEqual({ values: { 'communication.chat': false } });
});

test('the change log says who changed what, in Arabic too', async ({ page, room, enter }) => {
  const entry = { id: 'x1', occurredAtUtc: '2026-12-20T10:00:00Z', actorUserId: 'me', actorEmail: 'head@x.com', gymId: 'g1', gymName: 'Gold House', changeType: 'override_set', featureKey: 'communication.chat', presetCode: null, oldValue: 'false', newValue: 'true' };
  await room.answers({ 'GET /admin/feature-flags/audit': flagPage([entry]) });
  await enter('/feature-flags/audit');
  await expect(row(page, 'head@x.com')).toContainText('Override set');
  await expect(row(page, 'head@x.com')).toContainText('Chat');
  await page.locator('main select').first().selectOption('g1');
  await expect.poll(async () => (await room.sent('GET /admin/feature-flags/audit')).query.gymId).toBe('g1');
  await button(page, 'AR').click();
  await expect(page.getByRole('heading', { level: 1, name: 'سجل التغييرات' })).toBeVisible();
  await expect(row(page, 'head@x.com')).toContainText('المحادثات');
});
