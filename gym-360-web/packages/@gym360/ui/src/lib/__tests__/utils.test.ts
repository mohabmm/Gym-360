import { onPage } from '../../../../../../test-support/page-language';
import { test, expect } from '@playwright/test';
import { toCsv } from '../csv';
import { arabicCount, formatCurrency, formatPrice, formatDate, formatDateTime, formatNumber, formatTime, getInitials, getRelativeTime, toIsoDay } from '../utils';

const plain = (text: string) => text.replace(/\s/g, ' ');

test('money is shown in Egyptian pounds without piastres', () => {
  expect(plain(formatCurrency(1500))).toBe('EGP 1,500');
  expect(plain(formatCurrency(1499.6))).toBe('EGP 1,500');
  expect(plain(formatCurrency(0))).toBe('EGP 0');
});

test('big counts are shortened from a thousand up', () => {
  expect([999, 1000, 1550, 999_999, 1_000_000, 2_500_000].map(formatNumber)).toEqual(['999', '1.0K', '1.6K', '1000.0K', '1.0M', '2.5M']);
});

test('the day of a moment is the day on the gym clock, also right after midnight', () => {
  expect(toIsoDay(new Date(2027, 0, 1, 0, 5))).toBe('2027-01-01');
  expect(toIsoDay(new Date(2026, 11, 31, 23, 55))).toBe('2026-12-31');
  expect(toIsoDay(new Date(2026, 8, 9))).toBe('2026-09-09');
});

test('dates read naturally and a missing one is a dash, never "Invalid Date"', () => {
  expect(formatDate(new Date(2026, 11, 26, 12).toISOString())).toContain('2026');
  expect(formatDate(new Date(2026, 11, 26, 12).toISOString())).toContain('26');
  expect(formatDateTime(new Date(2026, 11, 26, 18, 5).toISOString())).toMatch(/6:05|06:05|18:05/);
  for (const missing of ['', 'nonsense', null as unknown as string]) {
    expect([formatDate(missing), formatDateTime(missing), getRelativeTime(missing)]).toEqual(['—', '—', '—']);
  }
});

for (const [clock, shown] of [['00:15', '12:15 AM'], ['09:05', '9:05 AM'], ['11:59', '11:59 AM'], ['12:00', '12:00 PM'], ['18:30:00', '6:30 PM'], ['23:45', '11:45 PM'], ['7', '7:00 AM']]) {
  test(`${clock} is shown as ${shown}`, () => expect(formatTime(clock)).toBe(shown));
}

test('how long ago something happened', () => {
  const ago = (seconds: number) => getRelativeTime(new Date(Date.now() - seconds * 1000).toISOString());
  expect([ago(5), ago(61), ago(59 * 60 + 5), ago(3601), ago(23 * 3600 + 5), ago(86_401), ago(6 * 86_400 + 5)]).toEqual([
    'Just now', '1m ago', '59m ago', '1h ago', '23h ago', '1d ago', '6d ago',
  ]);
  expect(ago(7 * 86_400 + 5)).toMatch(/\d{4}/);
});

test('initials', () => {
  expect([getInitials('ali hassan omar'), getInitials('Mona'), getInitials('  ')]).toEqual(['AH', 'M', '']);
});

test('an exported list keeps names with commas or quotes in one column, and Arabic readable in Excel', () => {
  expect(toCsv([['name', 'phone'], ['Hassan, Ali "Lolo"', 100], ['منى', null]])).toBe('\uFEFFname,phone\n"Hassan, Ali ""Lolo""",100\nمنى,');
  expect(toCsv([['two\nlines']])).toBe('\uFEFF"two\nlines"');
});

// Anybody can choose their own name: "=HYPERLINK(…)" as a name must not run when the desk opens the list.
test('a name that looks like a formula stays a name in Excel; phones and numbers are left alone', () => {
  expect(toCsv([['=1+1', '@SUM(A1)', '-2+3', '+cmd|x']])).toBe("\uFEFF'=1+1,'@SUM(A1),'-2+3,'+cmd|x");
  expect(toCsv([['+20 100 123-4567', '-500', -500, 'Ali = Hassan']])).toBe('\uFEFF+20 100 123-4567,-500,-500,Ali = Hassan');
});

test('on an Arabic page money, dates and hours are Arabic, with the digits of the phone apps', () => {
  onPage('ar', () => {
    expect([formatCurrency(4500), formatPrice(4500.5)]).toEqual(['4,500 جنيه', '4,500.50 جنيه']);
    expect(formatDate('2026-12-28T10:00:00Z')).toBe('28 ديسمبر 2026');
    expect(formatDateTime('2026-12-28T10:05:00Z')).toMatch(/^28 ديسمبر 2026/);
    expect([formatTime('09:05'), formatTime('18:30')]).toEqual(['9:05 ص', '6:30 م']);
    expect(getRelativeTime(new Date(Date.now() - 5 * 60_000).toISOString())).toBe('من 5 دقايق');
    expect(getRelativeTime(new Date(Date.now() - 2 * 3_600_000).toISOString())).toBe('من ساعتين');
  });
  onPage('en', () => expect(formatDate('2026-12-28T10:00:00Z')).toBe('Dec 28, 2026'));
});

test('counting in Arabic: one, two, three to ten, and from eleven on', () => {
  const sessions = ['حصة واحدة', 'حصتين', 'حصص', 'حصة'] as const;
  expect([0, 1, 2, 3, 10, 11, 100].map((n) => arabicCount(n, sessions))).toEqual(['0 حصة', 'حصة واحدة', 'حصتين', '3 حصص', '10 حصص', '11 حصة', '100 حصة']);
});
