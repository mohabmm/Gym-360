import { test, expect } from '@playwright/test';
import {
  apiClient, apiDelete, apiGet, apiPatch, apiPost, apiPut, configureApiClient, extractApiErrors,
} from '../api-client';
import { AxiosError } from 'axios';

let headers: Record<string, unknown> = {};
const lines: string[] = [];

/** Answers every call; a status of 400 or more fails like a real server would. */
function answer(status: number, body: unknown) {
  lines.length = 0;
  apiClient.defaults.adapter = async (config) => {
    headers = config.headers as unknown as Record<string, unknown>;
    lines.push(`${config.method} ${config.url} ${JSON.stringify(config.params ?? null)} ${config.data ?? ''}`.trim());
    const response = { data: body, status, statusText: '', headers: {}, config };
    if (status < 400) return response;
    throw new AxiosError(`Request failed with status code ${status}`, 'ERR', config, null, response);
  };
}

const failure = (status: number, body: unknown = {}) => {
  answer(status, body);
  return apiGet('/x').then(() => { throw new Error('should fail'); }, (e: unknown) => e as Error);
};

test('each kind of call sends its own method and body and hands back the answer', async () => {
  answer(200, { data: 7, errors: null });
  const answers = [await apiGet('/a', { q: 1 }), await apiPost('/b', { n: 1 }), await apiPut('/c', { n: 2 }), await apiPatch('/d', { n: 3 }), await apiDelete('/e')];
  expect(answers.map((a) => a.data)).toEqual([7, 7, 7, 7, 7]);
  expect(lines).toEqual(['get /a {"q":1}', 'post /b null {"n":1}', 'put /c null {"n":2}', 'patch /d null {"n":3}', 'delete /e null']);
});

test('calls carry the signed-in token and the open gym, and nothing before sign-in', async () => {
  answer(200, {});
  configureApiClient({ getAccessToken: () => 'tok', getActiveGymId: () => 'g1' });
  await apiGet('/x');
  expect([headers.Authorization, headers['X-Gym-Id']]).toEqual(['Bearer tok', 'g1']);
  configureApiClient({ getAccessToken: () => null });
  await apiGet('/x');
  expect([headers.Authorization, headers['X-Gym-Id']]).toEqual([undefined, undefined]);
});

test('only a rejected session signs the person out', async () => {
  let signOuts = 0;
  configureApiClient({ getAccessToken: () => 'tok', onUnauthorized: () => { signOuts += 1; } });
  await failure(500);
  await failure(403);
  expect(signOuts).toBe(0);
  await failure(401);
  expect(signOuts).toBe(1);
});

/** A server that takes only `good`; lists what each call carried. */
function takesOnly(good: string) {
  const carried: string[] = [];
  apiClient.defaults.adapter = async (config) => {
    const auth = String(config.headers.Authorization);
    carried.push(`${config.method} ${config.data ?? ''} ${auth}`);
    const response = { data: { data: 'done' }, status: auth === `Bearer ${good}` ? 200 : 401, statusText: '', headers: {}, config };
    if (response.status === 200) return response;
    throw new AxiosError('Unauthorized', 'ERR', config, null, response);
  };
  return carried;
}

test('a page left open past the hour: the save goes through with a new token, nobody is signed out', async () => {
  let signOuts = 0;
  configureApiClient({ getAccessToken: () => 'old', renewToken: async () => 'new', onUnauthorized: () => { signOuts += 1; } });
  const carried = takesOnly('new');
  expect((await apiPut('/x', { price: 5 })).data).toBe('done');
  expect(carried).toEqual(['put {"price":5} Bearer old', 'put {"price":5} Bearer new']);
  expect(signOuts).toBe(0);
});

test('a person who may no longer come in is signed out, after one more try at most', async () => {
  for (const [renewed, tries] of [['old', 1], [null, 1], ['also refused', 2]] as const) {
    let signOuts = 0;
    configureApiClient({ getAccessToken: () => 'old', renewToken: async () => renewed, onUnauthorized: () => { signOuts += 1; } });
    const carried = takesOnly('good');
    await expect(apiGet('/x')).rejects.toThrow('Unauthorized');
    expect([carried.length, signOuts], String(renewed)).toEqual([tries, 1]);
  }
});

test("a refusal shows the server's reason and its code", async () => {
  const err = await failure(400, { errors: [{ code: 'GYM_SUSPENDED', message: 'This gym is suspended.' }] });
  expect([err.message, extractApiErrors(err)[0].code]).toEqual(['This gym is suspended.', 'GYM_SUSPENDED']);
  const off = await failure(403, { errors: [{ code: 'FEATURE_DISABLED:classes', message: 'raw' }] });
  expect(off.message).toContain('not available for your gym');
});

test('a failure with no reason still says something', async () => {
  expect(extractApiErrors(await failure(500, { errors: [] }))).toEqual([{ code: 'NETWORK_ERROR', message: 'Request failed with status code 500' }]);
  expect(extractApiErrors(new Error('x'))).toEqual([{ code: 'UNKNOWN', message: 'An unexpected error occurred.' }]);
  expect(extractApiErrors(new AxiosError(''))[0].message).toBe('Network request failed.');
});
