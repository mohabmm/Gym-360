import type { Page } from '@playwright/test';
import { button, dialog, field } from '../support/page';
import { expect, test } from '../support/staff';
import { page as listPage } from '../support/pages';
import { GYM, NEW_COACH, OMAR } from '../support/staff-data';

const YOGA = {
  id: 'cl1', name: 'Morning Yoga', trainerId: 't1', trainerName: 'Omar Fathy', capacity: 20, bookedCount: 6,
  schedule: { dayOfWeek: 'monday', startTime: '08:00:00', durationMinutes: 60, isRecurring: true },
};
const NEWS = {
  id: 'a1', gymId: 'gym-1', title: 'Eid hours', content: 'Open from 4 pm', imageUrl: null, category: 'General', targetAudience: 'Members', publishedAt: '2026-12-20T10:00:00Z', scheduledAt: null, createdBy: 'desk-1',
};

test('classes are listed on their day with time, coach and places taken', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${GYM}/classes`]: [YOGA] });
  await enter('manager', '/classes');
  await expect(page.getByRole('heading', { name: 'Monday' })).toBeVisible();
  await expect(page.getByText(/8:00 AM - 9:00 AM · Omar Fathy/)).toBeVisible();
  await expect(page.getByText('6/20')).toBeVisible();
});

test('a new class goes to the coach on screen, not to one still waiting; ending after midnight keeps its real length', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${GYM}/trainers`]: [NEW_COACH, OMAR], [`POST ${GYM}/classes`]: 'cl2' });
  await enter('manager', '/classes');
  await button(page, /Create Class/).click();
  const window = dialog(page, 'Create Class');
  await window.getByPlaceholder('e.g., Morning Yoga').fill('Night Boxing');
  // The server keeps a name, places and times: a floor, a colour or an Arabic name picked here would be thrown away.
  await expect(window.getByText(/Arabic|Section|Colou?r/)).toHaveCount(0);
  await expect(button(window, /Womens|Ladies/)).toHaveCount(0);
  await button(window, 'Tue').click();
  await window.locator('input[type=time]').first().fill('23:30');
  await window.locator('input[type=time]').last().fill('00:45');
  await button(window, 'Save').click();
  await expect(page.getByText('Class created.')).toBeVisible();
  expect(await room.bodySent(`POST ${GYM}/classes`)).toMatchObject({
    name: 'Night Boxing', trainerId: 't1', capacity: 20, schedule: { dayOfWeek: 2, startTime: '23:30:00', durationMinutes: 75, isRecurring: true },
  });
});

test('a class that clashes is refused with the reason', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${GYM}/classes`]: [YOGA] });
  await room.refuses(`PUT ${GYM}/classes/cl1`, 'Omar already has a class at that time', 409);
  await enter('manager', '/classes');
  await button(page, 'Edit').click();
  await button(dialog(page, 'Edit Class'), 'Save').click();
  await expect(page.getByText('Omar already has a class at that time')).toBeVisible();
  await expect(dialog(page, 'Edit Class')).toBeVisible();
});

test('deleting a class asks first', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${GYM}/classes`]: [YOGA], [`DELETE ${GYM}/classes/cl1`]: {} });
  await enter('manager', '/classes');
  await button(page, 'Delete').click();
  await expect(dialog(page, 'Delete Class')).toContainText('Delete "Morning Yoga"?');
  await button(dialog(page, 'Delete Class'), 'Delete').click();
  await expect(page.getByText('Class deleted.')).toBeVisible();
  await room.sent(`DELETE ${GYM}/classes/cl1`);
});

test('a class that could not be deleted says why and stays', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${GYM}/classes`]: [YOGA] });
  await room.refuses(`DELETE ${GYM}/classes/cl1`, 'Six members are booked in this class');
  await enter('manager', '/classes');
  await button(page, 'Delete').click();
  await button(dialog(page, 'Delete Class'), 'Delete').click();
  await expect(page.getByText('Six members are booked in this class')).toBeVisible();
  await expect(page.getByText('6/20')).toBeVisible();
});

/** Fills the "Create Announcement" window for the coaches and presses `action`. */
async function writeNews(page: Page, action: string) {
  await button(page, /Create Announcement/).click();
  const window = dialog(page, 'Create Announcement');
  await field(window, 'Title').fill('مواعيد العيد');
  await field(window, 'Text').fill('هنفتح من ٤ العصر');
  // The server keeps one title and one text: a second language box would throw away what is written in it.
  await expect(window.getByText(/Arabic|English/)).toHaveCount(0);
  await field(window, 'Target Audience').selectOption('trainers');
  await button(window, action).click();
  await expect(window).toHaveCount(0);
}

test('a draft is saved as a draft and never sent; a published one goes out', async ({ page, room, enter }) => {
  await room.answers({ [`POST ${GYM}/announcements`]: 'a9' });
  await enter('manager', '/announcements');
  await writeNews(page, 'Save as draft');
  await writeNews(page, 'Publish');
  const [draft, news] = await room.calls(`POST ${GYM}/announcements`);
  expect(draft.body).toMatchObject({ title: 'مواعيد العيد', content: 'هنفتح من ٤ العصر', targetAudience: 'trainers', createdBy: 'desk-1', isDraft: true });
  expect(news.body).toMatchObject({ isDraft: false });
  expect(await room.calls(`PUT ${GYM}/announcements/a9`)).toEqual([]);
});

test('an announcement is corrected and stays out; "Save as draft" takes it back from the members', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${GYM}/announcements`]: listPage([NEWS]), [`PUT ${GYM}/announcements/a1`]: {} });
  await enter('manager', '/announcements');
  const edit = async (action: string) => {
    await button(page, 'Edit').click();
    const window = dialog(page, 'Edit Announcement');
    await expect(field(window, 'Title')).toHaveValue('Eid hours');
    await field(window, 'Text').fill('Open from 5 pm');
    await button(window, action).click();
    await expect(window).toHaveCount(0);
    return room.bodySent(`PUT ${GYM}/announcements/a1`);
  };
  const corrected = { title: 'Eid hours', body: 'Open from 5 pm', targetAudience: 'members' };
  expect(await edit('Save & Publish')).toEqual({ ...corrected, isActive: true });
  expect(await edit('Save as draft')).toEqual({ ...corrected, isActive: false });
});

