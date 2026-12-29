import { test, expect } from '@playwright/test';
import apiClient from '../api-client';
import { useMemberSessions, useTakeSessionBack } from '../hooks/useMemberSessions';
import { ApiFailure, fakeNetwork, GYM, renderHook, runQuery } from './support';

// A session recorded for the wrong member could not be taken back from the site at all.
test("the desk sees a member's sessions, the newest first", async () => {
  const sent = fakeNetwork(apiClient, {
    'GET /scheduling/sessions': { items: [{ id: 'old', scheduledAt: '2026-12-01T18:00:00Z' }, { id: 'new', scheduledAt: '2026-12-20T18:00:00Z' }] },
  });
  const { data } = await runQuery(() => useMemberSessions('m1'));
  expect(data?.map((s) => s.id)).toEqual(['new', 'old']);
  expect(sent[0].url).toBe('/scheduling/sessions');
});

const REVERSE = '/scheduling/sessions/s1/reverse';
const TAKE_BACK = { sessionId: 's1', reason: 'Wrong member', packageId: 'k1' };

/** Presses "take back" on a page that shows these packages; gives back what it shows then, what it asks for at once and what it asks for later. */
async function takeBackOn(packages: object[], answer?: unknown) {
  const sent = fakeNetwork(apiClient, { [`POST ${REVERSE}`]: answer });
  const { result, client } = renderHook(useTakeSessionBack);
  client.setQueryData(['packages', GYM, 'member', 'm1'], packages);
  const asked: unknown[] = [];
  client.invalidateQueries = (async (filters: { queryKey: unknown[] }) => void asked.push(filters.queryKey[0])) as never;
  const later: (() => void)[] = [];
  const realTimer = globalThis.setTimeout;
  globalThis.setTimeout = ((work: () => void, wait: number) => (wait >= 1000 ? later.push(work) : realTimer(work, wait))) as never;
  try {
    await result.mutateAsync(TAKE_BACK).catch(() => null);
  } finally {
    globalThis.setTimeout = realTimer;
  }
  const atOnce = [...asked];
  asked.length = 0;
  later.forEach((work) => work());
  return { sent, atOnce, later: asked, shown: client.getQueryData<{ remainingSessions: number }[]>(['packages', GYM, 'member', 'm1']) };
}

// WA-4: "returned" was said at once while the package went on saying 22 for up to a minute.
test('taking one back sends the reason, and the package shows one more with the message', async () => {
  const { sent, atOnce, later, shown } = await takeBackOn([{ id: 'k1', status: 'Active', remainingSessions: 22 }, { id: 'k2', status: 'Active', remainingSessions: 5 }]);
  expect(sent).toEqual([{ method: 'POST', url: REVERSE, body: { reason: 'Wrong member' } }]);
  expect(shown?.map((p) => p.remainingSessions)).toEqual([23, 5]);
  expect(atOnce).toContain('member-sessions');
  expect(atOnce, 'asked at once, the server still says 22').not.toContain('packages');
  expect(later).toContain('packages');
});

test('a session of a cancelled package goes back to nothing: its number stays', async () => {
  const { shown } = await takeBackOn([{ id: 'k1', status: 'Cancelled', remainingSessions: 0 }]);
  expect(shown?.[0].remainingSessions).toBe(0);
});

test('refused because it was taken back already: no number changes, and all of it is read again', async () => {
  const { atOnce, shown } = await takeBackOn([{ id: 'k1', status: 'Active', remainingSessions: 23 }], new ApiFailure(409));
  expect(shown?.[0].remainingSessions).toBe(23);
  expect(atOnce).toEqual(expect.arrayContaining(['packages', 'member-sessions']));
});
