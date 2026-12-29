import { NOT_STAFF } from '../sign-in-reason';
import { test, expect } from '@playwright/test';
import type { JWT } from 'next-auth/jwt';
import { authOptions, canAccess } from '../auth';

const NOW = Date.UTC(2026, 11, 27, 10);
const MINUTE = 60_000;
const OWNED = [
  { gymId: 'g1', name: 'First', slug: 'first', schemaPrefix: 'g1_' },
  { gymId: 'g2', name: 'Second', slug: 'second', schemaPrefix: 'g2_' },
];

const accessToken = (claims: object = {}, expiresInMs = 60 * MINUTE) =>
  `h.${Buffer.from(JSON.stringify({ exp: (NOW + expiresInMs) / 1000, ...claims })).toString('base64url')}.s`;

type Reply = { status?: number; data?: unknown; errors?: { message: string }[] } | Error;
const calls: { path: string; body?: unknown; auth?: string }[] = [];
const realFetch = globalThis.fetch;
const realNow = Date.now;

/** The API answers per path; everything asked of it is recorded in `calls`. */
function api(replies: Record<string, Reply>) {
  calls.length = 0;
  globalThis.fetch = (async (url: string, init: RequestInit = {}) => {
    const path = String(url).split('/api/v1')[1];
    const auth = (init.headers as Record<string, string>)?.Authorization;
    calls.push({ path, body: init.body ? JSON.parse(String(init.body)) : undefined, auth });
    const reply = replies[path] ?? { status: 500 };
    if (reply instanceof Error) throw reply;
    return new Response(JSON.stringify({ data: reply.data, errors: reply.errors }), { status: reply.status ?? 200 });
  }) as typeof fetch;
}

test.beforeEach(() => { Date.now = () => NOW; });
test.afterEach(() => { Date.now = realNow; globalThis.fetch = realFetch; });

type SignIn = (credentials?: Record<string, string>) => Promise<Record<string, unknown> | null>;
const signIn = (credentials = { email: 'a@x.com', password: 'pw' }) =>
  ((authOptions.providers[0] as unknown as { options: { authorize: SignIn } }).options.authorize)(credentials);
const jwt = (args: object) => (authOptions.callbacks!.jwt as unknown as (a: object) => Promise<JWT>)(args);

const loginAs = (user: object, claims: object = {}) =>
  api({ '/identity/login': { data: { accessToken: accessToken(claims), refreshToken: 'r1', user: { id: 'u1', email: 'a@x.com', ...user } } } });

test('a receptionist signs in to their own gym', async () => {
  loginAs({ role: 'GymStaff', staffSubRole: 'Receptionist', firstName: 'Nada', lastName: 'Ali', gymId: 'g1', gymName: 'First' });
  expect(await signIn()).toMatchObject({ id: 'u1', name: 'Nada Ali', role: 'gym_staff', staffSubRole: 'receptionist', gymId: 'g1', gymName: 'First', refreshToken: 'r1' });
  expect(calls[0]).toMatchObject({ path: '/identity/login', body: { email: 'a@x.com', password: 'pw' } });
});

test('members and coaches cannot sign in to the staff site, and are told it is not theirs', async () => {
  for (const role of ['Trainee', 'Trainer', 'Admin', '', undefined]) {
    loginAs({ role });
    await expect(signIn()).rejects.toThrow(NOT_STAFF);
  }
});

for (const [name, user, claims, expected] of [
  ['the role in the account', { role: 'staff', staffSubRole: 'Manager' }, { staffSubRole: 'Receptionist' }, 'manager'],
  ['the role in the token', { role: 'staff' }, { staffSubRole: 'Manager' }, 'manager'],
  ['an owner with no written role', { role: 'owner' }, {}, 'owner'],
  ['staff with no written role get the least access', { role: 'staff' }, { staffRole: 'staff' }, 'receptionist'],
] as const) {
  test(`who can do what comes from ${name}`, async () => {
    loginAs(user, claims);
    expect((await signIn())?.staffSubRole).toBe(expected);
  });
}

test('the gym comes from the account, else from the token; the name falls back to the email', async () => {
  loginAs({ role: 'staff' }, { gymId: 'g7', schemaPrefix: 'g7_', ownerId: 'o1', principalType: 'Staff' });
  expect(await signIn()).toMatchObject({ gymId: 'g7', schemaPrefix: 'g7_', ownerId: 'o1', principalType: 'Staff', name: 'a@x.com', ownedGyms: [] });
});

