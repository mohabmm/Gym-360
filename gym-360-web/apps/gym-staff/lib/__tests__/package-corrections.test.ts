import { expect, test } from '@playwright/test';
import { PackageMoneyModal } from '../../components/billing/PackageMoneyModal';
import { MemberTabContent } from '../../components/members/MemberDetailTabs';
import { drawPage, wordsOn } from '../../../../test-support/page';
import apiClient from '../api-client';
import { useCancelledPackages } from '../hooks/useBilling';
import { useMemberPackages } from '../hooks/useMembers';
import { useCancelPackage, useCorrectPackagePrice, useGivePackageMoneyBack } from '../hooks/usePackageCorrections';
import {
  afterGivingBack, canBeCorrected, cancelledMoney, correctionLines, leftToGiveBack,
  sessionsTaken, suggestedGiveBack, takenBackLines, type CorrectablePackage,
} from '../package-corrections';
import { leftToPay } from '../package-money';
import type { MemberListItem, PaymentListItem } from '@gym360/ui';
import { refusalWords } from '@gym360/ui/lib/server-refusal';
import { correctionWords } from '../corrections-text';
import { ApiFailure, GYM, fakeNetwork, renderHook, runMutation, runQuery } from './support';

const { en: EN, ar: AR } = correctionWords;
const plain = (text: string | null) => (text ?? '').replace(/\s+/g, ' ');

/** Sold 10 for 2,000, all paid; 3 were trained, worth 600. */
const sold: CorrectablePackage = {
  id: 'k1', memberName: 'Ali', status: 'Active', totalSessions: 10, remainingSessions: 7, totalPrice: 2000, paidAmount: 2000, moneyState: 'Paid',
  amountDue: 2000, takenValue: 600,
};
const cancelled: CorrectablePackage = {
  ...sold, status: 'Cancelled', remainingSessions: 0, cancelledSessions: 7, cancelledAt: '2026-12-29T12:00:00Z', cancelledByName: 'Noha',
  cancelReason: 'Not the package asked for', givenBackAmount: 1400, paidAmount: 600, amountDue: 600,
};

test('the question says what is cancelled, what stays counted and how the account stands', () => {
  expect(AR.question(7, sessionsTaken(sold))).toBe('هيتلغي 7 حصص، والـ3 اللي اتاخدوا يفضلوا محسوبين.');
  expect(EN.question(10, 0)).toContain('the whole package');
  expect(suggestedGiveBack(sold)).toBe(1400);
  expect(afterGivingBack(sold, 1400, EN)).toBe(EN.settled);
  expect(plain(afterGivingBack(sold, 1000, EN))).toContain('400 still owed to the member');
  expect(plain(afterGivingBack(sold, 1500, EN))).toContain('100 still owed to the gym');
});

test('afterwards the package says who, how many, what went back and why, and owes only the sessions taken', () => {
  const lines = correctionLines(cancelled, EN).map(plain);
  expect(lines[0]).toMatch(/^The rest was cancelled · 7 sessions · .*Noha$/);
  expect(lines[1]).toContain('1,400 given back');
  expect(lines.slice(2)).toEqual(['Taken and counted: 3', 'Reason: Not the package asked for']);
  expect([leftToPay(cancelled), leftToGiveBack(cancelled), cancelledMoney(cancelled, EN)]).toEqual([0, 0, EN.settled]);
  expect(leftToGiveBack({ ...cancelled, paidAmount: 1000 })).toBe(400);
  expect(correctionLines(sold, EN)).toEqual([]);
});

test('what the gym gave back of its own will is said, and is nobody\'s debt', () => {
  const newServer = { ...sold, forgivenAmount: 0 };
  expect(plain(afterGivingBack(newServer, 1500, EN))).toMatch(/^The gym let .*100 of the sessions taken go · The account is settled$/);
  expect(plain(afterGivingBack({ ...newServer, paidAmount: 400 }, 100, EN))).toMatch(/100 of the sessions taken go · .*200 still owed to the gym$/);
  expect(plain(afterGivingBack(newServer, 1000, EN))).toContain('400 still owed to the member');
  const kind = { ...cancelled, givenBackAmount: 1500, paidAmount: 500, amountDue: 500, forgivenAmount: 100 };
  expect(correctionLines(kind, EN).map(plain)[2]).toMatch(/^The gym let .*100 of the sessions taken go$/);
  expect([leftToPay(kind), leftToGiveBack(kind)]).toEqual([0, 0]);
});

test('the money window of a cancelled package shows what the sessions are worth, what was paid and what the gym let go', async () => {
  fakeNetwork(apiClient);
  const pkg = { ...cancelled, paidAmount: 500, amountDue: 500, forgivenAmount: 100 };
  const words = wordsOn(await drawPage(PackageMoneyModal, { pkg, onClose: () => {} })).map(plain);
  const sum = (label: string) => words[words.indexOf(label) + 1];
  expect(sum(AR.takenWorth)).toContain('600');
  expect(sum(AR.letGo)).toContain('100');
});

