import { test, expect } from '@playwright/test';
import apiClient from '../api-client';
import { apiErrorMessage, apiErrorStatus } from '../api-error';
import { ApiFailure, fakeNetwork } from './support';

const failWith = async (status: number, body: unknown) => {
  fakeNetwork(apiClient, { 'GET /x': new ApiFailure(status, body) });
  return apiClient.get('/x').then(() => null, (e: unknown) => e as Error);
};

/** A pretend browser: the signed-in session comes from next-auth's own endpoint. */
async function inBrowser<T>(session: object, work: (page: { location: { href: string } }) => Promise<T>) {
  const page = { location: { href: '/members' }, dispatchEvent: () => true, addEventListener() {}, removeEventListener() {} };
  const real = globalThis.fetch;
  Object.assign(globalThis, { window: page });
  globalThis.fetch = (async () => new Response(JSON.stringify(session))) as typeof fetch;
  try {
    return await work(page);
  } finally {
    globalThis.fetch = real;
    delete (globalThis as { window?: unknown }).window;
  }
}

test("the person sees the server's own reason, not \"status code 400\"", async () => {
  const err = await failWith(400, { errors: [{ code: 'X', message: 'This phone is already registered.' }] });
  expect(err?.message).toBe('This phone is already registered.');
  expect(apiErrorMessage(err, 'Failed.')).toBe('This phone is already registered.');
  expect(apiErrorStatus(err)).toBe(400);
});

test('without a reason the page uses its own words', async () => {
  const err = await failWith(500, { errors: [] });
  expect(apiErrorMessage(err, 'Failed to save.')).toBe('Failed to save.');
  expect([apiErrorMessage(null, 'Failed.'), apiErrorStatus(new Error('offline'))]).toEqual(['Failed.', undefined]);
});

test('a switched-off feature is explained in plain words', async () => {
  const err = await failWith(403, { errors: [{ code: 'FEATURE_DISABLED:classes', message: 'raw' }] });
  expect(err?.message).toContain('not available for your gym');
  expect((await failWith(403, { errors: [{ code: 'FORBIDDEN', message: 'Owners only.' }] }))?.message).toBe('Owners only.');
});

test('every request carries who is asking and for which gym', async () => {
  let headers: Record<string, unknown> = {};
  apiClient.defaults.adapter = async (config) => {
    headers = config.headers as unknown as Record<string, unknown>;
    return { data: {}, status: 200, statusText: '', headers: {}, config };
  };
  await inBrowser({ accessToken: 'tok', user: { gymId: 'gym-9' } }, () => apiClient.get('/x'));
  expect([headers.Authorization, headers['X-Gym-Id']]).toEqual(['Bearer tok', 'gym-9']);
  await inBrowser({}, () => apiClient.get('/x'));
  expect([headers.Authorization, headers['X-Gym-Id']]).toEqual([undefined, undefined]);
});

test('a rejected session goes back to the sign-in page; other failures stay on the page', async () => {
  const after = (status: number) => inBrowser({}, async (page) => { await failWith(status, {}); return page.location.href; });
  expect(await after(401)).toBe('/login');
  expect(await after(500)).toBe('/members');
});
