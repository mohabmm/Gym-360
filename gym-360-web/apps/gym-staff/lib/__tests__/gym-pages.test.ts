import { test, expect } from '@playwright/test';
import apiClient from '../api-client';
import { useClassesForUtilization, useGymAnalytics, usePeakHours } from '../hooks/useAnalytics';
import { useConversations, useMarkConversationRead, useMessages, useSendMessage, useStartConversation } from '../hooks/useChat';
import { useMemberLeaderboard, useModerateTestimonial, useTestimonials, useTrainerRankings } from '../hooks/useGamification';
import { useGym, useUpdateBranding, useUpdateGym } from '../hooks/useGym';
import { useCreateStaff, useStaff } from '../hooks/useStaff';
import { GYM, atTime, fakeNetwork, runMutation, runQuery } from './support';

test('messages: the list, one chat, sending, and marking as read', async () => {
  const chat = '/communication/conversations/c1';
  const sent = fakeNetwork(apiClient, {
    'GET /communication/conversations': { items: [{ id: 'c1', unreadCount: 2 }] }, [`GET ${chat}/messages`]: { items: [{ id: 'x2', content: 'hello' }, { id: 'x1', content: 'hi' }] },
    'POST /communication/conversations': 'c2',
  });
  expect((await runQuery(useConversations)).data).toEqual([{ id: 'c1', unreadCount: 2 }]);
  // The server gives the newest first; people read a chat downwards.
  expect((await runQuery(() => useMessages('c1'))).data.map((m) => m.content)).toEqual(['hi', 'hello']);
  const both = [['conversation-messages', 'c1'], ['conversations']];
  expect((await runMutation(() => useSendMessage('c1'), 'See you at 6')).refreshed).toEqual(both);
  expect((await runMutation(useMarkConversationRead, 'c1')).refreshed).toEqual(both);
  expect((await runMutation(useStartConversation, { gymId: GYM, participant2: 'm1' })).data).toBe('c2');
  expect(sent.slice(2)).toEqual([
    { method: 'POST', url: `${chat}/messages`, body: { content: 'See you at 6' } },
    { method: 'PUT', url: `${chat}/read` },
    { method: 'POST', url: '/communication/conversations', body: { gymId: GYM, participant2: 'm1' } },
  ]);
});

test('no message is sent when no chat is open', async () => {
  const sent = fakeNetwork(apiClient);
  await expect(runMutation(() => useSendMessage(null), 'hi')).rejects.toThrow('No conversation selected');
  const closed = await runQuery(() => useMessages(null));
  expect([closed.data, closed.enabled, sent]).toEqual([[], false, []]);
});

test('the gym settings show the saved contacts, address and colours', async () => {
  fakeNetwork(apiClient, {
    [`GET /gyms/${GYM}`]: {
      id: GYM, name: 'First', description: 'x', contact: { phone: '0100', email: 'g@x.com', website: 'w' },
      address: { street: 'Road 90', city: 'Cairo', state: 'Tagamoa' }, branding: { primaryColor: '#111111', logoUrl: 'l.png' }, amenities: ['Pool'],
    },
  });
  expect((await runQuery(useGym)).data).toEqual({
    id: GYM, name: 'First', description: 'x', phone: '0100', email: 'g@x.com', website: 'w', street: 'Road 90', city: 'Cairo', area: 'Tagamoa',
    amenities: ['Pool'], primaryColor: '#111111', logoUrl: 'l.png', secondaryColor: undefined, coverPhotoUrl: undefined, status: '',
  });
  fakeNetwork(apiClient, { [`GET /gyms/${GYM}`]: { gymId: GYM, phone: '0111', address: null, branding: null } });
  expect((await runQuery(useGym)).data).toMatchObject({ id: GYM, name: '', phone: '0111', street: '', area: '', amenities: [] });
});

test('saving the gym profile sends a full Egyptian address, and leaves out parts nobody filled', async () => {
  const sent = fakeNetwork(apiClient);
  await runMutation(useUpdateGym, { name: 'First', description: 'x', street: 'Road 90', city: 'Cairo', area: 'Tagamoa', phone: '0100', email: 'g@x.com' });
  await runMutation(useUpdateGym, { name: 'First', street: '', city: '', area: '', phone: '', email: '', website: '' });
  await runMutation(useUpdateGym, { city: 'Giza', website: 'w' });
  expect(sent[0]).toEqual({
    method: 'PUT', url: `/gyms/${GYM}`,
    body: { name: 'First', description: 'x', address: { street: 'Road 90', city: 'Cairo', state: 'Tagamoa', country: 'Egypt', zipCode: '' }, contact: { phone: '0100', email: 'g@x.com' } },
  });
  expect(sent[1].body).toEqual({ name: 'First' });
  expect(sent[2].body).toMatchObject({ address: { street: '', city: 'Giza', state: '' }, contact: { website: 'w' } });
});

test('changing the colours keeps the logo and the cover', async () => {
  const sent = fakeNetwork(apiClient);
  await runMutation(useUpdateBranding, { primaryColor: '#111111', logoUrl: 'l.png' });
  expect(sent).toEqual([{ method: 'PUT', url: `/gyms/${GYM}/branding`, body: { logoUrl: 'l.png', primaryColor: '#111111', secondaryColor: null, coverPhotoUrl: null } }]);
});

