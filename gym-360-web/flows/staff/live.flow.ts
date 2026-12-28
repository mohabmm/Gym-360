import { FEATURE_FLAG_KEYS as K } from '../../packages/@gym360/ui/src/lib/feature-flags/keys';
import { liveLine } from '../support/live';
import { button } from '../support/page';
import type { Room } from '../support/room';
import { expect, test } from '../support/staff';
import { flags } from '../support/staff-data';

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
