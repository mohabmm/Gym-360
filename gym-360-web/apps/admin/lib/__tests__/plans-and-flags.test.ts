import { test, expect } from '@playwright/test';
import { apiClient, type SubscriptionPlan } from '@gym360/ui';
import { fakeNetwork, runMutation, runQuery } from '../../../../test-support/hooks';
import { useAdminUser, useAdminUsers, useCreateAdminUser, useDeleteAdminUser, useUpdateAdminUser } from '../hooks/use-admin-users';
import { useChurnAnalytics, useGymAnalytics, usePlatformAnalytics } from '../hooks/use-analytics';
import { useClearOverride, useFlagAudit, useFlagCatalog, useFlagGyms, useFlagPresets, useGymFlags, useSetGymPreset, useSetOverride, useUpdatePreset } from '../hooks/use-feature-flags';
import { useCreateGymOwner } from '../hooks/use-owners';
import {
  useChangePlan, useDeploy, useFeatures, useGymFeatureOverrides, useGymSubscription, useGymSubscriptions, usePlanChangeLogs, usePlanFeatureMatrix, usePlans, useTogglePlanFeature,
} from '../hooks/use-plans';
import { buildFeatureMatrix, EMPTY_PLAN_FORM, hasNameAndCode, matrixCellKey, planToForm, tierOf, toCreatePlanBody, toUpdatePlanBody, withBusy } from '../plans';

const PRO: SubscriptionPlan = {
  id: 'pro', code: 'pro', name: 'Pro', description: 'Best', monthlyPriceEgp: 1500, annualPriceEgp: 15000, memberLimit: 500, trainerLimit: 20, staffLimit: 10,
  isActive: false, isPublic: false, sortOrder: 2, createdAt: '',
};
const NUMBERS = { monthlyPrice: 1500, annualPrice: 15000, memberLimit: 500, trainerLimit: 20, staffLimit: 10 };

test('a plan opens in the form as saved, and a plan with missing fields opens with zeros and visible', () => {
  const { id: _id, createdAt: _createdAt, ...form } = PRO;
  expect(planToForm(PRO)).toEqual(form);
  expect(planToForm({ id: 'x', name: 'Bare' } as SubscriptionPlan)).toEqual({ ...EMPTY_PLAN_FORM, name: 'Bare', memberLimit: 0, trainerLimit: 0, staffLimit: 0 });
});

test('a new plan starts at 100 members, 5 coaches and 3 staff', () => {
  expect(EMPTY_PLAN_FORM).toMatchObject({ memberLimit: 100, trainerLimit: 5, staffLimit: 3, monthlyPriceEgp: 0, isPublic: true, isActive: true });
});

test('saving a plan sends its prices and limits; the code is set once and never changed', () => {
  expect(toCreatePlanBody(planToForm(PRO))).toEqual({ code: 'pro', name: 'Pro', description: 'Best', ...NUMBERS, isPublic: false, sortOrder: 2 });
  expect(toUpdatePlanBody(planToForm({ ...PRO, description: '' }))).toEqual({ name: 'Pro', description: null, ...NUMBERS, isPublic: false, isActive: false, sortOrder: 2 });
});

for (const [code, tier] of [['free_v2', 'free'], ['BUSINESS', 'business'], ['enterprise', 'business'], ['pro_2026', 'pro'], ['starter', 'starter'], ['other', 'starter'], [undefined, 'starter']]) {
  test(`a plan with code ${code} gets the ${tier} badge`, () => expect(tierOf({ ...PRO, code } as SubscriptionPlan)).toBe(tier));
}

test('a plan needs a name and a code', () => {
  expect([hasNameAndCode({ name: 'A', code: 'a' }), hasNameAndCode({ name: ' ', code: 'a' }), hasNameAndCode({ name: 'A', code: ' ' })]).toEqual([true, false, false]);
});

test('the features table knows each plan\'s on and off', () => {
  const matrix = buildFeatureMatrix([{ planId: 'a', featureId: 'f1', isEnabled: true }, { planId: 'a', featureId: 'f2', isEnabled: false }, { planId: 'b', featureId: 'f1', isEnabled: false }]);
  expect(matrix).toEqual({ a: { f1: true, f2: false }, b: { f1: false } });
  expect(matrixCellKey('a', 'f1')).toBe('a:f1');
});

