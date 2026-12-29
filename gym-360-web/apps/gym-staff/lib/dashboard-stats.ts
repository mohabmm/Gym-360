import type { MemberListItem, MemberCheckIn } from '@gym360/ui';
import type { HomeText } from '@/lib/home-text';

/** The classes of `now`'s weekday, earliest first. */
export function classesToday<T extends { dayOfWeek: number; startTime: string }>(classes: T[], now: Date): T[] {
  return classes.filter((c) => c.dayOfWeek === now.getDay()).sort((a, b) => a.startTime.localeCompare(b.startTime));
}

export function greetingFor(hour: number, t: HomeText) {
  if (hour < 12) return t.morning;
  return hour < 18 ? t.afternoon : t.evening;
}

/** Percentage change rounded to one decimal; undefined when there is no baseline. */
export function percentChange(current: number, previous: number): number | undefined {
  return previous > 0 ? Number((((current - previous) / previous) * 100).toFixed(1)) : undefined;
}

function parseDate(iso: string | undefined): Date | null {
  if (!iso) return null;
  const d = new Date(iso);
  return isNaN(d.getTime()) ? null : d;
}

export function inMonth(iso: string | undefined, m: number, y: number) {
  const d = parseDate(iso);
  return !!d && d.getMonth() === m && d.getFullYear() === y;
}

export function sameDay(iso: string | undefined, ref: Date) {
  const d = parseDate(iso);
  return !!d && d.toDateString() === ref.toDateString();
}

const countWhere = <T>(items: T[], pred: (item: T) => boolean) => items.filter(pred).length;

export function memberGrowth(members: MemberListItem[], now: Date) {
  const prevMonthDate = new Date(now.getFullYear(), now.getMonth() - 1, 1);
  const thisMonth = countWhere(members, (m) => inMonth(m.joinDate, now.getMonth(), now.getFullYear()));
  const prevMonth = countWhere(members, (m) => inMonth(m.joinDate, prevMonthDate.getMonth(), prevMonthDate.getFullYear()));
  return percentChange(thisMonth, prevMonth);
}

export function checkInStats(checkIns: MemberCheckIn[], now: Date) {
  const yesterday = new Date(now.getFullYear(), now.getMonth(), now.getDate() - 1);
  const today = countWhere(checkIns, (c) => sameDay(c.checkInTime, now));
  const prev = countWhere(checkIns, (c) => sameDay(c.checkInTime, yesterday));
  return { today, change: percentChange(today, prev) };
}

export function revenueStats(monthlyRevenue: { revenue: number }[]) {
  const current = monthlyRevenue[monthlyRevenue.length - 1]?.revenue ?? 0;
  const prev = monthlyRevenue[monthlyRevenue.length - 2]?.revenue ?? 0;
  return { current, change: percentChange(current, prev) };
}

/** What waits for somebody at the gym: how much of it, and the page where it is done. */
export interface Waiting {
  trainersWaiting: number;
  disputes: number;
  interests: number;
  trials: number;
  finished: number;
  stories: number;
  expired: number;
  frozen: number;
}

export interface AttentionItem {
  what: keyof Waiting;
  count: number;
  href: string;
  color: string;
}

/** The most pressing first. */
const PLACES: Omit<AttentionItem, 'count'>[] = [
  { what: 'disputes', href: '/pt/review', color: 'bg-red-500' },
  { what: 'interests', href: '/pt/interests', color: 'bg-emerald-500' },
  { what: 'trainersWaiting', href: '/trainers', color: 'bg-amber-500' },
  { what: 'trials', href: '/pt/trials', color: 'bg-amber-500' },
  { what: 'finished', href: '/pt/finished', color: 'bg-amber-500' },
  { what: 'stories', href: '/pt/stories', color: 'bg-blue-500' },
  { what: 'expired', href: '/members', color: 'bg-red-500' },
  { what: 'frozen', href: '/members?status=frozen', color: 'bg-blue-500' },
];

/** "Needs Attention" rows driven by live counts; rows with a zero count are omitted. */
export const attentionItems = (waiting: Partial<Waiting>): AttentionItem[] =>
  PLACES.map((place) => ({ ...place, count: waiting[place.what] ?? 0 })).filter((item) => item.count > 0);
