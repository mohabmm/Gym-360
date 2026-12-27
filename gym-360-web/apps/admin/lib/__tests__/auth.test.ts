import { test, expect } from '@playwright/test';
import type { JWT } from 'next-auth/jwt';
import { ADMIN_ACCESS, authOptions, canAccessRoute } from '../auth';
import { isReadOnly } from '../read-only';

const NOW = Date.UTC(2026, 11, 27, 10);
const MINUTE = 60_000;
const realFetch = globalThis.fetch;
const realNow = Date.now;
const calls: { path: string; body: unknown }[] = [];

const accessToken = (claims: object = {}, expiresInMs = 60 * MINUTE) =>
  `h.${Buffer.from(JSON.stringify({ exp: (NOW + expiresInMs) / 1000, ...claims })).toString('base64url')}.s`;

function api(reply: { status?: number; data?: unknown } | Error) {
  calls.length = 0;
  globalThis.fetch = (async (url: string, init: RequestInit) => {
    calls.push({ path: String(url).split('/api/v1')[1], body: JSON.parse(String(init.body)) });
    if (reply instanceof Error) throw reply;
    return new Response(JSON.stringify({ data: reply.data }), { status: reply.status ?? 200 });
  }) as typeof fetch;
}

test.beforeEach(() => { Date.now = () => NOW; });
test.afterEach(() => { Date.now = realNow; globalThis.fetch = realFetch; });

const FORM = { email: 'a@x.com', password: 'pw' };
const signIn = (form: object | undefined = FORM) =>
  (authOptions.providers[0] as unknown as { options: { authorize: (f?: object) => Promise<object | null> } }).options.authorize(form);
const jwt = (args: object) => (authOptions.callbacks!.jwt as unknown as (a: object) => Promise<JWT>)(args);
const login = (role: string, claims: object = {}) =>
  api({ data: { user: { id: 'u1', email: 'a@x.com', firstName: 'Moe', lastName: 'A', role }, accessToken: accessToken(claims), refreshToken: 'r1' } });

test('a platform admin signs in with the admin role written in the token', async () => {
  for (const role of ['admin', 'platform_admin']) {
    login(role, { adminRole: 'support' });
    expect(await signIn()).toMatchObject({ id: 'u1', name: 'Moe A', role, adminRole: 'support', refreshToken: 'r1' });
  }
  expect(calls).toEqual([{ path: '/identity/login', body: FORM }]);
});

test('gym owners, staff, coaches and members cannot sign in to the super admin site', async () => {
  for (const role of ['owner', 'gym_owner', 'staff', 'trainer', 'trainee', 'Admin', '']) {
    login(role, { adminRole: 'super_admin' });
    expect(await signIn()).toBeNull();
  }
});

test('an admin with no written role is a plain admin, never a super admin', async () => {
  login('admin');
  expect(await signIn()).toMatchObject({ adminRole: 'admin' });
});

test('a wrong password, an empty form, a broken answer or no network all mean "not signed in"', async () => {
  api({ status: 401 });
  expect(await signIn()).toBeNull();
  expect([await signIn({ ...FORM, email: '' }), await signIn({ ...FORM, password: '' })]).toEqual([null, null]);
  expect(calls).toHaveLength(1);
  api({ data: null });
  expect(await signIn()).toBeNull();
  api(new Error('offline'));
  expect(await signIn()).toBeNull();
});

const session = (extra: Partial<JWT> = {}) =>
  ({ accessToken: accessToken(), refreshToken: 'r1', expiresAt: NOW + 60 * MINUTE, role: 'admin', adminRole: 'support', ...extra }) as JWT;
const renewed = { data: { accessToken: accessToken({}, 120 * MINUTE), refreshToken: 'r2' } };

test('signing in keeps the token, its end time and the role', async () => {
  const token = await jwt({ token: {}, user: session() });
  expect(token).toEqual(session());
  expect((await jwt({ token: {}, user: session({ accessToken: 'broken' }) })).expiresAt).toBe(0);
});

test('the token is renewed a minute before it ends, and the role stays', async () => {
  api(renewed);
  expect(await jwt({ token: session({ expiresAt: NOW + MINUTE }) })).toMatchObject({ refreshToken: 'r1' });
  expect(calls).toEqual([]);
  expect(await jwt({ token: session({ expiresAt: NOW + MINUTE - 1 }) })).toEqual({ ...session(), ...renewed.data, expiresAt: NOW + 120 * MINUTE });
  expect(calls).toEqual([{ path: '/identity/refresh-token', body: { refreshToken: 'r1' } }]);
});

test('a blank token is recovered; without a refresh token nothing is asked', async () => {
  api(renewed);
  expect(await jwt({ token: session({ accessToken: '', expiresAt: 0 }) })).toMatchObject(renewed.data);
  api(renewed);
  await jwt({ token: session({ refreshToken: '', expiresAt: NOW - 1 }) });
  expect(calls).toEqual([]);
});

test('a failed renewal signs out only when the token is really over', async () => {
  for (const reply of [{ status: 401 }, { data: null }, { data: { accessToken: 'x' } }, { data: { refreshToken: 'x' } }, new Error('offline')]) {
    api(reply);
    expect((await jwt({ token: session({ expiresAt: NOW + 30_000 }) })).accessToken).toBe(session().accessToken);
    expect((await jwt({ token: session({ expiresAt: NOW }) })).accessToken).toBe('');
  }
});

test('an admin signs in again after a day at the latest', () => {
  expect(authOptions.session?.maxAge).toBe(86_400);
});

test('the pages get the token and the role', async () => {
  const build = authOptions.callbacks!.session as unknown as (a: object) => Promise<unknown>;
  expect(await build({ session: { user: { name: 'Head' } }, token: session() })).toEqual({ accessToken: session().accessToken, user: { name: 'Head', role: 'admin', adminRole: 'support' } });
});

test('who may open what, per the access table', () => {
  const open = (role: 'super_admin' | 'admin' | 'support' | 'analyst') => Object.keys(ADMIN_ACCESS).filter((path) => canAccessRoute(role, path));
  expect(open('super_admin')).toEqual(Object.keys(ADMIN_ACCESS));
  expect(open('admin')).toEqual(Object.keys(ADMIN_ACCESS).filter((p) => p !== '/settings'));
  expect(open('support')).toEqual(['/', '/gyms', '/users', '/analytics']);
  expect(open('analyst')).toEqual(['/', '/analytics', '/analytics/churn']);
});

test('the closest rule decides: a gym page follows /gyms, onboarding follows its own', () => {
  expect([canAccessRoute('support', '/gyms/g1'), canAccessRoute('support', '/gyms/onboarding'), canAccessRoute('analyst', '/gyms/g1'), canAccessRoute('analyst', '/gymsx')]).toEqual([true, false, false, true]);
  expect((['support', 'analyst', undefined] as const).map(isReadOnly)).toEqual([true, true, true]);
  expect((['admin', 'super_admin'] as const).map(isReadOnly)).toEqual([false, false]);
});
