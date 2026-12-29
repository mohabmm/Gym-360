import { readdirSync, statSync } from 'node:fs';
import { join } from 'node:path';
import type { ComponentType } from 'react';
import { test, expect } from '@playwright/test';
import apiClient from '../api-client';
import { apiClient as sharedClient } from '@gym360/ui/lib/api-client';
import { quietGym } from '../../../../flows/support/staff-data';
import { drawPage, wordsOn, type OnScreen } from '../../../../test-support/page';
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
const GYMS: Record<string, () => Record<string, unknown>> = {
  'a working gym': arabicGym,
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
    expect(wordsOn(html).some((words) => /[\u0600-\u06FF]/.test(words)), 'the page has words').toBe(true);
  });
}
