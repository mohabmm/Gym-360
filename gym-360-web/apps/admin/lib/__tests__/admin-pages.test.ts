import { test, expect } from '@playwright/test';
import { join } from 'node:path';
import type { ComponentType } from 'react';
import { apiClient } from '@gym360/ui/lib/api-client';
import { GOLD, OWNER, goldHousePage, quietPlatform } from '../../../../flows/support/admin-data';
import { drawPage, wordsOn, type OnScreen } from '../../../../test-support/page';
import { ApiFailure, fakeNetwork, runMutation } from './support';
import { useCreateGymOwner } from '../hooks/use-owners';
import { monthOf } from '../../components/charts';
import { slicesOf } from '../../components/plan-distribution-chart';
import { adminWords } from '../admin-text';
import { summarizeGymPlan } from '../gym-detail';

// Read while the tests are collected: Playwright understands TypeScript only then.
// eslint-disable-next-line @typescript-eslint/no-require-imports
const part = (file: string, name = 'default'): ComponentType<object> => require(join(__dirname, '../..', file))[name];
const Users = part('app/(dashboard)/users/page.tsx');
const Gyms = part('app/(dashboard)/gyms/page.tsx');
const Settings = part('app/(dashboard)/settings/page.tsx');
const Login = part('app/login/page.tsx');
const Revenue = part('components/gym-revenue-panel.tsx', 'GymRevenuePanel');
const Subscription = part('components/gym-detail/gym-subscription-tab.tsx', 'GymSubscriptionTab');
const Subscriptions = part('app/(dashboard)/subscriptions/page.tsx');
const Audit = part('components/feature-flags/audit-table.tsx', 'AuditTable');
const Security = part('components/settings/settings-tabs.tsx', 'SecurityTab');

const as = (adminRole: string) => ({ user: { id: 'me', name: 'Head', role: 'platform_admin', adminRole } });
const seen = async (Page: ComponentType<object>, props: object, screen: OnScreen = {}) =>
  wordsOn(await drawPage(Page, props, { lang: 'en', ...as('super_admin'), ...screen })).join('\n');
const platform = (more: Record<string, unknown> = {}) => fakeNetwork(apiClient, { ...quietPlatform(), ...goldHousePage(), ...more });

test('the people list says when each one last signed in, and never says "never" for one the server did not write down', async () => {
  platform({ 'GET /admin/users': [{ ...OWNER, lastLoginAt: '2026-12-27T10:00:00Z' }, { ...OWNER, id: 'u2', firstName: 'Mido', email: 'mido@x.com' }] });
  const words = await seen(Users, {});
  expect(words).toContain('Dec 27, 2026');
  expect(words).toContain('None recorded yet');
  expect(words).not.toContain('Never');
});

const PRO_PLAN = { ...quietPlatform()['GET /admin/plans'][1]!, memberLimit: 500 };
const subscriptionTab = () => {
  const gym = { ...GOLD, status: 'active', activeMemberCount: 212, activeTrainerCount: 9 };
  return { gymId: 'g1', gym, summary: summarizeGymPlan(gym as never, 'Pro', [PRO_PLAN] as never), onChangePlan: () => {} };
};
const limits = (memberLimit: number) => ({ 'GET /billing/plan-features': { memberLimit, trainerLimit: 5, staffLimit: 3, features: [] } });

test('a plan without a limit reads "Unlimited" on the subscriptions page too, not -1', async () => {
  platform({ 'GET /admin/plans': [{ ...PRO_PLAN, trainerLimit: -1 }] });
  const words = await seen(Subscriptions, {});
  expect(words).toMatch(/Max Trainers\nUnlimited/);
  expect(words).toMatch(/Max Members\n500/);
});

test('charts say the month, not the date of its first day', () => {
  expect([monthOf('2026-08-01'), monthOf('2026-12'), monthOf('Week 3')]).toEqual(['Aug 2026', 'Dec 2026', 'Week 3']);
});

test('the plan chart counts only plans that a gym has', () => {
  const plans = [{ plan: 'Pro', count: 3, color: '#111111' }, { plan: 'Old test', count: 0 }, { plan: 'Free', count: 1 }] as never;
  expect(slicesOf(plans, adminWords.en).map(({ name, count, percent }) => [name, count, percent])).toEqual([['Pro', 3, 75], ['Free', 1, 25]]);
});

