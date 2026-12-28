import { test, expect } from '@playwright/test';
import type { JWT } from 'next-auth/jwt';
import { forgetRenewals } from '@gym360/ui/lib/renew-once';
import { authOptions } from '../auth';
import { isReadOnly } from '../read-only';

const NOW = Date.UTC(2026, 11, 27, 10);
const MINUTE = 60_000;
const realFetch = globalThis.fetch;
const realNow = Date.now;
const calls: { path: string; body: unknown }[] = [];

const accessToken = (claims: object = {}, expiresInMs = 60 * MINUTE) =>
  `h.${Buffer.from(JSON.stringify({ exp: (NOW + expiresInMs) / 1000, ...claims })).toString('base64url')}.s`;

function api(reply: { status?: number; data?: unknown; errors?: { message: string }[] } | Error) {
  calls.length = 0;
  forgetRenewals();
  globalThis.fetch = (async (url: string, init: RequestInit) => {
    calls.push({ path: String(url).split('/api/v1')[1], body: init.body && JSON.parse(String(init.body)) });
    if (reply instanceof Error) throw reply;
    return new Response(JSON.stringify({ data: reply.data, errors: reply.errors }), { status: reply.status ?? 200 });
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

test('a wrong password, an empty form or a broken answer all mean "not signed in"', async () => {
  api({ status: 401 });
  expect(await signIn()).toBeNull();
  expect([await signIn({ ...FORM, email: '' }), await signIn({ ...FORM, password: '' })]).toEqual([null, null]);
  expect(calls).toHaveLength(1);
  api({ data: null });
  expect(await signIn()).toBeNull();
  api({ data: { user: { role: 'admin' }, accessToken: 'not-a-token' } });
  expect(await signIn()).toBeNull();
});

test('while the server is down the admin is told so, not that the password is wrong', async () => {
  for (const reply of [new Error('offline'), { status: 502 }]) {
    api(reply);
    await expect(signIn()).rejects.toThrow('Gym 360 could not be reached. Try again in a moment.');
  }
});

test('a suspended admin hears that the account is suspended', async () => {
  api({ status: 403, errors: [{ message: 'This account has been suspended.' }] });
  await expect(signIn()).rejects.toThrow('This account has been suspended.');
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
  expect(await build({ session: { user: { name: 'Head' } }, token: session({ sub: 'me' }) })).toEqual({ accessToken: session().accessToken, user: { id: 'me', name: 'Head', role: 'admin', adminRole: 'support' } });
});

test('support and analysts only look; an admin and the super admin may change things', () => {
  expect((['support', 'analyst', undefined] as const).map(isReadOnly)).toEqual([true, true, true]);
  expect((['admin', 'super_admin'] as const).map(isReadOnly)).toEqual([false, false]);
});

// The server takes a refresh token once, so the second call used to be refused and signed the person out.
test('a page that wakes up after an hour asks many times at once: one renewal serves them all', async () => {
  api(renewed);
  const wakeUp = () => jwt({ token: session({ expiresAt: NOW - MINUTE }) });
  const tokens = [...(await Promise.all([wakeUp(), wakeUp(), wakeUp()])), await wakeUp()];
  for (const token of tokens) expect(token).toMatchObject(renewed.data);
  expect(calls).toHaveLength(1);
});

const FIRST = { onFirstPassword: true, canSkipNewPassword: true };

test('a new admin is known to use the password somebody gave them, until they choose their own', async () => {
  api({ data: { user: { id: 'u1', role: 'admin', ...FIRST }, accessToken: accessToken(), refreshToken: 'r1' } });
  const token = await jwt({ token: {}, user: await signIn() });
  expect(token).toMatchObject(FIRST);
  const shown = await (authOptions.callbacks!.session as unknown as (a: object) => Promise<object>)({ session: { user: {} }, token });
  expect(shown).toMatchObject({ user: FIRST });

  api({ data: { onFirstPassword: false, canSkipNewPassword: false } });
  expect(await jwt({ token, trigger: 'update', session: { readAgain: true } })).toMatchObject({ onFirstPassword: false, canSkipNewPassword: false });
  expect(calls).toEqual([{ path: '/identity/me', body: undefined }]);
});

test('while the server cannot be asked, or an older one says nothing, where they stand is kept', async () => {
  for (const reply of [new Error('offline'), { status: 502 }, { data: {} }]) {
    api(reply);
    expect(await jwt({ token: session(FIRST), trigger: 'update', session: { readAgain: true } })).toMatchObject(FIRST);
  }
});

test('an open site hears with the next renewal that skipping is over', async () => {
  api({ data: { ...renewed.data, user: { onFirstPassword: true, canSkipNewPassword: false } } });
  expect(await jwt({ token: session({ ...FIRST, expiresAt: NOW - MINUTE }) })).toMatchObject({ onFirstPassword: true, canSkipNewPassword: false });
});
