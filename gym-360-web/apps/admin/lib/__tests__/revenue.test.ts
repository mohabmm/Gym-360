import { test, expect } from '@playwright/test';
import { atTime } from '../../../../test-support/hooks';
import { everyPage, humanize, latestPayments, paymentDate, rangeBounds, summarizeRevenue, unwrapPayments, type PaymentRow, type RevenueRange } from '../gym-revenue';

const NOW = new Date(2027, 1, 10, 9);

let ids = 0;
const paid = (amount: number, day: Date, extra: Partial<PaymentRow> = {}): PaymentRow => ({
  id: `p${ids += 1}`, memberId: 'm', amount, currency: 'EGP', paymentMethod: 'Cash', purpose: 'SessionPackage', status: 'Completed',
  receiptNumber: 'r', paidAt: day.toISOString(), createdAt: day.toISOString(), ...extra,
});
const summary = (rows: PaymentRow[], range: RevenueRange = '6m') => atTime(NOW, () => summarizeRevenue(rows, range));

for (const [range, from, to] of [['6m', '2026-09-01', '2027-02-28'], ['12m', '2026-03-01', '2027-02-28'], ['ytd', '2027-01-01', '2027-02-28']] as const) {
  test(`the ${range} report runs from the first day to the last day of the month, both included`, () => {
    expect(rangeBounds(range, NOW)).toEqual({ from, to });
  });
}

test('on the last evening of the month the report still ends that day', () => {
  expect(rangeBounds('6m', new Date(2026, 11, 31, 23, 50))).toEqual({ from: '2026-07-01', to: '2026-12-31' });
  expect(rangeBounds('ytd', new Date(2027, 0, 1, 0, 10))).toEqual({ from: '2027-01-01', to: '2027-01-31' });
});

test('voided payments never count as income', async () => {
  const { totals, byMethod, byPurpose } = await summary([
    paid(1000, new Date(2027, 1, 1)), paid(500, new Date(2027, 1, 2), { status: 'Voided' }), paid(300, new Date(2027, 1, 2), { status: 'Voided' }),
    paid(70, new Date(2027, 1, 2), { status: 'Pending' }),
  ]);
  expect(totals).toMatchObject({ totalRevenue: 1000, voidedRevenue: 800, voidedCount: 2, completedCount: 1 });
  expect([byMethod, byPurpose]).toEqual([[{ name: 'Cash', value: 1000 }], [{ name: 'SessionPackage', value: 1000 }]]);
});

test('each payment lands in the month it was paid, on the gym clock', async () => {
  const { trend, totals } = await summary([
    paid(1000, new Date(2027, 1, 1, 0, 30)), paid(200, new Date(2027, 1, 9)), paid(800, new Date(2027, 0, 31, 23, 30)), paid(50, new Date(2026, 8, 1)), paid(9, new Date(2026, 7, 31)),
  ]);
  expect(trend.map((m) => m.revenue)).toEqual([50, 0, 0, 0, 800, 1200]);
  expect(totals).toMatchObject({ thisMonth: 1200, prevMonth: 800, momChange: 50, totalRevenue: 2059 });
});

test('with no income last month there is no growth figure to boast about', async () => {
  expect((await summary([paid(100, NOW)])).totals).toMatchObject({ thisMonth: 100, prevMonth: 0, momChange: 0 });
});

test('the chart has one bar per month of the period', async () => {
  expect([(await summary([], '6m')).trend.length, (await summary([], '12m')).trend.length, (await summary([], 'ytd')).trend.length]).toEqual([6, 12, 2]);
});

test('ways to pay and what was sold are added up, biggest first', async () => {
  const { byMethod } = await summary([paid(100, NOW), paid(300, NOW, { paymentMethod: 'Card' }), paid(150, NOW), paid(20, NOW, { paymentMethod: 'Online' })]);
  expect(byMethod).toEqual([{ name: 'Card', value: 300 }, { name: 'Cash', value: 250 }, { name: 'Online', value: 20 }]);
});

test('a gym with more payments than one page holds has all of them in its sums', async () => {
  const rows = Array.from({ length: 5 }, (_, i) => i);
  const asked: number[] = [];
  const read = (list: number[]) => async (page: number) => { asked.push(page); return list.slice((page - 1) * 2, page * 2); };
  expect(await everyPage(read(rows), 2)).toEqual(rows);
  expect(await everyPage(read(rows.slice(0, 4)), 2)).toEqual([0, 1, 2, 3]);
  expect(asked).toEqual([1, 2, 3, 1, 2, 3]);
});

test('the latest payments come first, by the day they were paid', () => {
  const old = paid(1, new Date(2026, 0, 1)); const recent = paid(2, new Date(2027, 0, 5)); const unpaid = paid(3, new Date(2026, 5, 1), { paidAt: null });
  const rows = [old, recent, unpaid];
  expect(latestPayments(rows, 2).map((p) => p.amount)).toEqual([2, 3]);
  expect(rows[0]).toBe(old);
  expect(paymentDate(unpaid)).toBe(unpaid.createdAt);
});

test('both answer shapes of the payments list are read; labels are spaced words', () => {
  const row = paid(1, NOW);
  expect([unwrapPayments([row]), unwrapPayments({ items: [row] }), unwrapPayments(undefined)]).toEqual([[row], [row], []]);
  expect(['SessionPackage', 'bank_transfer', 'Cash', null, undefined].map((v) => humanize(v))).toEqual(['Session Package', 'bank transfer', 'Cash', '', '']);
});
