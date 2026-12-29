import { test, expect } from '@playwright/test';
import PtDashboardPage from '../../app/(dashboard)/pt/dashboard/page';
import apiClient from '../api-client';
import {
  emptyRow, useDismissInterest, useKeepSession, useNotConvertedTrials, usePendingInterests, usePtDashboard, useReverseSession,
  useSessionsForReview,
} from '../hooks/usePt';
import { useChallengeAwards, usePlanSummary, useSetAwardDelivered } from '../hooks/useChallenge';
import { useMemberProgramUnlocks, useSetProgramUnlock } from '../hooks/useStarterPlan';
import { whatsAppLink } from '@gym360/ui/lib/utils';
import { quietGym } from '../../../../flows/support/staff-data';
import { drawPage, wordsOn } from '../../../../test-support/page';
import { DESK, GYM, atTime, fakeNetwork, runMutation, runQuery } from './support';

test('disputed sessions are listed, and giving one back refreshes the list and the package balance', async () => {
  const sent = fakeNetwork(apiClient, { 'GET /scheduling/sessions/review': [{ id: 's1', memberId: 'm1' }] });
  expect((await runQuery(() => useSessionsForReview())).data).toEqual([{ id: 's1', memberId: 'm1' }]);
  const { refreshed } = await runMutation(useReverseSession, 's1');
  expect(sent[1]).toEqual({ method: 'POST', url: '/scheduling/sessions/s1/reverse' });
  expect(refreshed).toEqual([['pt-review'], ['packages'], ['member-sessions']]);
});

test('a disputed session that did happen can be kept, so it leaves the list', async () => {
  const sent = fakeNetwork(apiClient, {});
  const { refreshed } = await runMutation(useKeepSession, 's1');
  expect(sent).toEqual([{ method: 'POST', url: '/scheduling/sessions/s1/dispute/reject' }]);
  expect(refreshed).toContainEqual(['pt-review']);
});

test('the desk gets the open "I am interested" leads and can close one', async () => {
  const sent = fakeNetwork(apiClient, { 'GET /billing/package-interest': [{ id: 'l1' }] });
  expect((await runQuery(() => usePendingInterests())).data).toEqual([{ id: 'l1' }]);
  const { refreshed } = await runMutation(useDismissInterest, 'l1');
  expect(sent).toEqual([
    { method: 'GET', url: '/billing/package-interest', params: { state: 'pending' } },
    { method: 'POST', url: '/billing/package-interest/l1/dismiss' },
  ]);
  expect(refreshed).toEqual([['pt-interests']]);
});

test('finished trials that did not buy are listed', async () => {
  fakeNetwork(apiClient, { 'GET /billing/trials/not-converted': [{ packageId: 'k1' }] });
  expect((await runQuery(() => useNotConvertedTrials())).data).toEqual([{ packageId: 'k1' }]);
});

test('private-training lists load only when the feature is on and a gym is chosen', async () => {
  fakeNetwork(apiClient, {});
  const lists = [useNotConvertedTrials, usePendingInterests, useSessionsForReview, (on: boolean) => usePtDashboard(30, on), usePlanSummary];
  fakeNetwork(apiClient, { 'GET /training/reports/plan-summary': {} });
  for (const list of lists as ((on: boolean) => { data: unknown })[]) {
    expect((await runQuery(() => list(true))).enabled).toBe(true);
    expect((await runQuery(() => list(false))).enabled).toBe(false);
    expect((await runQuery(() => list(true), { user: { ...DESK, gymId: '' } })).enabled).toBe(false);
  }
});

test('the PT dashboard asks for exactly the chosen number of days up to now', async () => {
  const sent = fakeNetwork(apiClient, { 'GET /billing/pt-dashboard': { totals: { sessionsLogged: 9 }, coaches: [] } });
  const now = new Date('2027-01-02T10:00:00Z');
  const { data } = await atTime(now, () => runQuery(() => usePtDashboard(30)));
  expect(sent[0].params).toEqual({ from: '2026-12-03T10:00:00.000Z', to: '2027-01-02T10:00:00.000Z' });
  expect(data.totals.sessionsLogged).toBe(9);
});