test('a wrong password, an empty form or a broken answer all mean "not signed in"', async () => {
  api({ '/identity/login': { status: 401 } });
  expect(await signIn()).toBeNull();
  expect(await signIn({ email: '', password: 'pw' })).toBeNull();
  expect(await signIn({ email: 'a@x.com', password: '' })).toBeNull();
  expect(calls).toHaveLength(1);
  api({ '/identity/login': { data: null } });
  expect(await signIn()).toBeNull();
  api({ '/identity/login': { data: { accessToken: 'not-a-token', user: { role: 'staff' } } } });
  expect(await signIn()).toBeNull();
});

test('while the server is down the desk is told so, not that the password is wrong', async () => {
  for (const reply of [new Error('offline'), { status: 502 }]) {
    api({ '/identity/login': reply });
    await expect(signIn()).rejects.toThrow('Gym 360 could not be reached. Try again in a moment.');
  }
});

test('a suspended account hears that it is suspended', async () => {
  api({ '/identity/login': { status: 403, errors: [{ message: 'This account has been suspended.' }] } });
  await expect(signIn()).rejects.toThrow('This account has been suspended.');
  api({ '/identity/login': { status: 403 } });
  await expect(signIn()).rejects.toThrow('This account cannot sign in.');
});

let sessions = 0;

const session = (extra: Partial<JWT> = {}): JWT => ({
  accessToken: accessToken(), refreshToken: `r1-${sessions += 1}`, role: 'gym_staff', staffSubRole: 'manager', gymId: 'g1', gymName: 'First',
  accessTokenExpires: NOW + 60 * MINUTE, ctxRefreshedAt: NOW, ...extra,
} as JWT);

const refreshed = (claims = {}) => ({ data: { accessToken: accessToken(claims, 120 * MINUTE), refreshToken: 'r2' } });
const me = (data: object) => ({ data: { gymId: 'g1', gymName: 'First', ownedGyms: [], ...data } });

test('signing in keeps the token, its end time and the gym in the session', async () => {
  api({});
  const token = await jwt({ token: {}, user: { ...session({ refreshToken: 'r1' }), id: 'u1', email: 'a@x.com', name: 'x', ownedGyms: OWNED } });
  expect(token).toMatchObject({ refreshToken: 'r1', gymId: 'g1', staffSubRole: 'manager', accessTokenExpires: NOW + 60 * MINUTE, ctxRefreshedAt: NOW, ownedGyms: OWNED });
  expect(calls).toEqual([]);
});

test('a first password is known from the sign-in, stays in the session, and is over once the server says so', async () => {
  loginAs({ role: 'staff', onFirstPassword: true, canSkipNewPassword: true });
  const user = await signIn();
  expect(user).toMatchObject({ onFirstPassword: true, canSkipNewPassword: true });
  const token = await jwt({ token: {}, user: { ...session(), ...user } });
  const shown = await (authOptions.callbacks!.session as unknown as (a: object) => Promise<{ user: object }>)({ session: { user: {} }, token });
  expect(shown.user).toMatchObject({ onFirstPassword: true, canSkipNewPassword: true });

  api({ '/identity/me': me({ onFirstPassword: false }) });
  expect(await jwt({ token, trigger: 'update', session: { readAgain: true } })).toMatchObject({ onFirstPassword: false, canSkipNewPassword: false });
});

// The super admin switched skipping off while the desk had the site open.
test('an open site hears within a minute that skipping is over', async () => {
  api({ '/identity/me': me({ onFirstPassword: true, canSkipNewPassword: false }) });
  const token = session({ onFirstPassword: true, canSkipNewPassword: true, ctxRefreshedAt: NOW - 61_000 });
  expect(await jwt({ token })).toMatchObject({ onFirstPassword: true, canSkipNewPassword: false });
});

test('a fresh session makes no calls', async () => {
  api({});
  const token = session();
  expect(await jwt({ token })).toEqual(token);
  expect(calls).toEqual([]);
});

test('the desk stays signed in all day: the token is renewed a minute before it runs out', async () => {
  api({ '/identity/refresh-token': refreshed(), '/identity/me': me({}) });
  const token = await jwt({ token: session({ refreshToken: 'desk', accessTokenExpires: NOW + 59_000 }) });
  expect(calls.map((c) => c.path)).toEqual(['/identity/refresh-token', '/identity/me']);
  expect(calls[0].body).toEqual({ refreshToken: 'desk' });
  expect(calls[1].auth).toBe(`Bearer ${token.accessToken}`);
  expect(token).toMatchObject({ refreshToken: 'r2', accessTokenExpires: NOW + 120 * MINUTE });
});

