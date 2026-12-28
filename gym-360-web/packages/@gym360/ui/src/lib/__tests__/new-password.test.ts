import { test, expect } from '@playwright/test';
import { forwardPasswordChange } from '../change-password-server';
import { changePassword, cookieValue, formProblem, mustChoosePassword, SKIPPED_COOKIE, skippedCookie } from '../new-password';
import { newPasswordText, problemText, type AccountJob } from '../new-password-text';

const realFetch = globalThis.fetch;
test.afterEach(() => { globalThis.fetch = realFetch; });

/** The next request is answered with `body`; what was asked is returned. */
function answers(status: number, body: unknown) {
  const asked: { url: string; auth?: string; body: unknown }[] = [];
  globalThis.fetch = (async (url: string, init: RequestInit) => {
    asked.push({ url, auth: (init.headers as Record<string, string>).Authorization, body: JSON.parse(String(init.body)) });
    return new Response(JSON.stringify(body), { status });
  }) as typeof fetch;
  return asked;
}

const FIRST = { onFirstPassword: true, canSkipNewPassword: true };
const skipped = (...ids: string[]) => ids.reduce((cookies, id) => skippedCookie(cookies, { id }).split(';')[0], '');
const inBrowser = (cookies: string) => cookieValue(cookies, SKIPPED_COOKIE);

test('someone on a first password must choose one; someone with their own is left alone', () => {
  expect(mustChoosePassword(FIRST, 'u1', undefined)).toBe(true);
  expect(mustChoosePassword({ onFirstPassword: false }, 'u1', undefined)).toBe(false);
  expect(mustChoosePassword({}, 'u1', undefined)).toBe(false);
});

test('a skip is kept for each person who uses this browser, and for nobody else', () => {
  const cookies = `theme=dark; ${skipped('u1', 'u2', 'u1')}`;
  expect(inBrowser(cookies)).toBe('u1.u2');
  for (const [id, asked] of [['u1', false], ['u2', false], ['u3', true]] as const) expect(mustChoosePassword(FIRST, id, inBrowser(cookies))).toBe(asked);
});

test('a skip counts for nothing once the super admin switches skipping off', () => {
  expect(mustChoosePassword({ onFirstPassword: true, canSkipNewPassword: false }, 'u1', inBrowser(skipped('u1')))).toBe(true);
});

const FORM = { current: 'given-one-1', next: 'mine-now-9', again: 'mine-now-9' };

test('the form says what is missing before it is sent', () => {
  expect(formProblem(FORM)).toBeNull();
  for (const [change, problem] of [
    [{ current: '' }, 'noCurrent'], [{ next: 'short12', again: 'short12' }, 'short'],
    [{ next: 'given-one-1', again: 'given-one-1' }, 'unchanged'], [{ again: 'mine-now-8' }, 'mismatch'],
  ] as const) expect(formProblem({ ...FORM, ...change })).toBe(problem);
});

for (const [status, code, problem] of [
  [400, 'User.PasswordIsTheSharedOne', 'shared'],
  [400, 'User.PasswordNotChanged', 'unchanged'],
  [401, 'User.InvalidCredentials', 'wrongCurrent'],
  [400, 'VALIDATION_ERROR', 'weak'],
  [401, undefined, 'signedOut'],
  [502, undefined, 'failed'],
] as const) {
  test(`the server says ${status} ${code ?? ''}: the person is told "${problem}"`, async () => {
    answers(status, { code });
    expect(await changePassword(FORM)).toBe(problem);
  });
}

test('saved: nothing is wrong; no network: it can be tried again', async () => {
  const asked = answers(200, {});
  expect(await changePassword(FORM)).toBeNull();
  expect(asked).toEqual([{ url: '/api/change-password', auth: undefined, body: { currentPassword: 'given-one-1', newPassword: 'mine-now-9' } }]);
  globalThis.fetch = (async () => { throw new Error('offline'); }) as typeof fetch;
  expect(await changePassword(FORM)).toBe('failed');
});

test('the API is told which session to keep, so this browser stays signed in', async () => {
  const asked = answers(200, { data: null });
  const change = { currentPassword: 'given-one-1', newPassword: 'mine-now-9' };
  expect(await forwardPasswordChange({ accessToken: 'jwt', refreshToken: 'r1' }, change)).toEqual({ status: 200 });
  expect(asked[0]).toMatchObject({ auth: 'Bearer jwt', body: { ...change, refreshToken: 'r1' } });
  expect(asked[0].url).toMatch(/\/api\/v1\/identity\/change-password$/);
});

test('a refusal passes on the code only; nobody signed in or no API sends nothing back but the status', async () => {
  const asked = answers(400, { errors: [{ code: 'User.PasswordNotChanged', message: 'internal words' }] });
  expect(await forwardPasswordChange({ accessToken: 'jwt' }, {})).toEqual({ status: 400, code: 'User.PasswordNotChanged' });
  expect(await forwardPasswordChange(null, {})).toEqual({ status: 401 });
  expect(await forwardPasswordChange({ accessToken: '' }, {})).toEqual({ status: 401 });
  expect(asked).toHaveLength(1);
  globalThis.fetch = (async () => { throw new Error('down'); }) as typeof fetch;
  expect(await forwardPasswordChange({ accessToken: 'jwt' }, {})).toEqual({ status: 502 });
});

// Only the owner can help a manager: "ask your manager" sent people to somebody whose button did nothing.
test('who typed a wrong current password is told who can give them a new one', () => {
  const told = (job: AccountJob) => problemText(newPasswordText('en'), 'wrongCurrent', job);
  expect(told('receptionist')).toContain('ask your manager or the owner');
  expect(told('manager')).toContain('ask the owner');
  expect(told('owner')).toContain('ask the Gym 360 team');
  expect(told('platform_admin')).toBe('The current password is not right.');
  expect(problemText(newPasswordText('ar'), 'wrongCurrent', 'manager')).toContain('من المالك');
  expect(problemText(newPasswordText('en'), 'short', 'manager')).toBe('At least 8 characters');
});
