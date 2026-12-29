import type { Locator, Page } from '@playwright/test';
import { fitsAcross, isWithinReach, noSurprisesWhileDrawing } from '../support/fits';
import { button, dialog, row } from '../support/page';
import { expect, test } from '../support/staff';
import { ALI, GYM } from '../support/staff-data';

const WHO = { memberId: 'm1', memberName: 'Ali Hassan', memberPhone: '01001234567', trainerId: 't1', trainerName: 'Omar Fathy' };
const DESK_LISTS = {
  'GET /billing/package-interest': [{ ...WHO, id: 'l1', source: 'Renewal', requestedSessions: 24, requestedPackageName: 'Summer', state: 'pending', createdAt: '2026-12-20T10:00:00Z' }],
  'GET /billing/trials/not-converted': [{ ...WHO, packageId: 'p1', finishedAt: '2026-12-20T10:00:00Z', daysSinceFinished: 6, conversionWindowClosed: false }],
  'GET /billing/packages/finished': [{ ...WHO, packageId: 'p2', totalSessions: 12, finishedAt: '2026-12-20T10:00:00Z', daysSinceFinished: 6 }],
  'GET /scheduling/sessions/review': [{ id: 's1', memberId: 'm1', trainerId: 't1', scheduledAt: '2026-12-20T16:00:00Z', memberConfirmation: 'Disputed' }],
};

const link = (scope: Page | Locator, name: string) => scope.getByRole('link', { name, exact: true });

/** What somebody has to press on each page, in the row of Ali or of a colleague. */
const TO_PRESS: [string, (page: Page) => Locator[]][] = [
  ['/packages', (page) => [button(row(page, 'Ali Hassan'), 'Received the money'), button(page, 'Sell a package')]],
  ['/pt/interests', (page) => [link(page, 'Sell'), link(page, 'WhatsApp'), button(page, 'Close lead')]],
  ['/pt/trials', (page) => [link(page, 'Sell'), link(page, 'Call')]],
  ['/pt/finished', (page) => [link(page, 'Sell'), link(page, 'Call')]],
  ['/pt/review', (page) => [button(page, 'Reverse')]],
  ['/staff', (page) => [button(row(page, 'nada@x.com'), 'New password'), button(page, /Add Staff/)]],
  ['/settings', (page) => [button(page, /Save Changes/), button(page, 'Save Hours')]],
  ['/members', (page) => [button(page, /Add Member/)]],
  ['/billing', (page) => [button(page, /Record Payment/), button(row(page, 'Ali Hassan'), /Void/)]],
  ['/', () => []],
];

for (const width of [320, 390, 430, 820]) {
  test(`at ${width} wide no page is wider than the screen, and what is to be pressed is on it`, async ({ page, room, enter }) => {
    test.setTimeout(90_000);
    await page.setViewportSize({ width, height: 900 });
    await room.answers(DESK_LISTS);
    await enter('owner', '/');
    for (const [path, buttons] of TO_PRESS) {
      await page.goto(path);
      for (const one of buttons(page)) await isWithinReach(one);
      await page.waitForLoadState('networkidle');
      await fitsAcross(page);
    }
  });
}

test('on a phone the money window fits too', async ({ page, enter }) => {
  await page.setViewportSize({ width: 320, height: 700 });
  await enter('receptionist', '/packages');
  await button(row(page, 'Ali Hassan'), 'Received the money').click();
  await isWithinReach(button(dialog(page, /Ali Hassan/), 'Write it down'));
  await fitsAcross(page);
});

test('in Arabic every page is drawn once, in Arabic, and starts at the right side of the phone', async ({ page, room, enter }) => {
  test.setTimeout(90_000);
  await page.setViewportSize({ width: 390, height: 844 });
  await room.answers({ ...DESK_LISTS, [`GET ${GYM}/members/m1`]: ALI, 'GET /billing/members/m1/payments': [], 'GET /training/plan-unlocks': { traineeId: 'm1', coaches: [] } });
  const said = noSurprisesWhileDrawing(page);
  await enter('owner', '/', { lang: 'ar' });
  for (const path of ['/', '/members', '/members/m1', '/packages', '/pt/interests', '/pt/dashboard', '/staff', '/settings', '/billing']) {
    await page.goto(path);
    const title = await page.getByRole('heading', { level: 1 }).boundingBox();
    expect((title?.x ?? 0) + (title?.width ?? 0), path).toBeGreaterThan(390 - 60);
    await page.waitForLoadState('networkidle');
    await fitsAcross(page);
  }
  expect(said).toEqual([]);
});
