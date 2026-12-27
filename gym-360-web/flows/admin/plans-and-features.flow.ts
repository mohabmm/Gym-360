import { expect, test } from '../support/admin';
import { CHAT_FLAG, FLAG_GYMS, flagPage } from '../support/admin-data';
import { page as listPage } from '../support/pages';
import { box, button, dialog, field, row } from '../support/page';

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

test('a feature is added and renamed; its code stays', async ({ page, room, enter }) => {
  await room.answers({ 'POST /admin/features': 'f2', 'PUT /admin/features/f1': {} });
  await enter('/plans');
  await button(page, /Add Feature/).click();
  const added = dialog(page, 'Add Feature');
  await expect(button(added, 'Create Feature')).toBeDisabled();
  await field(added, 'Feature Name').fill('Reels');
  await field(added, 'Feature Code').fill('reels');
  await field(added, 'Category').selectOption('Communication');
  await button(added, 'Create Feature').click();
  await expect(added).toHaveCount(0);
  expect(await room.bodySent('POST /admin/features')).toEqual({ code: 'reels', name: 'Reels', description: null, category: 'Communication' });
  await button(page, 'Edit Data import').click();
  const edited = dialog(page, 'Edit Feature');
  await expect(field(edited, 'Feature Code')).toHaveAttribute('readonly', '');
  await field(edited, 'Feature Name').fill('Import');
  await edited.getByRole('checkbox', { name: 'Active' }).uncheck();
  await button(edited, 'Save Changes').click();
  await expect(edited).toHaveCount(0);
  expect(await room.bodySent('PUT /admin/features/f1')).toEqual({ name: 'Import', description: null, category: 'Operations', isActive: false });
});

test('a new plan starts from an empty form, even after another was edited', async ({ page, room, enter }) => {
  await room.answers({ 'POST /admin/plans': 'new' });
  await enter('/plans');
  await button(page, 'Edit Pro').click();
  await button(dialog(page, 'Edit Plan'), 'Cancel').click();
  await button(page, /Create Plan/).click();
  const window = dialog(page, 'Create Plan');
  await expect(field(window, 'Plan Name')).toHaveValue('');
  await field(window, 'Plan Name').fill('Mini');
  await expect(button(window, 'Create Plan')).toBeDisabled();
  await field(window, 'Plan Code').fill('mini');
  await button(window, 'Create Plan').click();
  await expect(window).toHaveCount(0);
  expect(await room.bodySent('POST /admin/plans')).toMatchObject({ code: 'mini', name: 'Mini', memberLimit: 100 });
});

test('the plan log names the gym, the plans and the person', async ({ page, room, enter }) => {
  await room.answers({ 'GET /admin/plan-change-log': listPage([{ id: 'x', gymId: 'g1', changeType: 'PlanChanged', entityType: 'GymSubscription', entityId: 's1', oldValue: 'starter', newValue: 'pro', reason: 'Growing', changedBy: 'a2', changedAt: '2026-12-20T10:00:00Z' }]) });
  await enter('/plans');
  await expect(row(page, 'Growing')).toContainText(/Gold House.*Plan.*Starter.*Pro.*Salma Nour/);
});

test('plans that cannot be read are not shown as every feature off', async ({ page, room, enter }) => {
  await room.refuses('GET /admin/plans/feature-matrix', 'Down', 500);
  await enter('/plans');
  await expect(page.getByRole('alert')).toContainText('Failed to load plans data.');
  await expect(button(page, /Create Plan/)).toHaveCount(0);
});

test('subscriptions: how many gyms each plan has and what they pay; its price is changed there', async ({ page, room, enter }) => {
  await room.answers({ 'PUT /admin/plans/pro': {} });
  await enter('/subscriptions');
  await expect(box(page, 'Pro')).toContainText(/Gyms1Revenue.*1,500/);
  await expect(row(page, 'Silver House')).toContainText(/Starter.*700/);
  await box(page, 'Pro').getByRole('button').click();
  const window = dialog(page, 'Edit Pro Plan');
  await field(window, 'Monthly Price').fill('1700');
  await button(window, 'Save Changes').click();
  await expect(window).toHaveCount(0);
  expect(await room.bodySent('PUT /admin/plans/pro')).toMatchObject({ name: 'Pro', monthlyPrice: 1700, annualPrice: 15000 });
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
  await expect(page.getByRole('status')).toContainText('Saved.');
  await expect(page.getByText('2 selected')).toHaveCount(0);
  expect(await room.bodySent('PUT /admin/feature-flags/gyms/preset')).toEqual({ gymIds: ['g1', 'g2'], presetCode: 'pt_module' });
});

test('a gym that a search has hidden is not moved with the others', async ({ page, room, enter }) => {
  await room.answers({ 'PUT /admin/feature-flags/gyms/g1/preset': { affectedGyms: 1 } });
  await enter('/feature-flags');
  await page.getByRole('checkbox', { name: 'Apply preset' }).check();
  await expect(page.getByText('2 selected')).toBeVisible();
  await room.answers({ 'GET /admin/feature-flags/gyms': flagPage([FLAG_GYMS[0]]) });
  await page.getByPlaceholder(/Search/).fill('gold');
  await expect(page.getByText('1 selected')).toBeVisible();
  await page.locator('main select').last().selectOption('pt_module');
  await button(page, /Apply preset/).click();
  await button(dialog(page, 'Change preset?'), 'Confirm').click();
  await room.sent('PUT /admin/feature-flags/gyms/g1/preset');
  expect((await room.sent('GET /admin/feature-flags/gyms')).query).toMatchObject({ search: 'gold' });
});

test('a change that failed is not shown as saved', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${FLAG}`]: GOLD_FLAGS });
  await room.refuses(`PUT ${FLAG}/overrides/communication.chat`, 'Down', 500);
  await enter('/feature-flags/gyms/g1');
  await page.getByRole('switch', { name: 'Chat' }).click();
  await button(dialog(page, 'Change this flag for this gym?'), 'Confirm').click();
  await expect(page.getByRole('status')).toContainText('Down');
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

test('the change log is read page by page, and starts again when a filter is picked', async ({ page, room, enter }) => {
  const audit = 'GET /admin/feature-flags/audit';
  const entry = { id: 'x1', occurredAtUtc: '2026-12-20T10:00:00Z', actorUserId: 'me', actorEmail: null, gymId: null, gymName: null, changeType: 'preset_updated', featureKey: null, presetCode: 'business', oldValue: null, newValue: null };
  await room.answers({ [audit]: { items: [entry], page: 1, pageSize: 50, totalCount: 51 } });
  await enter('/feature-flags/audit');
  await expect(row(page, 'business')).toContainText('—');
  await expect(button(page, 'Previous')).toBeDisabled();
  await button(page, 'Next').click();
  await expect.poll(async () => (await room.sent(audit)).query.page).toBe('2');
  await expect(button(page, 'Next')).toBeDisabled();
  await button(page, 'Previous').click();
  await button(page, 'Next').click();
  await page.locator('main select').last().selectOption('communication.chat');
  await expect.poll(async () => (await room.sent(audit)).query).toMatchObject({ page: '1', featureKey: 'communication.chat' });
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
