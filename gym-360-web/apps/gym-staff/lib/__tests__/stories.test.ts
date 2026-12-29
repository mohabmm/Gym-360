import { test, expect } from '@playwright/test';
import StoriesPage from '../../app/(dashboard)/pt/stories/page';
import { storyLine } from '../../components/stories/StoryCard';
import apiClient from '../api-client';
import { pictureOf, useAnswerStory, usePendingStories, type SuccessStory } from '../hooks/useStories';
import { mayOpen } from '../../components/StaffNav';
import { storyWords } from '../stories-text';
import { drawPage } from '../../../../test-support/page';
import { GYM, fakeNetwork, runMutation, runQuery } from './support';

const STORY: SuccessStory = {
  id: 's1', goal: 'LoseFat', weeks: 12, weightChangeKg: -6.5, displayName: 'سارة', createdAt: '2026-12-01',
  beforePhotoUrl: 'api/v1/progress/stories/s1/before', afterPhotoUrl: 'api/v1/progress/stories/s1/after',
};

test('the owner sees the story that waits and the ones members see, each with its own buttons', async () => {
  fakeNetwork(apiClient, { 'GET /progress/stories/pending': [STORY], 'GET /progress/stories': [{ ...STORY, id: 's2', displayName: null }] });
  const html = await drawPage(StoriesPage, {});
  const t = storyWords.ar;
  for (const text of ['سارة', t.approve, t.refuse, t.hiddenName, t.takeDown]) expect(html).toContain(text);
});

test('with nothing sent in, both parts say so', async () => {
  fakeNetwork(apiClient, { 'GET /progress/stories/pending': [], 'GET /progress/stories': [] });
  const html = await drawPage(StoriesPage, {});
  expect(html).toContain(storyWords.ar.noneWaiting);
  expect(html).toContain(storyWords.ar.noneShown);
});

for (const answer of ['approve', 'reject', 'take-down'] as const) {
  test(`"${answer}" goes to that story, and both lists are read again`, async () => {
    const sent = fakeNetwork(apiClient);
    const { refreshed } = await runMutation(useAnswerStory, { id: 's1', answer });
    expect(sent).toEqual([{ method: 'POST', url: `/progress/stories/s1/${answer}` }]);
    expect(refreshed).toEqual([['stories']]);
    expect((await runQuery(usePendingStories)).key).toEqual(['stories', GYM, 'pending']);
  });
}

test('the line under a story says the goal, the time and the change in words', () => {
  expect(storyLine(STORY, storyWords.en)).toBe('Losing fat · 12 weeks between the two · 6.5 kg down');
  expect(storyLine({ ...STORY, goal: null, weightChangeKg: 3, weeks: 1 }, storyWords.en)).toBe('1 week between the two · 3 kg up');
  expect(storyLine({ ...STORY, weightChangeKg: 0 }, storyWords.ar)).toBe('حرق دهون · 12 أسبوع بين الصورتين');
});

test("a picture is asked for under the API's own root once, not twice", () => {
  expect(pictureOf(STORY.beforePhotoUrl)).toBe('/progress/stories/s1/before');
  expect(pictureOf('/api/v1/progress/stories/s1/after')).toBe('/progress/stories/s1/after');
});

test('success stories are for the owner and the manager, not the desk', () => {
  expect(mayOpen('receptionist', '/pt/stories')).toBe(false);
  expect(mayOpen('manager', '/pt/stories')).toBe(true);
});