test("a refused save tells the admin the server's reason, and the button is free again", async () => {
  const busy: boolean[] = [];
  const errors: (string | null)[] = [];
  const save = (work: () => Promise<void>) => withBusy((b) => busy.push(b), work, (e) => errors.push(e));
  await save(async () => { throw new Error('Two gyms are on this plan'); });
  await save(async () => { throw 'no network'; });
  await save(async () => {});
  expect(busy).toEqual([true, false, true, false, true, false]);
  expect(errors).toEqual([null, 'Two gyms are on this plan', null, 'Could not save. Try again.', null]);
});

test('switching a plan feature, moving a gym to another plan, and publishing changes', async () => {
  const sent = fakeNetwork(apiClient);
  expect((await runMutation(useTogglePlanFeature, { planId: 'a', featureId: 'f1', isEnabled: false })).refreshed).toEqual([['plan-features']]);
  await runMutation(useTogglePlanFeature, { planId: 'a', featureId: 'f1', isEnabled: true, limitValue: 5 });
  expect((await runMutation(useChangePlan, { gymId: 'g1', planId: 'b' })).refreshed).toEqual([['subscriptions'], ['gyms'], ['plan-change-log']]);
  await runMutation(useChangePlan, { gymId: 'g1', planId: 'b', reason: 'asked' });
  expect((await runMutation(useDeploy, { scope: 'gym', targetId: 'g1' })).refreshed).toEqual([['plan-features'], ['plans'], ['features']]);
  await runMutation(useDeploy, { scope: 'all' });
  expect(sent.map((r) => [r.method, r.url, r.body])).toEqual([
    ['PUT', '/admin/plans/a/features/f1', { isEnabled: false, limitValue: null }], ['PUT', '/admin/plans/a/features/f1', { isEnabled: true, limitValue: 5 }],
    ['PUT', '/admin/gyms/g1/subscription/plan', { planId: 'b', reason: null }], ['PUT', '/admin/gyms/g1/subscription/plan', { planId: 'b', reason: 'asked' }],
    ['POST', '/admin/deploy/gym/g1', { deployedBy: '00000000-0000-0000-0000-000000000000' }], ['POST', '/admin/deploy/all', { deployedBy: '00000000-0000-0000-0000-000000000000' }],
  ]);
});

test('one gym\'s preset and many gyms\' preset use their own addresses', async () => {
  const sent = fakeNetwork(apiClient);
  const { refreshed } = await runMutation(useSetGymPreset, { gymIds: ['g1'], presetCode: 'business' });
  await runMutation(useSetGymPreset, { gymIds: ['g1', 'g2'], presetCode: 'pt_module' });
  expect(sent).toEqual([
    { method: 'PUT', url: '/admin/feature-flags/gyms/g1/preset', body: { presetCode: 'business' } },
    { method: 'PUT', url: '/admin/feature-flags/gyms/preset', body: { gymIds: ['g1', 'g2'], presetCode: 'pt_module' } },
  ]);
  expect(refreshed).toEqual([['ff-gyms'], ['ff-gym'], ['ff-presets'], ['ff-audit']]);
});

test('switching one feature for one gym, taking it back, and editing a preset', async () => {
  const sent = fakeNetwork(apiClient);
  await runMutation(useSetOverride, { gymId: 'g1', key: 'pt.voice_session_log', enabled: true });
  await runMutation(useSetOverride, { gymId: 'g1', key: 'pt.packages', enabled: false, reason: 'pilot' });
  await runMutation(useClearOverride, { gymId: 'g1', key: 'pt.packages' });
  await runMutation(useUpdatePreset, { code: 'pt_module', values: { classes: true } });
  expect(sent.map((r) => [r.method, r.url, r.body])).toEqual([
    ['PUT', '/admin/feature-flags/gyms/g1/overrides/pt.voice_session_log', { enabled: true, reason: null }],
    ['PUT', '/admin/feature-flags/gyms/g1/overrides/pt.packages', { enabled: false, reason: 'pilot' }],
    ['DELETE', '/admin/feature-flags/gyms/g1/overrides/pt.packages', undefined],
    ['PUT', '/admin/feature-flags/presets/pt_module', { values: { classes: true } }],
  ]);
});