test('a corrected price keeps the first one beside it', () => {
  const [text] = correctionLines({ ...sold, priceBefore: 2400, priceCorrectedByName: 'Noha', priceCorrectionReason: 'Typed wrong' }, EN).map(plain);
  expect(text).toMatch(/it was .*2,400, now .*2,000 · Noha · Reason: Typed wrong/);
});

test('only a running package is put right, and only where the server can', () => {
  expect([sold, cancelled, { ...sold, remainingSessions: 0 }, { ...sold, amountDue: undefined }].map(canBeCorrected)).toEqual([true, false, false, false]);
});

test('a cancel sent again after a lost answer is the same money; nothing given back sends no money', async () => {
  let down = true;
  const sent = fakeNetwork(apiClient, { 'POST /billing/packages/k1/cancel': () => (down ? new ApiFailure(504) : 'k1') });
  const { result } = renderHook(() => useCancelPackage('k1'));
  const cancel = { reason: 'Wrong', sessionsLeft: 7, givenBack: { amount: 1400, paymentMethod: 'Cash' } };
  await result.mutateAsync(cancel).catch(() => null);
  down = false;
  await result.mutateAsync(cancel);
  expect(sent[1].body).toEqual({ reason: 'Wrong', sessionsLeft: 7, givenBack: 1400, paymentMethod: 'Cash', paymentId: expect.any(String) });
  expect(sent[0].body).toEqual(sent[1].body);

  await result.mutateAsync({ reason: 'Wrong', sessionsLeft: 7 });
  expect(sent[2].body).toEqual({ reason: 'Wrong', sessionsLeft: 7 });
});

test('the price and money given back later go to that package, and its lists are read again', async () => {
  const sent = fakeNetwork(apiClient);
  const { refreshed } = await runMutation(() => useCorrectPackagePrice('k1'), { totalPrice: 2200, reason: 'Typed wrong' });
  await runMutation(() => useGivePackageMoneyBack('k1'), { amount: 400, paymentMethod: 'Cash' });
  expect(refreshed).toContainEqual(['packages']);
  expect(sent.map((r) => [r.url, r.body])).toEqual([
    ['/billing/packages/k1/price', { totalPrice: 2200, reason: 'Typed wrong' }],
    ['/billing/packages/k1/refunds', { amount: 400, paymentMethod: 'Cash', paymentId: expect.any(String) }],
  ]);
});

test('the lists carry what was put right, and the cancelled ones have their own list', async () => {
  const sent = fakeNetwork(apiClient, { 'GET /billing/packages': [{ ...cancelled, name: 'x' }] });
  const { data, key } = await runQuery(() => useCancelledPackages(true));
  expect([key, sent[0].params]).toEqual([['packages', GYM, 'cancelled'], { status: 'Cancelled' }]);
  expect(data[0]).toMatchObject({ status: 'Cancelled', cancelledByName: 'Noha', amountDue: 600 });
  expect((await runQuery(() => useMemberPackages('m1'))).data[0]).toMatchObject({ cancelledSessions: 7, amountDue: 600 });
});

test("money given back reads as given back among the member's payments, not as a payment below zero", async () => {
  const payments: PaymentListItem[] = [
    { id: 'p1', memberName: 'علي', amount: -1400, method: 'cash', type: 'session_package', status: 'completed', createdAt: '2026-12-29T12:00:00Z' },
  ];
  const member: MemberListItem = { id: 'm1', name: 'علي', nameAr: 'علي', email: '', phone: '', status: 'active', section: 'mixed', joinDate: '2026-12-01', expiryDate: '' };
  const html = await drawPage(MemberTabContent, { tab: 'Payments', member, payments, packages: [], loading: false, trainerNameById: new Map() });
  const words = wordsOn(html).join(' ');
  expect(words).toContain('رجع للعضو');
  expect(words).not.toContain('-');
});

test('a session taken back says who and why', () => {
  expect(takenBackLines({ byName: 'Noha', reason: 'Wrong day' }, EN)).toEqual(['Taken back · Noha', 'Reason: Wrong day']);
  expect(takenBackLines({ byCoach: true }, AR)).toEqual(['اترجّعت · الكابتن']);
  expect(takenBackLines({ afterObjection: true, reason: 'Not me' }, EN)).toEqual(['Taken back · the front desk', 'After the member objected · Not me']);
});

test('what the desk can do something about is said in its language', () => {
  const refused = (code: string) => refusalWords({ code: `Billing.${code}`, message: 'server words', status: 409 }, 'ar');
  expect(refused('SessionUnderReview.Conflict')).toContain('عليها اعتراض');
  expect(refused('PackageSessions.Conflict')).toContain('راجع الأرقام');
  expect(refused('MoneyGivenBack.Conflict')).toContain('صلّح اللي رجع الأول');
  expect(refused('PriceBelowPaid')).toContain('صلّح الدفعة الأول');
});