test('the date of a change in the feature log is not turned around in Arabic', async () => {
  const change = { id: 'a1', occurredAtUtc: '2026-12-29T04:35:00Z', actorEmail: 'head@x.com', actorUserId: 'me', gymName: 'Gold House', gymId: 'g1', changeType: 'override_set', featureKey: null, presetCode: null, oldValue: 'off', newValue: 'on' };
  platform({ 'GET /admin/feature-flags/audit': { items: [change], page: 1, pageSize: 50, totalCount: 1 } });
  const html = await drawPage(Audit, {}, { lang: 'ar', ...as('super_admin') });
  expect(html).toContain('ديسمبر 2026');
  expect(html).not.toMatch(/dir="ltr"[^>]*>[^<]*ديسمبر/);
});

test('the limits of a gym are the ones the server holds it to, not the ones on its plan', async () => {
  platform(limits(-1));
  const words = await seen(Subscription, subscriptionTab());
  expect(words).toContain('212/Unlimited');
  expect(words).toContain('9/5');
  expect(words).not.toContain('/500');
});

test('support, who may not change features, reads who may instead of an error', async () => {
  const asked = platform({ ...limits(500), 'GET /admin/feature-flags/gyms/g1': new ApiFailure(403) });
  const words = await seen(Subscription, subscriptionTab(), as('support'));
  expect(words).toContain("Only the super admin sees and changes this gym's features.");
  expect(words).not.toContain('Could not load');
  expect(asked.filter((r) => r.url.includes('feature-flags'))).toEqual([]);
});

test('a gym with the money feature off says so: no zeros and no "failed to load"', async () => {
  platform({ 'GET /billing/payments': new ApiFailure(403, { errors: [{ code: 'FEATURE_DISABLED:gym.finance', message: 'off' }] }) });
  const words = await seen(Revenue, { gymId: 'g1' });
  expect(words).toContain('Money is switched off for this gym');
  expect(words).not.toMatch(/Failed to load|EGP\s0/);
});

test('while the payments of a gym are on their way no zero is shown as its income', async () => {
  fakeNetwork(apiClient);
  expect(await seen(Revenue, { gymId: 'g1' }, { stillLoading: true })).not.toMatch(/EGP\s0/);
});

test('the settings claim no law is followed: only what is measured is on the page', async () => {
  platform();
  expect(await seen(Settings, {})).not.toMatch(/PDPL|Compliant/);
});

test('the switch for the password screen says what happens to people who are signed in now', async () => {
  const words = await seen(Security, { saved: { ownFirstPassword: false, canSkipNewPassword: true }, isError: false, toggle: () => {} });
  expect(words).toContain('asked at their next sign-in, or within about an hour');
});

test('one gym is "1 gym"', async () => {
  platform({ 'GET /gyms': { items: [GOLD], page: 1, pageSize: 100, totalCount: 1 } });
  expect(await seen(Gyms, {})).toContain('1 gym across Egypt');
});

test('the dark logo stands on white, so it is seen on the dark sign-in page', async () => {
  const html = await drawPage(Login, {}, { lang: 'en', user: {} });
  expect(html).toMatch(/bg-white[^>]*>(?:<[^>]*>)*<img[^>]*logo\.svg/);
});

/** Runs `work`, then everything it put off for later. */
async function andLater<T>(work: () => Promise<T>): Promise<T> {
  const later: (() => void)[] = [];
  const realTimeout = globalThis.setTimeout;
  globalThis.setTimeout = ((run: () => void, wait = 0) => (wait > 5000 ? later.push(run) : realTimeout(run, wait))) as never;
  try {
    return await work();
  } finally {
    globalThis.setTimeout = realTimeout;
    later.forEach((run) => run());
  }
}

test('after a new owner is added the gyms are read again now, and once more when their gym has opened by itself', async () => {
  fakeNetwork(apiClient);
  const { refreshed } = await andLater(() => runMutation(useCreateGymOwner, {} as never));
  expect(refreshed.filter((key) => String(key) === 'gyms')).toHaveLength(2);
});
