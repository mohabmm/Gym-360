import { readdirSync, statSync } from 'node:fs';
import { join } from 'node:path';
import type { ComponentType } from 'react';
import { test, expect } from '@playwright/test';
import apiClient from '../api-client';
import { apiClient as sharedClient } from '@gym360/ui/lib/api-client';
import { quietGym } from '../../../../flows/support/staff-data';
import { drawPage, wordsOn, type OnScreen } from '../../../../test-support/page';
import { joinedWords } from '../../../../test-support/joined-words';
import { ApiFailure, DESK, fakeNetwork } from './support';

const OWNER = { ...DESK, name: 'نور سمير', staffSubRole: 'owner', gymName: 'فيرست جيم' };

/** A gym whose people, packages and coaches have Arabic names: whatever is still in English is the site's own. */
const NAMES: [RegExp, string][] = [
  [/Ali/g, 'علي'], [/Hassan/g, 'حسن'], [/Mona/g, 'منى'], [/Adel/g, 'عادل'], [/Omar/g, 'عمر'], [/Fathy/g, 'فتحي'], [/Karim/g, 'كريم'], [/Sami/g, 'سامي'], [/Nada/g, 'ندى'],
  [/"Strength"/g, '"قوة"'], [/Ten years/g, 'عشر سنين'], [/"Monthly"/g, '"شهري"'], [/"12 sessions"/g, '"باقة 12 حصة"'], [/First Gym/g, 'فيرست جيم'],
];
const arabicGym = () => JSON.parse(NAMES.reduce((text, [from, to]) => text.replace(from, to), JSON.stringify(quietGym())));

/** Read the same in both languages: addresses, codes, the product, days written by the fake server. */
const SAME = /Gym 360|WhatsApp|https?:\/\/\S+|\S+@\S+|#[0-9A-Fa-f]{6}|\.xlsx|\b(xlsx|EGP|InBody|Excel|Odoo|QR|PIN|RPE|HIIT|Pro|Business|English|AM|PM|AR|EN)\b/g;

const app = join(__dirname, '../../app');
const pagesIn = (folder: string): string[] =>
  readdirSync(folder).flatMap((name) => {
    const path = join(folder, name);
    if (statSync(path).isDirectory()) return pagesIn(path);
    return name === 'page.tsx' ? [path] : [];
  });

const PLACES: Record<string, OnScreen> = {
  'members/[id]': { params: { id: 'm1' }, path: '/members/m1' },
  'trainers/[id]': { params: { id: 't1' }, path: '/trainers/t1' },
  'plan-templates/[id]': { params: { id: 'new' }, path: '/pt/plan-templates/new' },
};

const isNothing = (key: string) => !/feature-flags|plan-features|pt-dashboard|plan-summary|members\/m1$|trainers\/t1$/.test(key);
const MEMBER = { memberId: 'm1', memberName: 'علي حسن', memberPhone: '01001234567', trainerId: 't1', trainerName: 'عمر فتحي', daysSinceFinished: 6, finishedAt: '2026-12-20T10:00:00Z' };
const TEMPLATE = { id: 'g1', scope: 'Gym', name: 'مبتدئ', nameAr: 'مبتدئ', goal: 'WeightLoss', daysPerWeek: 3, durationWeeks: 4, isSample: true };
/** A row on each of the desk's lists. */
const busyDesk = () => ({
  ...arabicGym(),
  'GET /billing/package-interest': [{ ...MEMBER, id: 'l1', source: 'Renewal', requestedSessions: 12, createdAt: '2026-12-20T10:00:00Z', state: 'pending' }],
  'GET /billing/trials/not-converted': [{ ...MEMBER, packageId: 'p1', conversionWindowClosed: false }],
  'GET /billing/packages/finished': [{ ...MEMBER, packageId: 'p2', totalSessions: 12 }],
  'GET /scheduling/sessions/review': [{ id: 's1', memberId: 'm1', trainerId: 't1', scheduledAt: '2026-12-20T16:00:00Z', memberConfirmation: 'Disputed', disputeReason: 'ما كنتش موجود' }],
  'GET /training/plan-templates': [TEMPLATE],
});
const GYMS: Record<string, () => Record<string, unknown>> = {
  'a working gym': arabicGym,
  'a busy desk': busyDesk,
  'a new gym with nothing in it': () => Object.fromEntries(Object.entries(arabicGym()).map(([key, reply]) => [key, isNothing(key) ? [] : reply])),
  'a server that refuses in English': () =>
    Object.fromEntries(Object.entries(arabicGym()).map(([key, reply]) => [key, isNothing(key) ? new ApiFailure(500, { errors: [{ code: 'X', message: 'Something went wrong' }] }) : reply])),
};

for (const file of pagesIn(app)) {
  // Read while the tests are collected: Playwright understands TypeScript only then.
  // eslint-disable-next-line @typescript-eslint/no-require-imports
  const Page: ComponentType<object> = require(file).default;
  const name = file.slice(app.length + 1).replace('/page.tsx', '');
  for (const [state, gymOf] of Object.entries(GYMS)) test(`in Arabic the page "${name}" has no English word on it: ${state}`, async () => {
    const gym = gymOf();
    fakeNetwork(apiClient, gym);
    fakeNetwork(sharedClient, gym);
    const place = Object.entries(PLACES).find(([part]) => name.includes(part))?.[1] ?? {};
    const html = await drawPage(Page, { params: place.params ?? {}, searchParams: {} }, { user: OWNER, ...place });
    const english = wordsOn(html).filter((words) => /[A-Za-z]{2,}/.test(words.replace(SAME, ' ')));
    expect(english).toEqual([]);
    expect(joinedWords(html), 'words drawn as one').toEqual([]);
    expect(wordsOn(html).some((words) => /[\u0600-\u06FF]/.test(words)), 'the page has words').toBe(true);
  });
}
