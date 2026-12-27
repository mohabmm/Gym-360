import { test, expect } from '@playwright/test';
import { QueryClient } from '@tanstack/react-query';
import { fakeNetwork, renderHook, runMutation, runQuery } from '../../../../../../test-support/hooks';
import { apiClient } from '../../lib/api-client';
import type { User } from '../../types/user';
import { useApiMutation, useApiQuery, useInvalidateQueries } from '../use-api';
import { useAuthHelpers } from '../use-auth';
import { useFeatureFlags } from '../use-feature-flags';
import { usePlanFeatures } from '../use-plan-features';

const person = (extra: Partial<User>) => renderHook(() => useAuthHelpers(extra as User)).result;

test('each admin role may do its own work and everything below it', () => {
  const roles = ['super_admin', 'admin', 'support', 'analyst'] as const;
  const allowed = roles.map((adminRole) => roles.filter((needed) => person({ adminRole }).hasAdminRole(needed)));
  expect(allowed).toEqual([[...roles], ['admin', 'support', 'analyst'], ['support', 'analyst'], ['analyst']]);
  expect(person({ adminRole: 'admin' }).canAccess(['super_admin'])).toBe(false);
  expect(person({ adminRole: 'admin' }).canAccess(['super_admin', 'admin'])).toBe(true);
});

test('each staff role may do its own work and everything below it', () => {
  const roles = ['owner', 'manager', 'receptionist'] as const;
  const allowed = roles.map((staffSubRole) => roles.filter((needed) => person({ staffSubRole }).hasStaffRole(needed)));
  expect(allowed).toEqual([[...roles], ['manager', 'receptionist'], ['receptionist']]);
});

test('role marks: an owner counts as a manager, a super admin as an admin, not the other way round', () => {
  const marks = (extra: Partial<User>) => Object.entries(person(extra)).filter(([k, v]) => k.startsWith('is') && v === true).map(([k]) => k).sort();
  expect(marks({ staffSubRole: 'owner' })).toEqual(['isAuthenticated', 'isManager', 'isOwner']);
  expect(marks({ staffSubRole: 'manager' })).toEqual(['isAuthenticated', 'isManager']);
  expect(marks({ staffSubRole: 'receptionist' })).toEqual(['isAuthenticated', 'isReceptionist']);
  expect(marks({ adminRole: 'super_admin' })).toEqual(['isAdmin', 'isAuthenticated', 'isSuperAdmin']);
  expect(marks({ adminRole: 'admin' })).toEqual(['isAdmin', 'isAuthenticated']);
  expect(marks({ adminRole: 'support' })).toEqual(['isAuthenticated', 'isSupport']);
  expect(marks({ adminRole: 'analyst' })).toEqual(['isAnalyst', 'isAuthenticated']);
});

test('nobody signed in may do nothing', () => {
  const nobody = renderHook(() => useAuthHelpers(null)).result;
  expect([nobody.isAuthenticated, nobody.hasAdminRole('analyst'), nobody.hasStaffRole('receptionist'), nobody.canAccess(['analyst'])]).toEqual([false, false, false, false]);
});

test('a plan feature is open only when the plan says it is on', async () => {
  fakeNetwork(apiClient, { 'GET /billing/plan-features': { features: [{ featureCode: 'classes', isEnabled: true }, { featureCode: 'chat', isEnabled: false }] } });
  const client = new QueryClient();
  renderHook(usePlanFeatures, { client });
  await client.getQueryCache().getAll()[0].fetch();
  const { result } = renderHook(usePlanFeatures, { client });
  expect(['classes', 'chat', 'unknown'].map(result.isFeatureEnabled)).toEqual([true, false, false]);
  fakeNetwork(apiClient, { 'GET /billing/plan-features': null });
  expect((await runQuery(() => ({ data: usePlanFeatures().features }))).data).toEqual([]);
});

test('reading and changing data goes to the given address with the given method', async () => {
  const sent = fakeNetwork(apiClient, { 'GET /a': 1 });
  expect((await runQuery(() => useApiQuery(['a'], '/a', { page: 2 }))).data).toEqual({ data: 1, errors: null });
  for (const method of ['post', 'put', 'patch', 'delete'] as const) await runMutation(() => useApiMutation('/b', method), { n: 1 });
  await runMutation(() => useApiMutation('/c'), { n: 2 });
  expect(sent).toEqual([
    { method: 'GET', url: '/a', params: { page: 2 } }, { method: 'POST', url: '/b', body: { n: 1 } }, { method: 'PUT', url: '/b', body: { n: 1 } },
    { method: 'PATCH', url: '/b', body: { n: 1 } }, { method: 'DELETE', url: '/b' }, { method: 'POST', url: '/c', body: { n: 2 } },
  ]);
});

test('refreshing one list leaves the others alone', () => {
  const client = new QueryClient();
  const keys = [['gyms'], ['gyms', 'g1'], ['plans'], ['old-plans', 3]];
  const stale = () => client.getQueryCache().getAll().filter((q) => q.state.isInvalidated).map((q) => q.queryKey);
  const reset = () => keys.forEach((key) => client.setQueryData(key, 1));
  const { result } = renderHook(useInvalidateQueries, { client });
  reset();
  result.invalidate(['gyms']);
  expect(stale()).toEqual([['gyms'], ['gyms', 'g1']]);
  reset();
  result.invalidateMatching('plans');
  expect(stale()).toEqual([['plans'], ['old-plans', 3]]);
  reset();
  result.invalidateAll();
  expect(stale()).toHaveLength(4);
});

test('before the server answers, only the private-training features show', async () => {
  fakeNetwork(apiClient, { 'GET /feature-flags/me': { gymId: 'g1', preset: 'business', enabled: ['classes'], flags: {}, refreshAfterSeconds: 90 } });
  const client = new QueryClient();
  const before = renderHook(() => useFeatureFlags('g1'), { client }).result;
  expect([before.isEnabled('pt.packages'), before.isEnabled('classes'), before.isSettled]).toEqual([true, false, false]);
  const [query] = client.getQueryCache().getAll();
  await query.fetch();
  const after = renderHook(() => useFeatureFlags('g1'), { client }).result;
  expect([after.isEnabled('pt.packages'), after.isEnabled('classes'), after.isSettled]).toEqual([false, true, true]);
  const every = (query.options as unknown as { refetchInterval: (q: unknown) => number }).refetchInterval;
  expect([every(query), every({ state: {} })]).toEqual([90_000, 300_000]);
});

test('with no gym chosen no flags are asked for', async () => {
  const { client } = renderHook(() => useFeatureFlags(null));
  expect((client.getQueryCache().getAll()[0].options as unknown as { enabled: boolean }).enabled).toBe(false);
});
