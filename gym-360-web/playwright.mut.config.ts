import { devices } from '@playwright/test';
import base from './playwright.flows.config';
import { ADMIN_URL, STAFF_URL } from './flows/support/addresses';
// MUT_PLAN: [{ m, p, tests: [{ f, line }] }] — one project per break, each with its own few tests.
const plan: { m: number; p: string; t: { f: string; title: string }[] }[] = process.env.MUT_PLAN ? JSON.parse(require('fs').readFileSync(process.env.MUT_PLAN, 'utf8')) : [];
const esc = (s: string) => s.replace(/[.*+?^${}()|[\]\\/]/g, '\\$&');
export default {
  ...base, workers: Number(process.env.MUT_W ?? 3), timeout: 25_000, expect: { timeout: 4_000 }, retries: 0, forbidOnly: false, reporter: [['json', { outputFile: process.env.MUT_OUT }]], maxFailures: 0,
  use: { ...base.use, actionTimeout: 4_000, navigationTimeout: 15_000, screenshot: 'off' },
  projects: process.env.MUT_PLAN ? plan.map((x) => ({ name: `${x.m}`, testDir: `./flows/${x.p === 'staff' ? 'staff' : 'admin'}`, testMatch: x.t.map((t) => new RegExp(esc(t.f) + '$')), grep: x.t.map((t) => new RegExp(esc(t.title) + '$')), use: { ...devices['Desktop Chrome'], channel: 'chrome', baseURL: x.p === 'staff' ? STAFF_URL : ADMIN_URL, mut: x.m } as never })) : base.projects,
};
