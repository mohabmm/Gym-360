import type { Page } from '@playwright/test';
import { box, button, dialog } from '../support/page';
import { expect, test } from '../support/staff';

const STORY = {
  id: 's1', goal: 'LoseFat', weeks: 12, weightChangeKg: -6, displayName: 'محمود ع.', beforePhotoUrl: 'api/v1/progress/stories/s1/before', afterPhotoUrl: 'api/v1/progress/stories/s1/after', createdAt: '2026-12-20T10:00:00Z',
};
const pictures = { 'GET /progress/stories/s1/before': 'picture', 'GET /progress/stories/s1/after': 'picture' };
const PENDING = 'GET /progress/stories/pending';
const SHOWN = 'GET /progress/stories';

const shelf = (page: Page, title: string) => page.locator('section').filter({ has: page.getByRole('heading', { name: title }) });

test('a story waits for a yes; once approved the members see it', async ({ page, room, enter }) => {
  await room.answers({ ...pictures, [PENDING]: [STORY], 'POST /progress/stories/s1/approve': {} });
  await enter('manager', '/pt/stories');
  const waiting = shelf(page, 'Waiting for your yes');
  await expect(waiting).toContainText('محمود ع.');
  await expect(waiting).toContainText('Losing fat · 12 weeks between the two · 6 kg down');
  await room.answers({ [PENDING]: [], [SHOWN]: [STORY] });
  await button(waiting, 'Approve').click();
  await expect(page.getByText('Approved. Members can see it now.')).toBeVisible();
  await expect(shelf(page, 'Members see these now')).toContainText('محمود ع.');
  await expect(waiting).toContainText('No stories waiting.');
  await room.sent('POST /progress/stories/s1/approve');
});

test('refusing a story asks first', async ({ page, room, enter }) => {
  await room.answers({ ...pictures, [PENDING]: [STORY], 'POST /progress/stories/s1/reject': {} });
  await enter('owner', '/pt/stories');
  await button(page, 'Refuse').click();
  const question = dialog(page, 'Refuse this story?');
  await button(question, 'Cancel').click();
  expect(await room.calls('POST /progress/stories/s1/reject')).toEqual([]);
  await button(page, 'Refuse').click();
  await button(question, 'Refuse').click();
  await expect(page.getByText('Refused. Nobody sees it.')).toBeVisible();
  await room.sent('POST /progress/stories/s1/reject');
});

test('a story on show is taken down after a question', async ({ page, room, enter }) => {
  await room.answers({ ...pictures, [SHOWN]: [{ ...STORY, displayName: null }], 'POST /progress/stories/s1/take-down': {} });
  await enter('owner', '/pt/stories');
  await expect(shelf(page, 'Members see these now')).toContainText('Name hidden, as they asked');
  await button(page, 'Take down').click();
  await room.answers({ [SHOWN]: [] });
  await button(dialog(page, 'Take this story down?'), 'Take down').click();
  await expect(page.getByText('No story is shown yet.')).toBeVisible();
  await room.sent('POST /progress/stories/s1/take-down');
});

test('stories that cannot be read are not "no stories"', async ({ page, room, enter }) => {
  await room.refuses(PENDING, 'Down', 500);
  await enter('manager', '/pt/stories');
  await expect(page.getByText('Could not load the stories. Try again in a moment.')).toBeVisible();
  await expect(page.getByText('No stories waiting.')).toHaveCount(0);
});

test('a story waiting is on the manager\'s home; the desk is not sent there and cannot open it', async ({ page, room, enter }) => {
  await room.answers({ ...pictures, [PENDING]: [STORY] });
  await enter('manager', '/');
  await expect(box(page, 'Needs Attention').getByRole('link', { name: /Success stories/ })).toHaveAttribute('href', '/pt/stories');
  await enter('receptionist', '/pt/stories');
  await expect(page).toHaveURL(/:\d+\/$/);
  await expect(page.locator('a[href="/pt/stories"]')).toHaveCount(0);
});
