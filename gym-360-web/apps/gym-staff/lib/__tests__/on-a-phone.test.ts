import type { ComponentType } from 'react';
import { expect, test } from '@playwright/test';
import apiClient from '../api-client';
import { GYM, quietGym } from '../../../../flows/support/staff-data';
import { drawPage, wordsOn, type OnScreen } from '../../../../test-support/page';
import { useGym } from '../hooks/useGym';
import { billingWords } from '../billing-text';
import { homeWords } from '../home-text';
import { leavingWords } from '../leaving-text';
import { ptText } from '../pt-text';
import { DESK, fakeNetwork, runQuery } from './support';

// Read while the tests are collected: Playwright understands TypeScript only then.
/* eslint-disable @typescript-eslint/no-require-imports */
const pageOf = (name: string): ComponentType<object> => require(`../../app/(dashboard)/${name}page`).default;
const [Home, Staff, Settings, Trials, Interests, Billing] = ['', 'staff/', 'settings/', 'pt/trials/', 'pt/interests/', 'billing/'].map(pageOf);

const PT = ptText('ar');
const billing = billingWords.ar;
const OWNER: OnScreen = { user: { ...DESK, id: 'me', staffSubRole: 'owner' } };
const WHO = { memberId: 'm1', memberName: 'علي حسن', memberPhone: '01001234567', trainerId: 't1', trainerName: 'عمر' };
const TRIAL = { ...WHO, packageId: 'p1', finishedAt: '2026-12-20T10:00:00Z', daysSinceFinished: 6, conversionWindowClosed: false };
const LEAD = { ...WHO, id: 'l1', source: 'Renewal', createdAt: '2026-12-20T10:00:00Z', state: 'pending' };

const draw = (Page: ComponentType<object>, more: Record<string, unknown> = {}, screen: OnScreen = OWNER) => {
  fakeNetwork(apiClient, { ...quietGym(), ...more });
  return drawPage(Page, {}, screen);
};

/** The rows of a page's list and, of each cell, what the phone reads before it. */
const cellsOf = (html: string) => [...html.matchAll(/<td role="cell"(?: data-label="([^"]*)")? class="([^"]*)"/g)].map(([, label, classes]) => ({ label, classes: classes.split(' ') }));

// WA-3: on a phone every button of these lists began outside the screen, and nothing said that there was more.
test('on a phone a row of a list is a card: its cells stand under each other and say their heading', async () => {
  const cells = cellsOf(await draw(Trials, { 'GET /billing/trials/not-converted': [TRIAL] }));
  expect(cells.map((c) => c.label)).toEqual([undefined, PT.coach, PT.finishedOn, undefined, undefined]);
  for (const { classes } of cells) expect(classes).toEqual(expect.arrayContaining(['flex', 'flex-wrap', 'md:table-cell']));
});

test('so is the list of payments, with "void" in the card', async () => {
  const html = await draw(Billing);
  expect(cellsOf(html).map((c) => c.label)).toEqual([undefined, ...[billing.type, billing.method, billing.amount, billing.status, billing.date], undefined]);
  expect(html.slice(html.lastIndexOf('<td'))).toContain(billing.void);
});

test('the staff page is such a list too, with "new password" and "left the gym" inside the card', async () => {
  const html = await draw(Staff, { [`GET ${GYM}/staff`]: [{ id: 's1', userId: 'u2', firstName: 'هنا', lastName: 'علي', role: 'Receptionist', email: 'h@x.com' }] });
  const last = html.slice(html.lastIndexOf('<td'));
  expect(last).toContain(leavingWords.ar.left);
  expect(last).toContain('flex flex-wrap');
});

test('no box of the settings page insists on being wider than its place', async () => {
  const html = await draw(Settings);
  const boxes = [...html.matchAll(/<input[^>]*class="([^"]*)"/g)].map((m) => m[1].split(' ')).filter((c) => c.includes('border') && ['flex-1', 'w-full'].some((wide) => c.includes(wide)));
  expect(boxes.length).toBeGreaterThan(6);
  for (const classes of boxes) expect(classes).toContain('min-w-0');
});

// WA-12
test('somebody who finished the trial can be sold a package right from the list, like in its two sister lists', async () => {
  const sellers = [[Trials, { 'GET /billing/trials/not-converted': [TRIAL] }], [Interests, { 'GET /billing/package-interest': [LEAD] }]] as const;
  for (const [Page, replies] of sellers) {
    const html = await draw(Page, replies);
    expect(html).toMatch(new RegExp(`<a[^>]*href="/packages\\?memberId=m1[^"]*"[^>]*>${PT.sell}</a>`));
  }
});

test("the home page says what waits once: one line for each thing, nothing for what does not wait", async () => {
  const html = await draw(Home, { 'GET /billing/package-interest': [LEAD, { ...LEAD, id: 'l2' }] });
  expect(html.match(/href="\/pt\/interests"/g)).toHaveLength(1);
  expect(wordsOn(html)).toContain(homeWords.ar.interests.count(2));
  expect(html).not.toContain('href="/pt/trials"');
});

// WA-12: a new gym's settings began with the street "TBD" in Cairo and the phone +200000000000.
test('details made up for a new gym are blanks to fill in', async () => {
  const made = { id: 'g', name: 'x', contact: { phone: '+200000000000', email: 'o@x.com' }, address: { street: 'TBD', city: 'Cairo', state: 'Cairo' } };
  fakeNetwork(apiClient, { [`GET ${GYM}`]: made });
  expect((await runQuery(useGym)).data).toMatchObject({ phone: '', email: 'o@x.com', street: '', city: '', area: '' });
  fakeNetwork(apiClient, { [`GET ${GYM}`]: { ...made, contact: { phone: '01001234567' }, address: { street: '9 El Tahrir', city: 'Giza', state: 'Dokki' } } });
  expect((await runQuery(useGym)).data).toMatchObject({ phone: '01001234567', street: '9 El Tahrir', city: 'Giza', area: 'Dokki' });
});
