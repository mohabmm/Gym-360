import { test, expect } from '@playwright/test';
import apiClient from '../api-client';
import { useMemberSessions, useTakeSessionBack } from '../hooks/useMemberSessions';
import { fakeNetwork, runMutation, runQuery } from './support';

// A session recorded for the wrong member could not be taken back from the site at all.
test("the desk sees a member's sessions, the newest first", async () => {
  const sent = fakeNetwork(apiClient, {
    'GET /scheduling/sessions': { items: [{ id: 'old', scheduledAt: '2026-12-01T18:00:00Z' }, { id: 'new', scheduledAt: '2026-12-20T18:00:00Z' }] },
  });
  const { data } = await runQuery(() => useMemberSessions('m1'));
  expect(data?.map((s) => s.id)).toEqual(['new', 'old']);
  expect(sent[0].url).toBe('/scheduling/sessions');
});

test('taking one back sends the reason, and the package and the lists are read again', async () => {
  const sent = fakeNetwork(apiClient, {});
  const { refreshed } = await runMutation(useTakeSessionBack, { sessionId: 's1', reason: 'Wrong member' });
  expect(sent).toEqual([{ method: 'POST', url: '/scheduling/sessions/s1/reverse', body: { reason: 'Wrong member' } }]);
  expect(refreshed).toContainEqual(['member-sessions']);
  expect(refreshed).toContainEqual(['packages']);
});
