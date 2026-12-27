import { readFileSync } from 'node:fs';
import path from 'node:path';
import { test, expect } from '@playwright/test';
import apiClient from '../api-client';
import { SALE_PAYMENT_METHODS } from '../assign-package';
import { useCreateMembershipPlan, useCreatePackageTemplate, useMembershipPlans, useSessionPackageTemplates, useUpdateMembershipPlan, useUpdatePackageTemplate } from '../hooks/useBilling';
import { GYM, fakeNetwork, runMutation, runQuery } from './support';

const SERVER_METHODS = path.resolve(
  __dirname, '../../../../../src/Modules/Billing/GymApp.Modules.Billing.Domain/Enums/PaymentMethod.cs',
);

test('every way to pay offered when selling to a member is one the server accepts', () => {
  const accepted = [...readFileSync(SERVER_METHODS, 'utf8').matchAll(/^\s+(\w+) = \d+/gm)].map((m) => m[1]);
  expect(accepted).toContain('Cash');
  expect(SALE_PAYMENT_METHODS.map((m) => m.value).filter((v) => !accepted.includes(v))).toEqual([]);
});

test('Vodafone Cash and InstaPay money can be recorded: the desk picks a mobile wallet', () => {
  expect(SALE_PAYMENT_METHODS.find((m) => /wallet/i.test(m.label))?.value).toBe('Online');
});

test('a new package saves its sessions, its price per session and "no limit" when no days are given', async () => {
  const sent = fakeNetwork(apiClient);
  const { refreshed } = await runMutation(useCreatePackageTemplate, { name: '12 sessions', sessionCount: 12, pricePerSession: 250 });
  expect(sent).toEqual([{
    method: 'POST', url: '/billing/package-templates',
    body: { gymId: GYM, name: '12 sessions', sessionCount: 12, pricePerSession: 250, validityDays: null },
  }]);
  expect(refreshed).toEqual([['package-templates']]);
});

test('a package can be limited to a number of days', async () => {
  const sent = fakeNetwork(apiClient);
  await runMutation(useCreatePackageTemplate, { name: '12 sessions', sessionCount: 12, pricePerSession: 250, validityDays: 60 });
  expect(sent[0].body).toMatchObject({ validityDays: 60 });
});

test('editing a package or a plan changes that one and leaves its id out of the body', async () => {
  const sent = fakeNetwork(apiClient);
  await runMutation(useUpdatePackageTemplate, { id: 'tpl1', isActive: false });
  await runMutation(useUpdateMembershipPlan, { id: 'plan1', price: 900 });
  expect(sent).toEqual([
    { method: 'PUT', url: '/billing/package-templates/tpl1', body: { isActive: false } },
    { method: 'PUT', url: '/billing/plans/plan1', body: { price: 900 } },
  ]);
});

test('a new membership plan goes to this gym with its length and price', async () => {
  const sent = fakeNetwork(apiClient);
  const { refreshed } = await runMutation(useCreateMembershipPlan, { name: 'Monthly', durationDays: 30, price: 800 });
  expect(sent[0]).toEqual({ method: 'POST', url: '/billing/plans', body: { gymId: GYM, name: 'Monthly', durationDays: 30, price: 800, features: [] } });
  expect(refreshed).toEqual([['billing-plans']]);
});

test('the desk also sees packages hidden from members, so they can be shown again', async () => {
  const sent = fakeNetwork(apiClient, { 'GET /billing/package-templates': [{ id: 'tpl1' }], 'GET /billing/plans': { items: [{ id: 'plan1' }] } });
  expect((await runQuery(useSessionPackageTemplates)).data).toEqual([{ id: 'tpl1' }]);
  expect((await runQuery(useMembershipPlans)).data).toEqual([{ id: 'plan1' }]);
  expect(sent[0].params).toEqual({ page: 1, pageSize: 50, includeInactive: true });
});
