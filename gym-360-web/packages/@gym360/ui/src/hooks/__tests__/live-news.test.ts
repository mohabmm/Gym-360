import { test, expect } from '@playwright/test';
import { goLive, nextTryIn, type LiveHub } from '../use-signalr';

/** The server's live address: it remembers what it was asked and can drop the line. */
function liveServer({ down = false } = {}) {
  const asked: string[] = [];
  const line: Record<string, () => void> = {};
  const hub = {
    start: async () => { if (down) throw new Error('no network'); },
    invoke: async (method: string, ...args: unknown[]) => { asked.push([method, ...args].join(' ')); },
    onclose: (cb: () => void) => { line.close = cb; },
    onreconnecting: (cb: () => void) => { line.drop = cb; },
    onreconnected: (cb: () => void) => { line.back = cb; },
  } as unknown as LiveHub;
  return { hub, asked, line };
}

// The server tells a gym's changes only to those who asked for that gym: a feature the super
// admin switched on stayed hidden on the reception's open page.
test('the site asks for its own gym, and again when the line comes back', async () => {
  const { hub, asked, line } = liveServer();
  const states: string[] = [];
  await goLive(hub, { gymId: 'g1', onState: (s) => states.push(s) });
  expect(asked).toEqual(['SubscribeToGym g1']);
  line.drop();
  line.back();
  line.close();
  expect(asked).toEqual(['SubscribeToGym g1', 'SubscribeToGym g1']);
  expect(states).toEqual(['Connected', 'Reconnecting', 'Connected', 'Disconnected']);
});

test('the chat, which has no gym to follow, only connects', async () => {
  const { hub, asked } = liveServer();
  await goLive(hub, { onState: () => {} });
  expect(asked).toEqual([]);
});

test('with no connection the page goes on without live news', async () => {
  const { hub, asked } = liveServer({ down: true });
  const states: string[] = [];
  await goLive(hub, { gymId: 'g1', onState: (s) => states.push(s) });
  expect([asked, states]).toEqual([[], []]);
});

test('after the server was away for minutes the line still comes back, without hammering it', () => {
  const firstTenMinutes = [...Array(14).keys()].map(nextTryIn);
  expect(firstTenMinutes.reduce((sum, wait) => sum + wait, 0)).toBeGreaterThan(9 * 60_000);
  expect(Math.max(...firstTenMinutes)).toBeLessThanOrEqual(60_000);
});
