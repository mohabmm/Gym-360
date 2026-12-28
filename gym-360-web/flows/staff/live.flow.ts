import { FEATURE_FLAG_KEYS as K } from '../../packages/@gym360/ui/src/lib/feature-flags/keys';
import { liveLine } from '../support/live';
import { button, card } from '../support/page';
import { accessToken, type Room } from '../support/room';
import { expect, test } from '../support/staff';
import { ALI, GYM, flags, visit } from '../support/staff-data';

test('a feature switched off for the gym leaves the menu at once, without a refresh', async ({ page, room, enter }) => {
  const line = await liveLine(page, 'config');
  await enter('manager', '/members');
  const classes = page.locator('aside').getByRole('link', { name: 'Classes' });
  await expect(classes).toBeVisible();
  await expect.poll(line.asked).toEqual(['SubscribeToGym gym-1']);
  await room.answers(flags([K.GYM_MEMBERSHIPS]));
  line.tell('config_updated', { gymId: 'gym-1', scope: 'feature_flags' });
  await expect(classes).toHaveCount(0);
  await line.drop();
  await expect.poll(line.asked).toEqual(['SubscribeToGym gym-1', 'SubscribeToGym gym-1']);
});

const AT = '2026-12-20T10:00:00Z';
const talk = (id: string, name: string) => ({
  id, gymId: 'gym-1', type: 'Direct', unreadCount: 0, createdAt: AT, updatedAt: AT, lastMessageAt: AT, lastMessage: null,
  participants: [{ userId: 'desk-1', name: 'Nada Ali', role: 'Staff' }, { userId: `with-${id}`, name, role: 'Trainee' }],
});
const said = (id: string, content: string) => ({ id, senderId: 'with-c1', senderName: 'Ali Hassan', content, sentAt: AT });
const messagesOf = (id: string) => `/communication/conversations/${id}/messages`;

const twoTalks = (room: Room) =>
  room.answers({
    'GET /communication/conversations': { items: [talk('c1', 'Ali Hassan'), talk('c2', 'Mona Adel')] },
    'PUT /communication/conversations/c1/read': {}, 'PUT /communication/conversations/c2/read': {},
    [`GET ${messagesOf('c1')}`]: { items: [said('x2', 'And on Friday?'), said('x1', 'Is the pool open?')] },
    [`GET ${messagesOf('c2')}`]: { items: [] },
  });

test('a chat reads downwards, and a new message shows up by itself, also after the line dropped', async ({ page, room, enter }) => {
  const line = await liveLine(page, 'chat');
  await twoTalks(room);
  await enter('manager', '/messages');
  await expect(page.locator('main')).toContainText(/Is the pool open\?[\s\S]*And on Friday\?/);
  await expect.poll(line.asked).toEqual(['JoinConversation c1']);
  await line.drop();
  await expect.poll(line.asked).toEqual(['JoinConversation c1', 'JoinConversation c1']);
  await room.answers({ [`GET ${messagesOf('c1')}`]: { items: [said('x3', 'Hello?'), said('x2', 'And on Friday?')] } });
  line.tell('message_received', { conversationId: 'c1', id: 'x3' });
  await expect(page.getByText('Hello?')).toBeVisible();
  await button(page, /Mona Adel/).click();
  await expect.poll(line.asked).toEqual(expect.arrayContaining(['LeaveConversation c1', 'JoinConversation c2']));
});

test('what was typed to one person never lands in the box of another', async ({ page, room, enter }) => {
  await twoTalks(room);
  await enter('manager', '/messages');
  const box = page.getByPlaceholder('Type a message...');
  await box.fill('Your knee result is ready');
  await button(page, /Mona Adel/).click();
  await expect(box).toHaveValue('');
  await button(page, /Ali Hassan/).click();
  await expect(box).toHaveValue('Your knee result is ready');
});

test('an hour on one screen: the token is renewed behind the scenes and the desk is not signed out', async ({ page, room, enter }) => {
  const over = Date.now() + 15_000;
  await room.answers({
    'POST /identity/refresh-token': { accessToken: accessToken(room.name), refreshToken: 'r2' },
    'GET /identity/me': { gymId: 'gym-1', gymName: 'Gold House', ownedGyms: [] },
  });
  await page.clock.install();
  await enter('receptionist', '/members', {
    // The site renews a token in its last minute; this one ends for the server at that same moment.
    session: { accessToken: accessToken(room.name, { exp: Math.floor(over / 1000) }), refreshToken: `r1+${room.name}@`, accessTokenExpires: over + 60_000 },
  });
  await expect(page.getByText('Ali Hassan').first()).toBeVisible();
  await new Promise((later) => setTimeout(later, over + 500 - Date.now()));
  const asked = (await room.calls('GET /feature-flags/me')).length;
  await page.clock.runFor('05:01'); // the page asks again what the gym may use, by itself
  await expect.poll(async () => (await room.calls('GET /feature-flags/me')).length).toBeGreaterThan(asked);
  await page.waitForLoadState('networkidle');
  await page.locator('aside').getByRole('link', { name: 'Trainers' }).click();
  await expect(page.getByRole('heading', { name: 'Omar Fathy' })).toBeVisible();
  expect(await room.calls('POST /identity/refresh-token')).toHaveLength(1);
});

test('a session that cannot be renewed any more leads to the sign-in page, not to an empty gym', async ({ page, room, enter }) => {
  await room.refuses('POST /identity/refresh-token', 'The refresh token has been revoked.', 401);
  const over = Date.now() - 1000;
  await enter('receptionist', '/members', {
    session: { accessToken: accessToken(room.name, { exp: Math.floor(over / 1000) }), refreshToken: `r1+${room.name}@`, accessTokenExpires: over },
  });
  await expect(page).toHaveURL(/\/login/);
  await expect(page.getByPlaceholder('Enter your password')).toBeVisible();
});

test('a visit recorded at the door shows up on the desk\'s open page within a minute', async ({ page, room, enter }) => {
  await page.clock.install();
  await enter('receptionist', '/check-ins');
  await expect(card(page, 'Total Today')).toContainText('1');
  await room.answers({ [`GET ${GYM}/check-ins`]: { items: [visit('c1', ALI, 'QR'), visit('c5', ALI, 'QR')], page: 1, pageSize: 100, totalCount: 2, totalPages: 1 } });
  await page.clock.runFor('01:01');
  await expect(card(page, 'Total Today')).toContainText('2');
});
