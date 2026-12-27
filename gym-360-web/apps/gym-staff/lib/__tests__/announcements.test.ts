import { test, expect } from '@playwright/test';
import apiClient from '../api-client';
import { useAnnouncements, useCreateAnnouncement, useDeleteAnnouncement, useUpdateAnnouncement } from '../hooks/useAnnouncements';
import { ApiFailure, DESK, GYM, fakeNetwork, runMutation, runQuery } from './support';

const URL = `/gyms/${GYM}/announcements`;
const EID = { title: 'Eid hours', titleAr: '', body: 'Open 4pm', bodyAr: '', targetAudience: 'members', isActive: true };

test('publishing an announcement sends it to the chosen people right away', async () => {
  const sent = fakeNetwork(apiClient, { [`POST ${URL}`]: 'a1' });
  const { refreshed } = await runMutation(useCreateAnnouncement, EID);
  expect(sent).toEqual([{
    method: 'POST', url: URL,
    body: { title: 'Eid hours', content: 'Open 4pm', category: 'general', targetAudience: 'members', scheduledAt: null, createdBy: DESK.id },
  }]);
  expect(refreshed).toEqual([['announcements', GYM]]);
});

test('"Save as draft" does not leave the announcement published for the members', async () => {
  const sent = fakeNetwork(apiClient, { [`POST ${URL}`]: 'a1' });
  await runMutation(useCreateAnnouncement, { ...EID, isActive: false });
  expect(sent.at(-1)).toEqual({ method: 'PUT', url: `${URL}/a1`, body: { isActive: false } });
});

test('a draft that could not be taken down again is reported as sent, so the desk does not think it is hidden', async () => {
  fakeNetwork(apiClient, { [`POST ${URL}`]: 'a1', [`PUT ${URL}/a1`]: new ApiFailure(500) });
  await expect(runMutation(useCreateAnnouncement, { ...EID, isActive: false })).rejects.toThrow('“Eid hours” was sent to members');
  fakeNetwork(apiClient, { [`POST ${URL}`]: new ApiFailure(500) });
  await expect(runMutation(useCreateAnnouncement, { ...EID, isActive: false })).rejects.toThrow('Request failed with status code 500');
});

test("a draft's end date is not used as the day it goes out", async () => {
  const sent = fakeNetwork(apiClient, { [`POST ${URL}`]: 'a1' });
  await runMutation(useCreateAnnouncement, { ...EID, isActive: false, expiresAt: '2027-01-30T00:00:00.000Z' });
  expect(sent[0].body).toMatchObject({ scheduledAt: null });
});

test('an announcement shows its text, who it is for and whether it is out', async () => {
  const sent = fakeNetwork(apiClient, {
    [`GET ${URL}`]: {
      items: [
        { id: 'a1', title: 'Eid', content: 'Open 4pm', targetAudience: 'Members', publishedAt: '2026-12-26T10:00:00Z' },
        { id: 'a2', title: 'Later', content: 'x', targetAudience: 'Trainers', publishedAt: null },
        { id: 'a3', title: 'New kind', targetAudience: 'Vip', isActive: false, publishedAt: '2026-12-26T10:00:00Z' },
      ],
    },
  });
  const { data } = await runQuery(useAnnouncements);
  expect(sent[0].params).toEqual({ page: 1, pageSize: 50 });
  expect(data.map((a) => [a.id, a.body, a.targetAudience, a.isActive])).toEqual([
    ['a1', 'Open 4pm', 'members', true], ['a2', 'x', 'trainers', false], ['a3', '', 'all', false],
  ]);
});

test('hiding, editing and deleting act on that announcement', async () => {
  const sent = fakeNetwork(apiClient);
  await runMutation(useUpdateAnnouncement, { id: 'a1', isActive: false });
  await runMutation(useDeleteAnnouncement, 'a1');
  expect(sent).toEqual([
    { method: 'PUT', url: `${URL}/a1`, body: { isActive: false } },
    { method: 'DELETE', url: `${URL}/a1` },
  ]);
});
