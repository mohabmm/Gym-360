import { test, expect } from '@playwright/test';
import type { MemberCheckIn, MemberListItem } from '@gym360/ui';
import { toClassUtilization, toHeatRows } from '../analytics';
import { attentionItems, checkInStats, greetingFor, inMonth, memberGrowth, percentChange, revenueStats, sameDay } from '../dashboard-stats';

const at = (...parts: [number, number, number, number?, number?]) => new Date(...(parts as [number, number, number])).toISOString();
const joined = (...isos: string[]) => isos.map((joinDate) => ({ joinDate }) as MemberListItem);
const walkIns = (...isos: string[]) => isos.map((checkInTime) => ({ checkInTime }) as MemberCheckIn);

test('growth is a percentage with one decimal, and is hidden when there was nothing before', () => {
  expect([percentChange(120, 100), percentChange(2, 3), percentChange(5, 0), percentChange(0, 4)]).toEqual([20, -33.3, undefined, -100]);
});

test('new members this month are compared with last month, across the new year', () => {
  const now = new Date(2027, 0, 3, 12);
  expect(memberGrowth(joined(at(2027, 0, 1, 0, 30), at(2027, 0, 2), at(2027, 0, 2), at(2026, 11, 31, 23, 30), at(2026, 11, 1), at(2026, 0, 2)), now)).toBe(50);
  expect(memberGrowth(joined(at(2027, 0, 1)), now)).toBeUndefined();
});

test("today's check-ins are today's on the gym clock, compared with yesterday's", () => {
  const now = new Date(2027, 0, 1, 0, 20);
  const list = walkIns(at(2027, 0, 1, 0, 5), at(2026, 11, 31, 23, 55), at(2026, 11, 31, 8), at(2026, 11, 30, 23));
  expect(checkInStats(list, now)).toEqual({ today: 1, change: -50 });
});

test('a missing or broken date is never counted', () => {
  const now = new Date(2026, 11, 26);
  expect([sameDay(undefined, now), sameDay('nonsense', now), inMonth('', 11, 2026), inMonth('nonsense', 11, 2026)]).toEqual([false, false, false, false]);
  expect([inMonth(at(2026, 11, 26), 11, 2026), inMonth(at(2025, 11, 26), 11, 2026), inMonth(at(2026, 10, 26), 11, 2026)]).toEqual([true, false, false]);
});

test('the revenue card shows the last month of the list against the one before', () => {
  expect(revenueStats([{ revenue: 1 }, { revenue: 1000 }, { revenue: 1500 }])).toEqual({ current: 1500, change: 50 });
  expect(revenueStats([{ revenue: 700 }])).toEqual({ current: 700, change: undefined });
  expect(revenueStats([])).toEqual({ current: 0, change: undefined });
});

for (const [hour, text] of [[0, 'Good morning'], [11, 'Good morning'], [12, 'Good afternoon'], [17, 'Good afternoon'], [18, 'Good evening'], [23, 'Good evening']] as const) {
  test(`at ${hour}:00 the page says ${text}`, () => expect(greetingFor(hour)).toBe(text));
}

const people = (...statuses: string[]) => statuses.map((status) => ({ status }) as MemberListItem);

test('"Needs attention" counts coaches waiting, expired and frozen members, and hides what is zero', () => {
  const items = attentionItems(2, people('expired', 'frozen', 'frozen', 'active'));
  expect(items.map((i) => i.subtitle)).toEqual(['2 trainers awaiting review', '1 member with expired memberships', '2 member accounts frozen']);
  expect(attentionItems(0, people('active'))).toEqual([]);
  expect(attentionItems(1, []).map((i) => i.subtitle)).toEqual(['1 trainer awaiting review']);
});

test('a private-training gym is not told about memberships it does not sell', () => {
  expect(attentionItems(0, people('expired', 'frozen'), false)).toEqual([]);
});

test('busy hours land on the right day and hour, in order', () => {
  const rows = toHeatRows([{ dayOfWeek: 6, hour: 18, count: 9 }, { dayOfWeek: 0, hour: 0, count: 2 }, { dayOfWeek: 1, hour: 18, count: 4 }, { dayOfWeek: 3, hour: 12, count: 1 }]);
  expect(rows.map((r) => r.hour)).toEqual(['12:00 AM', '12:00 PM', '6:00 PM']);
  expect(rows[0]).toMatchObject({ sun: 2, mon: 0 });
  expect(rows[1]).toMatchObject({ wed: 1 });
  expect(rows[2]).toMatchObject({ sat: 9, mon: 4, sun: 0, tue: 0, wed: 0, thu: 0, fri: 0 });
  expect([toHeatRows([]), toHeatRows(null)]).toEqual([[], []]);
});

test('how full a class is, as a percentage; a class with no places is 0, not an error', () => {
  expect(toClassUtilization([{ name: 'Yoga', capacity: 20, bookedCount: 7 }, { name: 'X', capacity: 0, bookedCount: 3 }])).toEqual([
    { name: 'Yoga', utilization: 35 }, { name: 'X', utilization: 0 },
  ]);
  expect(toClassUtilization(undefined)).toEqual([]);
});