test('the PT dashboard says what stays in the till of the packages, and nothing where the server does not know', async () => {
  const wordsWith = async (money: object) => {
    fakeNetwork(apiClient, { ...quietGym(), 'GET /billing/pt-dashboard': { totals: { ...emptyRow(), ...money }, coaches: [] } });
    return wordsOn(await drawPage(PtDashboardPage, {}, { lang: 'en' })).join(' ').replace(/\s+/g, ' ');
  };
  expect(await wordsWith({ moneyReceived: 3400, moneyGivenBack: 500 })).toMatch(/2,900 Package money kept \(received .*3,400, given back .*500\)/);
  expect(await wordsWith({ moneyReceived: 3400, moneyGivenBack: 0 })).toMatch(/3,400 Package money received/);
  expect(await wordsWith({})).not.toContain('Package money');
});

test('a gym with no PT activity shows zeros', async () => {
  fakeNetwork(apiClient, { 'GET /billing/pt-dashboard': null });
  expect((await runQuery(() => usePtDashboard(7))).data).toEqual({ totals: emptyRow(), coaches: [] });
  expect(Object.values(emptyRow())).toEqual([0, 0, 0, 0, 0, 0]);
});

for (const [phone, link] of [
  ['01001234567', '201001234567'], ['+20 100 123 4567', '201001234567'], ['201001234567', '201001234567'], ['010-0123-4567', '201001234567'],
  ['00201001234567', '201001234567'],
  ['٠١٠٠١٢٣٤٥٦٧', '201001234567'],
]) {
  test(`WhatsApp opens the right chat for ${phone}`, () => {
    expect(whatsAppLink(phone)).toBe(`https://wa.me/${link}`);
  });
}

test('rewards still to hand over and rewards handed over are two lists, and ticking one saves it', async () => {
  const sent = fakeNetwork(apiClient, { 'GET /training/challenge/awards': [{ awardId: 'a1' }], 'PUT /training/challenge/awards/a1/delivered': { awardId: 'a1' } });
  const waiting = await runQuery(() => useChallengeAwards(false));
  const handedOver = await runQuery(() => useChallengeAwards(true));
  expect(waiting.data).toEqual([{ awardId: 'a1' }]);
  expect(waiting.key).not.toEqual(handedOver.key);
  expect(sent.map((r) => r.params)).toEqual([{ delivered: false }, { delivered: true }]);
  const { data, refreshed } = await runMutation(useSetAwardDelivered, { awardId: 'a1', delivered: true });
  expect(sent[2]).toEqual({ method: 'PUT', url: '/training/challenge/awards/a1/delivered', body: { delivered: true } });
  expect([data, refreshed]).toEqual([{ awardId: 'a1' }, [['challenge-awards']]]);
});

test('unlocking a program says which coach, which member and which length', async () => {
  const sent = fakeNetwork(apiClient, { 'GET /training/plan-unlocks': { traineeId: 'm1', coaches: [] }, 'PUT /training/plan-unlocks': { unlocked: true } });
  expect((await runQuery(() => useMemberProgramUnlocks('m1'))).data).toEqual({ traineeId: 'm1', coaches: [] });
  expect((await runQuery(() => useMemberProgramUnlocks('', true))).enabled).toBe(false);
  expect((await runQuery(() => useMemberProgramUnlocks('m1', false))).enabled).toBe(false);
  const body = { trainerId: 't1', traineeId: 'm1', unlocked: true, length: 'ThirtyDays' as const };
  const { data, refreshed } = await runMutation(useSetProgramUnlock, body);
  expect(sent[0].params).toEqual({ traineeId: 'm1' });
  expect(sent.at(-1)).toEqual({ method: 'PUT', url: '/training/plan-unlocks', body });
  expect([data, refreshed]).toEqual([{ unlocked: true }, [['plan-unlocks']]]);
});
