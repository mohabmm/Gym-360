import type { ComponentType } from 'react';
import { expect, test } from '@playwright/test';
import apiClient from '../api-client';
import { page as listPage } from '../../../../flows/support/pages';
import { ALI, GYM, quietGym } from '../../../../flows/support/staff-data';
import { drawPage, wordsOn, type OnScreen } from '../../../../test-support/page';
import { memberWords } from '../members-text';
import { samePersonAgain } from '../deleted-account';
import { useMembers } from '../hooks/useMembers';
import { loginWords } from '../login-text';
import { DESK, fakeNetwork, runQuery } from './support';

// Read while the tests are collected: Playwright understands TypeScript only then.
/* eslint-disable @typescript-eslint/no-require-imports */
const Member: ComponentType<object> = require('../../app/(dashboard)/members/[id]/page').default;
const Members: ComponentType<object> = require('../../app/(dashboard)/members/page').default;

const T = memberWords.ar;
const GONE = { ...ALI, status: 'Deleted', isFrozen: true };
const gymWith = (member: object) => ({ ...quietGym(), [`GET ${GYM}/members/m1`]: member, [`GET ${GYM}/members`]: listPage([member]), 'GET /billing/members/m1/payments': [] });

async function seen(Page: ComponentType<object>, member: object, screen: OnScreen = {}) {
  fakeNetwork(apiClient, gymWith(member));
  const html = await drawPage(Page, {}, { params: { id: 'm1' }, path: '/members/m1', user: { ...DESK, principalType: 'Owner', staffSubRole: 'owner' }, ...screen });
  return { html, words: wordsOn(html) };
}

test('a member who deleted the account stays in the list with a mark, and never counts as active or frozen', async () => {
  const { words } = await seen(Members, GONE);
  expect(words).toEqual(expect.arrayContaining([T.accountDeleted, 'Ali Hassan']));
  expect((await runQuery(useMembers)).data[0].status).toBe('deleted');
});

test('their page opens and says why nothing is sold; nothing that needs an account is offered', async () => {
  const { words } = await seen(Member, GONE);
  expect(words).toEqual(expect.arrayContaining([T.accountDeleted, T.howToComeBack, T.settleFirst]));
  for (const needsAccount of [T.sell, 'تعديل', loginWords.ar.newPassword]) expect(words).not.toContain(needsAccount);
  expect(words).toContain(T.tabs.Sessions);
  const { words: before } = await seen(Member, ALI);
  expect(before).toEqual(expect.arrayContaining([T.sell, loginWords.ar.newPassword]));
});

test('they come back with a new account, filled in from the old one, unless one was made already', async () => {
  const { html } = await seen(Member, GONE);
  expect(html).toContain('href="/members?again=m1"');
  const { html: isBack } = await seen(Member, { ...GONE, email: 'deleted-1@gymapp.local' });
  expect(isBack).not.toContain('again=');
  expect(isBack).toContain(T.cameBack);
  const { html: adding } = await seen(Members, GONE, { path: '/members', search: 'again=m1' });
  for (const value of ['Ali', 'Hassan', ALI.phoneNumber, ALI.email]) expect(adding).toContain(`value="${value}"`);
  const listed = (await runQuery(useMembers)).data[0];
  expect(samePersonAgain({ ...listed, email: 'imported-1@gymapp.local' }).email, 'a made-up address is not offered').toBe('');
});

test('a gym without members reads "no members yet", not "nobody matches"', async () => {
  fakeNetwork(apiClient, { ...quietGym(), [`GET ${GYM}/members`]: listPage([]) });
  expect(wordsOn(await drawPage(Members, {}, { path: '/members' }))).toContain(T.noneYet);
  expect(wordsOn(await drawPage(Members, {}, { path: '/members', search: 'search=zzz' }))).toContain(T.empty);
});