test('a manager made receptionist loses the manager pages at the next renewal, and keeps the role when the token names none', async () => {
  api({ '/identity/refresh-token': refreshed({ staffSubRole: 'Receptionist' }), '/identity/me': me({}) });
  expect(await jwt({ token: session({ accessTokenExpires: NOW }) })).toMatchObject({ staffSubRole: 'receptionist' });
  api({ '/identity/refresh-token': refreshed(), '/identity/me': me({}) });
  expect(await jwt({ token: session({ accessTokenExpires: NOW }) })).toMatchObject({ staffSubRole: 'manager' });
});

test('after a renewal the gym is the one the server names now; when it cannot say, the old one stays', async () => {
  const over = { accessTokenExpires: NOW };
  api({ '/identity/refresh-token': refreshed(), '/identity/me': me({ gymId: 'g9', gymName: 'Ninth' }) });
  expect(await jwt({ token: session(over) })).toMatchObject({ gymId: 'g9', gymName: 'Ninth', ctxRefreshedAt: NOW });
  for (const reply of [{ status: 500 }, { status: 401 }]) {
    api({ '/identity/refresh-token': refreshed(), '/identity/me': reply });
    expect(await jwt({ token: session(over) })).toMatchObject({ gymId: 'g1', gymName: 'First', refreshToken: 'r2' });
  }
});

test('a session with nothing to renew with is not renewed; it ends with its token', async () => {
  api({});
  const token = session({ refreshToken: '', accessTokenExpires: NOW + 1000 });
  expect((await jwt({ token })).accessToken).toBe(token.accessToken);
  expect(calls).toEqual([]);
});

test('a failed renewal signs out only when the token is really over', async () => {
  api({ '/identity/refresh-token': { status: 401 } });
  const stillValid = session({ accessTokenExpires: NOW + 30_000 });
  expect((await jwt({ token: { ...stillValid } })).accessToken).toBe(stillValid.accessToken);
  expect((await jwt({ token: session({ accessTokenExpires: NOW }) })).accessToken).toBe('');
  api({ '/identity/refresh-token': refreshed(), '/identity/me': me({}) });
  expect(await jwt({ token: session({ accessToken: '' }) })).toMatchObject({ refreshToken: 'r2', accessToken: refreshed().data.accessToken });
});

test('half an answer to a renewal is not taken as a new token', async () => {
  for (const reply of [{ data: { accessToken: accessToken() } }, { data: null }, new Error('offline')]) {
    api({ '/identity/refresh-token': reply });
    expect((await jwt({ token: session({ refreshToken: 'half', accessTokenExpires: NOW - 1 }) })).refreshToken).toBe('half');
  }
});

test('back from lunch, a page that asks for ten things at once renews once and stays signed in', async () => {
  let used = 0;
  api({ '/identity/me': me({}) });
  const answers = globalThis.fetch;
  globalThis.fetch = (async (url: string, init: RequestInit) => {
    if (!String(url).endsWith('/identity/refresh-token')) return answers(url, init);
    used += 1; // like the real server: the token is good for one use
    return new Response(JSON.stringify(used === 1 ? refreshed() : { data: null }), { status: used === 1 ? 200 : 401 });
  }) as typeof fetch;
  const old = session({ accessTokenExpires: NOW - 30 * MINUTE });
  const together = await Promise.all(Array.from({ length: 10 }, () => jwt({ token: { ...old } })));
  const late = await jwt({ token: { ...old } });
  for (const token of [...together, late]) expect(token).toMatchObject({ accessToken: refreshed().data.accessToken, refreshToken: 'r2' });
});

test('a renewal that failed is tried again by the next call', async () => {
  const old = session({ accessToken: '' });
  api({ '/identity/refresh-token': new Error('offline') });
  expect((await jwt({ token: { ...old } })).accessToken).toBe('');
  api({ '/identity/refresh-token': refreshed(), '/identity/me': me({}) });
  expect((await jwt({ token: { ...old } })).refreshToken).toBe('r2');
});

test('a member of staff moved to another gym sees the new gym within a minute', async () => {
  api({ '/identity/me': me({ gymId: 'g9', gymName: 'Ninth' }) });
  expect(await jwt({ token: session({ ctxRefreshedAt: NOW - MINUTE }) })).toMatchObject({ gymId: 'g1' });
  expect(await jwt({ token: session({ ctxRefreshedAt: NOW - MINUTE - 1 }) })).toMatchObject({ gymId: 'g9', gymName: 'Ninth', ctxRefreshedAt: NOW });
});

