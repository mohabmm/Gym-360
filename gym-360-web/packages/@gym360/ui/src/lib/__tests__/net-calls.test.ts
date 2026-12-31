import { expect, test } from '@playwright/test';
import axios, { AxiosError, type AxiosAdapter } from 'axios';
import { watchCalls } from '../net-calls';
import type { NetStatus } from '../net-status';
import { failureWords } from '../server-refusal';

const PATIENCE = 20;
const soon = (wait: number) => new Promise<void>((done) => { setTimeout(done, wait); });

/** A client whose calls hang until `answer` or for as long as nobody gives them up; `found` is what a question about the net finds. */
function open(known: NetStatus, found: NetStatus = known) {
  let status = known;
  let answer = () => {};
  const told: string[] = [];
  const net = {
    now: () => status,
    callAnswered: () => { told.push('answered'); },
    callFailed: async () => {
      told.push('failed');
      status = found;
      return status;
    },
  };
  let sent = 0;
  const adapter: AxiosAdapter = (config) => new Promise((resolve, reject) => {
    sent += 1;
    answer = () => resolve({ data: 'saved', status: 200, statusText: '', headers: {}, config });
    config.signal?.addEventListener?.('abort', () => reject(new AxiosError('canceled', 'ERR_CANCELED', config)));
  });
  const client = axios.create({ adapter });
  watchCalls(client, net, PATIENCE);
  return { client, told, sent: () => sent, answer: () => answer() };
}

const words = (error: unknown) => failureWords(error, 'ar');
const refused = (call: Promise<unknown>) => call.then(() => { throw new Error('should fail'); }, (error: unknown) => error);

for (const net of ['noNetwork', 'noInternet'] as const) {
  test(`${net} is known already: Save is refused at once and nothing leaves`, async () => {
    const site = open(net);
    expect(words(await refused(site.client.post('/members', {})))).toBe('مفيش نت. جرّب تاني لما يرجع.');
    expect(site.sent()).toBe(0);
  });
}

// A gym's Wi-Fi whose line is down takes the call and never answers: Save turned for half a minute.
test('a call that hangs in a dead net ends once that is known', async () => {
  const site = open('online', 'noInternet');
  expect(words(await refused(site.client.post('/members', {})))).toBe('مفيش نت. جرّب تاني لما يرجع.');
  expect(site.sent()).toBe(1);
});

for (const found of ['online', 'serverDown'] as const) {
  test(`a call that is only slow is waited for (${found})`, async () => {
    const site = open('online', found);
    const saving = site.client.post('/members', {});
    await soon(PATIENCE * 2);
    site.answer();
    expect((await saving).data).toBe('saved');
    expect(site.told).toEqual(['failed', 'answered']);
  });
}

test('an answer in time asks nothing about the net, then or later', async () => {
  const site = open('online');
  const saving = site.client.post('/members', {});
  await soon(1);
  site.answer();
  await saving;
  await soon(PATIENCE * 2);
  expect(site.told).toEqual(['answered']);
});

test('a sheet of members on its way is not given up: it fills a weak line by itself', async () => {
  const site = open('online', 'noInternet');
  const importing = site.client.post('/imports', new FormData());
  await soon(PATIENCE * 2);
  site.answer();
  expect((await importing).data).toBe('saved');
});