test('flag lists send only the filters that were picked', async () => {
  const sent = fakeNetwork(apiClient, {
    'GET /admin/feature-flags/gyms': {}, 'GET /admin/feature-flags/audit': {}, 'GET /admin/feature-flags/catalog': [], 'GET /admin/feature-flags/presets': [], 'GET /admin/feature-flags/gyms/': {},
  });
  await runQuery(() => useFlagGyms('', ''));
  await runQuery(() => useFlagGyms('first', 'pt_module'));
  await runQuery(() => useFlagAudit('', '', 2));
  await runQuery(() => useFlagAudit('g1', 'classes', 1));
  await runQuery(useFlagCatalog);
  await runQuery(useFlagPresets);
  expect(sent.map((r) => r.params)).toEqual([
    { page: 1, pageSize: 200 }, { search: 'first', preset: 'pt_module', page: 1, pageSize: 200 }, { page: 2, pageSize: 50 },
    { gymId: 'g1', featureKey: 'classes', page: 1, pageSize: 50 }, undefined, undefined,
  ]);
  expect((await runQuery(() => useGymFlags(''))).enabled).toBe(false);
});

test('admin users and gym owners are created, changed and removed by id', async () => {
  const sent = fakeNetwork(apiClient, { 'GET /admin/users': [{ id: 'u1' }], 'GET /admin/users/u1': { id: 'u1' } });
  expect((await runQuery(useAdminUsers)).data.data).toEqual([{ id: 'u1' }]);
  await runQuery(() => useAdminUser('u1'));
  const refreshed = [
    await runMutation(useCreateAdminUser, { email: 'a@x.com' }), await runMutation(() => useUpdateAdminUser('u1'), { firstName: 'A' }),
    await runMutation(() => useDeleteAdminUser('u1'), undefined), await runMutation(useCreateGymOwner, { email: 'o@x.com' } as never),
  ].map((r) => r.refreshed);
  expect(refreshed).toEqual(Array(4).fill([['admin-users']]));
  expect(sent.slice(2).map((r) => [r.method, r.url, r.body])).toEqual([
    ['POST', '/admin/users', { email: 'a@x.com' }], ['PATCH', '/admin/users/u1', { firstName: 'A' }], ['DELETE', '/admin/users/u1', undefined], ['POST', '/admin/owners', { email: 'o@x.com' }],
  ]);
});

test('platform reports read their own addresses, and per-gym ones wait for a gym', async () => {
  const sent = fakeNetwork(apiClient, Object.fromEntries([
    '/admin/analytics', '/admin/analytics/churn', '/admin/plans', '/admin/features', '/admin/plans/feature-matrix', '/admin/plan-change-log', '/admin/gyms/g1/subscription', '/admin/gyms/g1/feature-overrides', '/gyms/g1/analytics',
    '/admin/gyms//subscription', '/admin/feature-overrides', '/gyms//analytics',
  ].map((url) => [`GET ${url}`, {}])));
  const lists = [usePlatformAnalytics, useChurnAnalytics, usePlans, useFeatures, usePlanFeatureMatrix, usePlanChangeLogs, () => useGymSubscription('g1'), () => useGymFeatureOverrides('g1'), () => useGymAnalytics('g1')];
  for (const list of lists as (() => { data: unknown })[]) expect((await runQuery(list)).enabled).toBe(true);
  expect(sent.map((r) => r.url)).toEqual([
    '/admin/analytics', '/admin/analytics/churn', '/admin/plans', '/admin/features', '/admin/plans/feature-matrix', '/admin/plan-change-log', '/admin/gyms/g1/subscription', '/admin/gyms/g1/feature-overrides', '/gyms/g1/analytics',
  ]);
  for (const list of [() => useGymSubscription(''), () => useGymFeatureOverrides(undefined), () => useGymAnalytics('')] as (() => { data: unknown })[]) expect((await runQuery(list)).enabled).toBe(false);
  expect((await runQuery(useGymSubscriptions)).data).toEqual({ data: [] });
});