test('when the server cannot say, the gym stays as it was', async () => {
  for (const reply of [{ status: 500 }, { data: null }, new Error('offline')]) {
    api({ '/identity/me': reply });
    expect(await jwt({ token: session({ ctxRefreshedAt: 0 }) })).toMatchObject({ gymId: 'g1', ctxRefreshedAt: NOW });
  }
});

test('a token the server rejects is renewed once, else the person signs in again', async () => {
  api({ '/identity/me': { status: 401 }, '/identity/refresh-token': refreshed() });
  expect((await jwt({ token: session({ ctxRefreshedAt: 0 }) })).refreshToken).toBe('r2');
  api({ '/identity/me': { status: 401 }, '/identity/refresh-token': { status: 401 } });
  expect((await jwt({ token: session({ ctxRefreshedAt: 0 }) })).accessToken).toBe('');
});

const owner = (extra: Partial<JWT> = {}) => session({ role: 'gym_owner', ownedGyms: OWNED, gymId: 'g2', gymName: 'Second', ctxRefreshedAt: 0, ...extra });

test('an owner keeps the gym they picked, although the server reports none for owners', async () => {
  api({ '/identity/me': me({ gymId: null, gymName: null, ownedGyms: [OWNED[0], { ...OWNED[1], name: 'Second (new name)' }] }) });
  expect(await jwt({ token: owner() })).toMatchObject({ gymId: 'g2', gymName: 'Second (new name)' });
});

test('what the server says about the person is kept: owner number and kind of account', async () => {
  api({ '/identity/me': me({ ownedGyms: OWNED, principalType: 'Owner', ownerId: 'o7' }) });
  expect(await jwt({ token: owner({ principalType: 'Staff' }) })).toMatchObject({ principalType: 'Owner', ownerId: 'o7' });
  api({ '/identity/me': me({ ownedGyms: OWNED }) });
  expect(await jwt({ token: owner({ principalType: 'Owner' }) })).toMatchObject({ principalType: 'Owner', ownerId: null });
});

test('an owner whose gym is gone picks again', async () => {
  api({ '/identity/me': me({ gymId: null, ownedGyms: [OWNED[0]] }) });
  expect(await jwt({ token: owner() })).toMatchObject({ gymId: '', gymName: '', ownedGyms: [OWNED[0]] });
});

test("picking a gym also keeps that gym's refresh token, so its screens still work an hour later", async () => {
  api({ '/identity/refresh-token': refreshed(), '/identity/me': me({ ownedGyms: OWNED }) });
  const picked = await jwt({
    token: owner({ gymId: '' }), trigger: 'update',
    session: { accessToken: accessToken({}, 60 * MINUTE), refreshToken: 'gym-refresh', gymId: 'g1', gymName: 'First', schemaPrefix: 'g1_' },
  });
  expect(picked).toMatchObject({ gymId: 'g1', gymName: 'First', schemaPrefix: 'g1_', accessTokenExpires: NOW + 60 * MINUTE, ctxRefreshedAt: NOW });
  await jwt({ token: { ...picked, accessTokenExpires: NOW + 1000 } });
  expect(calls[0].body).toEqual({ refreshToken: 'gym-refresh' });
});

test('the desk signs in once a day', () => {
  expect(authOptions.session?.maxAge).toBe(86_400);
});

test('an update that names nothing changes nothing', async () => {
  const token = session();
  expect(await jwt({ token: { ...token }, trigger: 'update', session: {} })).toEqual(token);
});

test('the pages get who is signed in, their role and their gym', async () => {
  const build = authOptions.callbacks!.session as unknown as (a: object) => Promise<{ accessToken: string; user: object }>;
  const result = await build({ session: { user: {} }, token: { ...session(), sub: 'u1', ownedGyms: OWNED } });
  expect(result.user).toMatchObject({ id: 'u1', role: 'gym_staff', staffSubRole: 'manager', gymId: 'g1', gymName: 'First', ownedGyms: OWNED });
  expect(result.accessToken).toBe(session().accessToken);
  expect((await build({ session: { user: {} }, token: session() })).user).toMatchObject({ id: '' });
});

test('an owner may do everything, a manager runs the gym but not its settings, the desk only looks after the desk', () => {
  expect([canAccess('owner', 'manage_settings'), canAccess('owner', 'manage_billing')]).toEqual([true, true]);
  expect([canAccess('manager', 'manage_staff'), canAccess('manager', 'manage_settings')]).toEqual([true, false]);
  expect([canAccess('receptionist', 'manage_check_ins'), canAccess('receptionist', 'manage_staff'), canAccess('receptionist', 'view_analytics')]).toEqual([true, false, false]);
  expect(canAccess('unknown' as never, 'manage_staff')).toBe(false);
});