test('hiding an announcement, and deleting it after a question', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${GYM}/announcements`]: listPage([NEWS]), [`PUT ${GYM}/announcements/a1`]: {}, [`DELETE ${GYM}/announcements/a1`]: {} });
  await enter('manager', '/announcements');
  await expect(page.getByRole('heading', { name: 'Eid hours' })).toBeVisible();
  await expect(page.getByText('Open from 4 pm')).toBeVisible();
  await button(page, 'Unpublish').click();
  expect(await room.bodySent(`PUT ${GYM}/announcements/a1`)).toEqual({ isActive: false });
  await button(page, 'Delete').click();
  await button(dialog(page, 'Delete Announcement'), 'Delete').click();
  await room.sent(`DELETE ${GYM}/announcements/a1`);
});

test('an announcement that could not be hidden or deleted says so', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${GYM}/announcements`]: listPage([NEWS]) });
  await room.refuses(`PUT ${GYM}/announcements/a1`, 'Try later', 409);
  await room.refuses(`DELETE ${GYM}/announcements/a1`, 'Already sent', 409);
  await enter('manager', '/announcements');
  await button(page, 'Unpublish').click();
  await expect(page.getByText('Try later')).toBeVisible();
  await button(page, 'Delete').click();
  await button(dialog(page, 'Delete Announcement'), 'Delete').click();
  await expect(page.getByText('Already sent')).toBeVisible();
});

const TALK = {
  id: 'conv1', gymId: 'gym-1', type: 'Direct', unreadCount: 2, createdAt: '2026-12-20T10:00:00Z', updatedAt: '2026-12-20T10:00:00Z', lastMessageAt: '2026-12-20T10:00:00Z',
  participants: [{ userId: 'desk-1', name: 'Nada Ali', role: 'Staff' }, { userId: 'm1', name: 'Ali Hassan', role: 'Trainee' }],
  lastMessage: { id: 'x1', senderId: 'm1', content: 'Is the pool open?', sentAt: '2026-12-20T10:00:00Z' },
};
const MESSAGES = '/communication/conversations/conv1/messages';

test('the desk reads a message and answers it', async ({ page, room, enter }) => {
  await room.answers({
    'GET /communication/conversations': { items: [TALK] }, 'PUT /communication/conversations/conv1/read': {}, [`POST ${MESSAGES}`]: 'x2',
    [`GET ${MESSAGES}`]: { items: [{ id: 'x1', senderId: 'm1', senderName: 'Ali Hassan', content: 'Is the pool open?', sentAt: '2026-12-20T10:00:00Z' }] },
  });
  await enter('manager', '/messages');
  await expect(page.locator('main').getByText('Is the pool open?').last()).toBeVisible();
  await room.sent('PUT /communication/conversations/conv1/read');
  await page.getByPlaceholder('Type a message...').fill('Yes, until 10 pm');
  await button(page, 'Send').click();
  expect(await room.bodySent(`POST ${MESSAGES}`)).toEqual({ content: 'Yes, until 10 pm' });
  await expect(page.getByPlaceholder('Type a message...')).toHaveValue('');
});

test('a message that did not go out is not lost', async ({ page, room, enter }) => {
  await room.answers({ 'GET /communication/conversations': { items: [TALK] }, 'PUT /communication/conversations/conv1/read': {}, [`GET ${MESSAGES}`]: { items: [] } });
  await room.refuses(`POST ${MESSAGES}`, 'Service unavailable', 503);
  await enter('manager', '/messages');
  await page.getByPlaceholder('Type a message...').fill('Yes, until 10 pm');
  await button(page, 'Send').click();
  await room.sent(`POST ${MESSAGES}`);
  await expect(page.getByText('Service unavailable')).toBeVisible();
  await expect(page.getByPlaceholder('Type a message...')).toHaveValue('Yes, until 10 pm');
});
