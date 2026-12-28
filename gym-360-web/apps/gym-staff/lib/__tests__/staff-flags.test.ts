import { test, expect } from '@playwright/test';
import { PT_MODULE_DEFAULTS, FEATURE_FLAG_KEYS as K } from '../../../../packages/@gym360/ui/src/lib/feature-flags/keys';
import { isPathEnabled } from '../../../../packages/@gym360/ui/src/lib/feature-flags/route-guard';
import { STAFF_ROUTE_RULES } from '../feature-flag-rules';

const pt = (k: string) => PT_MODULE_DEFAULTS.includes(k);
const all = () => true;

const OFF_IN_PT = ['/classes', '/exercises', '/messages', '/billing', '/gamification', '/announcements', '/analytics', '/check-ins', '/kiosk-pin', '/data-import'];
const ALWAYS_ON = ['/', '/members', '/members/abc', '/trainers', '/trainers/abc', '/staff', '/settings', '/subscription'];
const PT_PAGES = ['/packages', '/pt/finished', '/pt/trials', '/pt/review', '/pt/dashboard', '/pt/interests', '/pt/plan-templates', '/pt/plan-templates/new'];

test('pt_module: every OFF-module route is blocked', () => {
  for (const path of OFF_IN_PT) expect(isPathEnabled(path, STAFF_ROUTE_RULES, pt), path).toBe(false);
});

test('pt_module: always-on and PT routes stay reachable', () => {
  for (const path of [...ALWAYS_ON, ...PT_PAGES]) expect(isPathEnabled(path, STAFF_ROUTE_RULES, pt), path).toBe(true);
});

test('business preset: everything reachable', () => {
  for (const path of [...OFF_IN_PT, ...ALWAYS_ON, ...PT_PAGES]) expect(isPathEnabled(path, STAFF_ROUTE_RULES, all), path).toBe(true);
});

test('one override turns on exactly its route', () => {
  const withClasses = (k: string) => pt(k) || k === K.CLASSES;
  expect(isPathEnabled('/classes', STAFF_ROUTE_RULES, withClasses)).toBe(true);
  expect(isPathEnabled('/billing', STAFF_ROUTE_RULES, withClasses)).toBe(false);
});

// W-2: selling packages and their money stood behind the income reports, which this gym has off.
test('the packages page follows pt.packages, not the income reports', () => {
  const noFinance = (k: string) => pt(k) && k !== K.GYM_FINANCE;
  expect(isPathEnabled('/packages', STAFF_ROUTE_RULES, noFinance)).toBe(true);
  expect(isPathEnabled('/billing', STAFF_ROUTE_RULES, noFinance)).toBe(false);
  expect(isPathEnabled('/packages', STAFF_ROUTE_RULES, (k) => k !== K.PT_PACKAGES)).toBe(false);
});

test('interest list follows pt.package_interest', () => {
  expect(isPathEnabled('/pt/interests', STAFF_ROUTE_RULES, (k) => k !== K.PT_PACKAGE_INTEREST && pt(k))).toBe(false);
});

test('deep sub-routes inherit their module flag', () => {
  expect(isPathEnabled('/classes/123/edit', STAFF_ROUTE_RULES, pt)).toBe(false);
  expect(isPathEnabled('/pt/dashboard?days=7'.split('?')[0], STAFF_ROUTE_RULES, (k) => k !== K.PT_OWNER_DASHBOARD && pt(k))).toBe(false);
});

test('plan templates close when pt.training_plan is off', () => {
  const noPlans = (k: string) => pt(k) && k !== K.PT_TRAINING_PLAN;
  expect(isPathEnabled('/pt/plan-templates', STAFF_ROUTE_RULES, noPlans)).toBe(false);
  expect(isPathEnabled('/pt/plan-templates/abc', STAFF_ROUTE_RULES, noPlans)).toBe(false);
  expect(isPathEnabled('/pt/interests', STAFF_ROUTE_RULES, noPlans)).toBe(true);
});

test('first-month rewards open only when mem.first_month_challenge is on (OFF in every preset)', () => {
  expect(isPathEnabled('/pt/challenge', STAFF_ROUTE_RULES, pt)).toBe(false);
  expect(isPathEnabled('/pt/challenge', STAFF_ROUTE_RULES, (k) => pt(k) || k === K.MEM_FIRST_MONTH_CHALLENGE)).toBe(true);
});