test('the team list shows each role; an unknown role is treated as the desk', async () => {
  fakeNetwork(apiClient, {
    [`GET /gyms/${GYM}/staff`]: [{ id: 's1', firstName: 'Nada', role: 'Manager', phoneNumber: '0100' }, { userId: 's2', staffSubRole: 'Owner', role: 'x' }, { id: 's3', role: 'Cleaner' }],
  });
  const { data } = await runQuery(useStaff);
  expect(data.map((s) => [s.id, s.staffSubRole, s.status])).toEqual([['s1', 'manager', 'active'], ['s2', 'owner', 'active'], ['s3', 'receptionist', 'active']]);
  expect(data[0].phone).toBe('0100');
  // A new password goes to the account, not to the line on the staff list.
  expect(data.map((s) => s.userId)).toEqual(['', 's2', '']);
});

test('adding a team member creates the account in this gym, and their first password comes back to pass on', async () => {
  const nada = { firstName: 'Nada', lastName: 'Ali', email: 'n@x.com', phone: '0100', staffSubRole: 'manager' };
  const sent = fakeNetwork(apiClient, { [`POST /gyms/${GYM}/staff/create`]: { userId: 'u9', initialPassword: 'from-server' } });
  const { refreshed, data } = await runMutation(useCreateStaff, { ...nada, permissions: [] });
  expect(sent).toEqual([{ method: 'POST', url: `/gyms/${GYM}/staff/create`, body: nada }]);
  expect(data).toEqual({ initialPassword: 'from-server' });
  expect(refreshed).toEqual([['staff', GYM]]);
  await expect(runMutation(useCreateStaff, nada, { user: { id: 'x' } })).rejects.toThrow('No gym selected');
});

test('the member leaderboard keeps the server order and numbers', async () => {
  const sent = fakeNetwork(apiClient, {
    'GET /gamification/leaderboards/Attendance': { entries: [{ position: 1, memberId: 'm1', memberName: 'Ali', score: 40 }, { memberId: 'm2' }] },
  });
  const { data } = await runQuery(() => useMemberLeaderboard());
  expect(sent[0].params).toEqual({ gymId: GYM });
  // Only what the server sends: workouts and streaks used to show as 0 for everybody.
  expect(data).toEqual([{ rank: 1, memberId: 'm1', memberName: 'Ali', sessions: 40 }, { rank: 2, memberId: 'm2', memberName: '', sessions: 0 }]);
});

test('coach rankings carry the coach name from the gym list', async () => {
  fakeNetwork(apiClient, {
    'GET /gamification/trainers/leaderboard': { items: [{ trainerId: 't1', normalizedScore: 91, sessionCount: 30, averageRating: 4.8, totalRatings: 12 }, { trainerId: 't9', trainerName: 'Old coach', averageRating: null }] },
    [`GET /gyms/${GYM}/trainers`]: { items: [{ trainerId: 't1', firstName: 'Omar', lastName: 'Adel' }] },
  });
  const { data } = await runQuery(() => useTrainerRankings());
  expect(data[0]).toMatchObject({ rank: 1, trainerId: 't1', trainerName: 'Omar Adel', monthlyScore: 91, sessionsCompleted: 30, rating: 4.8, totalRatings: 12 });
  expect(data[1]).toMatchObject({ rank: 2, trainerName: 'Old coach', monthlyScore: 0, rating: null });
});

test('testimonials wait for approval, and approve or reject goes to the right one', async () => {
  const sent = fakeNetwork(apiClient, { 'GET /gamification/testimonials/pending': [{ id: 'q1', commentText: 'Great', rating: 5, status: 'Pending' }, { id: 'q2' }] });
  const { data } = await runQuery(() => useTestimonials());
  expect(data.map((t) => [t.id, t.content, t.rating, t.status])).toEqual([['q1', 'Great', 5, 'pending'], ['q2', '', 0, 'pending']]);
  expect(sent[0].params).toEqual({ gymId: GYM, page: 1, pageSize: 50 });
  await runMutation(useModerateTestimonial, { id: 'q1', status: 'approved' });
  expect(sent[1]).toEqual({ method: 'PUT', url: '/gamification/testimonials/q1/moderate', body: { status: 'approved' } });
});

test('switched-off gamification boards are not asked for', async () => {
  fakeNetwork(apiClient, {});
  for (const board of [useMemberLeaderboard, useTrainerRankings, useTestimonials] as ((on: boolean) => { data: unknown })[]) {
    expect((await runQuery(() => board(true))).enabled).toBe(true);
    expect((await runQuery(() => board(false))).enabled).toBe(false);
  }
});

test('busy hours are asked for from day 1 of the month on the gym clock', async () => {
  const sent = fakeNetwork(apiClient, { [`GET /gyms/${GYM}/analytics/peak-hours`]: { buckets: [] }, [`GET /gyms/${GYM}/analytics`]: { members: 3 }, [`GET /gyms/${GYM}/classes`]: [{ id: 'c1' }] });
  const now = new Date(2026, 11, 27, 1, 15);
  await atTime(now, () => runQuery(usePeakHours));
  expect(sent[0].params).toEqual({ from: new Date(2026, 11, 1).toISOString(), to: now.toISOString(), tzOffsetMinutes: 0 - now.getTimezoneOffset() });
  expect((await runQuery(useGymAnalytics)).data).toEqual({ members: 3 });
  expect((await runQuery(useClassesForUtilization)).data).toEqual([{ id: 'c1' }]);
});
