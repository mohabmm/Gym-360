import { test, expect } from '@playwright/test';
import { NextRequest } from 'next/server';
import { encode } from 'next-auth/jwt';
import middleware, { config } from '../../middleware';

const SECRET = 'unit-test-secret';
process.env.NEXTAUTH_SECRET = SECRET;
process.env.NEXTAUTH_URL = 'http://staff.test';

/** Where the site sends a signed-in person who opens `path`; null = the page opens. */
async function sentTo(path: string, token: object | null, cookies = '') {
  const headers = new Headers();
  if (token) headers.set('cookie', `${cookies}next-auth.session-token=${await encode({ token: token as never, secret: SECRET })}`);
  const res = (await (middleware as unknown as (r: NextRequest, e: unknown) => Promise<Response>)(new NextRequest(`http://staff.test${path}`, { headers }), {})) as Response;
  const location = res.headers.get('location');
  return location ? new URL(location).pathname : null;
}

const OWNER = { role: 'gym_owner', staffSubRole: 'owner', gymId: 'g1' };
const MANAGER = { role: 'gym_staff', staffSubRole: 'manager', gymId: 'g1' };
const DESK = { role: 'gym_staff', staffSubRole: 'receptionist', gymId: 'g1' };

test('nobody opens a page without signing in', async () => {
  for (const path of ['/', '/members', '/billing']) expect(await sentTo(path, null)).toBe('/login');
});

test('a member, a coach or a platform admin session does not open the staff site', async () => {
  for (const role of ['trainee', 'trainer', 'admin', '', undefined]) expect(await sentTo('/members', { role, gymId: 'g1' })).toBe('/login');
});

test('the owner and the manager open every page', async () => {
  for (const path of ['/', '/settings', '/staff', '/trainers/t1', '/pt/dashboard', '/billing']) {
    expect(await sentTo(path, OWNER)).toBeNull();
    expect(await sentTo(path, MANAGER)).toBeNull();
  }
});

test('an owner picks a gym before anything else', async () => {
  expect(await sentTo('/billing', { ...OWNER, gymId: '' })).toBe('/select-gym');
  expect(await sentTo('/billing', { ...MANAGER, gymId: '' })).toBeNull();
});

test('the desk is sent home from manager pages and keeps its own', async () => {
  for (const path of ['/settings', '/staff', '/analytics', '/trainers/t1', '/pt/dashboard', '/pt/plan-templates']) expect(await sentTo(path, DESK)).toBe('/');
  for (const path of ['/', '/members', '/members/m1', '/check-ins', '/billing', '/trainers', '/pt/review']) expect(await sentTo(path, DESK)).toBeNull();
});

test('someone on a first password is sent to choose one from every page, before an owner even picks a gym', async () => {
  const first = { sub: 'u1', onFirstPassword: true, canSkipNewPassword: true };
  for (const who of [OWNER, MANAGER, DESK, { ...OWNER, gymId: '' }]) {
    for (const path of ['/', '/members', '/settings']) expect(await sentTo(path, { ...who, ...first })).toBe('/new-password');
    expect(await sentTo('/new-password', { ...who, ...first })).toBeNull();
  }
  expect(await sentTo('/', { ...DESK, ...first }, 'new-password-skipped=u7.u1; ')).toBeNull();
  expect(await sentTo('/', { ...DESK, ...first, canSkipNewPassword: false }, 'new-password-skipped=u7.u1; ')).toBe('/new-password');
});

test('everybody can open the page to change their password later', async () => {
  for (const who of [OWNER, MANAGER, DESK]) expect(await sentTo('/new-password', who)).toBeNull();
  expect(await sentTo('/new-password', { role: 'trainee' })).toBe('/login');
});

test('the sign-in page and its pictures open for everyone; real pages are guarded', () => {
  const guarded = (path: string) => new RegExp(`^${config.matcher[0]}$`).test(path);
  for (const path of ['/login', '/select-gym', '/api/auth/session', '/logo.svg', '/favicon.ico', '/x.png']) expect(guarded(path)).toBe(false);
  for (const path of ['/', '/members', '/settings', '/pt/review']) expect(guarded(path)).toBe(true);
});
