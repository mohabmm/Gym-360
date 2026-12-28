import { test, expect } from '@playwright/test';
import { NextRequest } from 'next/server';
import { encode } from 'next-auth/jwt';
import middleware, { config } from '../../middleware';

const SECRET = 'unit-test-secret';
process.env.NEXTAUTH_SECRET = SECRET;
process.env.NEXTAUTH_URL = 'http://admin.test';

/** Where the site sends a signed-in person who opens `path`; null = the page opens. */
async function sentTo(path: string, token: object | null, otherCookies = '') {
  const headers = new Headers();
  if (token) headers.set('cookie', `${otherCookies}next-auth.session-token=${await encode({ token: token as never, secret: SECRET })}`);
  const open = middleware as unknown as (r: NextRequest, e: unknown) => Promise<Response>;
  const location = (await open(new NextRequest(`http://admin.test${path}`, { headers }), {})).headers.get('location');
  return location ? new URL(location).pathname : null;
}

const as = (adminRole: string, role = 'platform_admin') => ({ role, adminRole });
const PAGES = ['/', '/gyms', '/gyms/g1', '/gyms/onboarding', '/users', '/subscriptions', '/plans', '/feature-flags', '/feature-flags/audit', '/analytics', '/analytics/churn', '/content', '/reports', '/settings'];
const closed = async (adminRole: string) => {
  const refused = [];
  for (const path of PAGES) if (await sentTo(path, as(adminRole))) refused.push(path);
  return refused;
};

test('nobody opens the super admin site without signing in', async () => {
  for (const path of PAGES) expect(await sentTo(path, null)).not.toBeNull();
});

test('a session that is not a platform admin is sent to sign in, whatever role it claims', async () => {
  for (const role of ['gym_owner', 'gym_staff', 'trainee', '']) expect(await sentTo('/gyms', as('super_admin', role))).toBe('/login');
  expect(await sentTo('/gyms', as('super_admin', 'admin'))).toBeNull();
});

test('the super admin opens every page', async () => expect(await closed('super_admin')).toEqual([]));

test('an admin opens everything but settings and feature flags', async () => {
  expect(await closed('admin')).toEqual(['/feature-flags', '/feature-flags/audit', '/settings']);
  expect(await sentTo('/settings', as('admin'))).toBe('/');
});

test('support cannot approve gyms, change plans or prices, or edit content', async () => {
  expect(await closed('support')).toEqual(['/gyms/onboarding', '/subscriptions', '/plans', '/feature-flags', '/feature-flags/audit', '/content', '/settings']);
});

test('an analyst sees only the dashboard and the analytics', async () => {
  expect(PAGES.filter((p) => !['/', '/analytics', '/analytics/churn'].includes(p))).toEqual(await closed('analyst'));
  expect(await sentTo('/gyms', as('analyst'))).toBe('/analytics');
});

test('a page that does not exist says so instead of going somewhere else', async () => {
  expect(await sentTo('/gymsx', as('support'))).toBeNull();
});

test('the sign-in page and its pictures open for everyone; real pages are guarded', () => {
  const guarded = (path: string) => new RegExp(`^${config.matcher[0]}$`).test(path);
  expect(['/login', '/api/auth/session', '/logo.svg', '/favicon.ico'].filter(guarded)).toEqual([]);
  expect(PAGES.filter(guarded)).toEqual(PAGES);
});

test('an admin still on a password somebody gave them chooses one before any page, unless they skipped it', async () => {
  const first = { sub: 'me', onFirstPassword: true, canSkipNewPassword: true };
  for (const role of ['super_admin', 'analyst']) {
    for (const path of ['/', '/settings', '/analytics']) expect(await sentTo(path, { ...as(role), ...first })).toBe('/new-password');
    expect(await sentTo('/new-password', { ...as(role), ...first })).toBeNull();
    expect(await sentTo('/new-password', as(role))).toBeNull();
  }
  expect(await sentTo('/', { ...as('super_admin'), ...first }, 'new-password-skipped=me; ')).toBeNull();
  expect(await sentTo('/', { ...as('super_admin'), ...first, canSkipNewPassword: false }, 'new-password-skipped=me; ')).toBe('/new-password');
  expect(await sentTo('/new-password', as('super_admin', 'trainee'))).toBe('/login');
});
