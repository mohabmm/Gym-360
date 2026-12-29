import { FEATURE_FLAG_KEYS as K } from '../../packages/@gym360/ui/src/lib/feature-flags/keys';
import { box, button, card } from '../support/page';
import { page as listPage } from '../support/pages';
import { accessToken } from '../support/room';
import { expect, GOLD_HOUSE, test } from '../support/staff';
import { ALI, flags, GYM, quietGym } from '../support/staff-data';

test("the manager's morning view: members, money, visits and coaches of this gym", async ({ page, room, enter }) => {
  await room.answers({ 'GET /billing/revenue': { totalRevenue: 48000, currency: 'EGP' } });
  await enter('manager', '/');
  await expect(page.getByRole('heading', { name: /, Nada Ali!$/ })).toBeVisible();
  await expect(card(page, 'Active Members')).toContainText('1');
  await expect(card(page, 'Monthly Revenue')).toContainText('48,000');
  await expect(card(page, "Today's Check-ins")).toContainText('1');
  await expect(card(page, 'Active Trainers')).toContainText('1');
  await expect(box(page, 'Coach of the Month')).toContainText('Omar Fathy');
  await expect(box(page, 'Recent Activity')).toContainText('Ali Hassan - Session Package');
});

test("the desk's home shows no income, asks for none, and offers only pages the desk can open", async ({ page, room, enter }) => {
  await enter('receptionist', '/');
  await expect(box(page, 'Recent Activity')).toContainText('Ali Hassan - Session Package');
  await expect(card(page, 'Active Members')).toContainText('1');
  await expect(card(page, 'Monthly Revenue')).toHaveCount(0);
  await expect(page.getByText('Revenue Trend')).toHaveCount(0);
  expect(await room.calls('GET /billing/revenue')).toEqual([]);
  const links = page.locator('aside a, main a');
  const hrefs = await links.evaluateAll((all) => all.map((a) => a.getAttribute('href')));
  for (const closed of ['/classes', '/announcements', '/staff', '/settings', '/analytics']) expect(hrefs).not.toContain(closed);
  expect(hrefs).toEqual(expect.arrayContaining(['/members', '/billing', '/check-ins']));
});

const SILVER = { gymId: 'gym-2', name: 'Silver House', slug: 'silver', schemaPrefix: 'g2_' };
const ownsBoth = { session: { ownedGyms: [GOLD_HOUSE, SILVER] } };

test('an owner moves to their other gym from the top of any page and lands on that gym\'s home', async ({ page, room, enter }) => {
  const other = Object.fromEntries(Object.entries(quietGym()).map(([key, value]) => [key.replace('gym-1', 'gym-2'), value]));
  await room.answers({ ...other, 'GET /gyms/gym-2/members': listPage([ALI, { ...ALI, memberId: 'm5' }, { ...ALI, memberId: 'm6' }]) });
  await room.answers({ 'POST /identity/select-gym': { accessToken: accessToken(room.name, { gymId: 'gym-2', schemaPrefix: 'g2_' }), refreshToken: 'r2', user: { gymId: 'gym-2', gymName: 'Silver House' } } });
  await enter('owner', '/members', ownsBoth);
  await button(page.locator('main'), /Gold House/).click();
  await page.getByRole('option', { name: /Silver House/ }).click();
  await expect(page.getByText('Here is what is happening at Silver House today.')).toBeVisible();
  await expect(card(page, 'Active Members')).toContainText('3');
  expect(await room.bodySent('POST /identity/select-gym')).toEqual({ gymId: 'gym-2' });
  expect((await room.sent('GET /gyms/gym-2/members')).gym).toBe('gym-2');
});

test('a gym that cannot be opened leaves the owner where they were, and says why', async ({ page, room, enter }) => {
  await room.refuses('POST /identity/select-gym', 'This gym is suspended.', 403);
  await enter('owner', '/', ownsBoth);
  await button(page.locator('main'), /Gold House/).click();
  await page.getByRole('option', { name: /Silver House/ }).click();
  await expect(page.getByText('This gym is suspended.')).toBeVisible();
  await expect(page.getByText('Here is what is happening at Gold House today.')).toBeVisible();
});

test("today's schedule shows only today's classes", async ({ page, room, enter }) => {
  const at = (name: string, dayOfWeek: string) => ({ id: name, name, trainerId: 't1', trainerName: 'Omar', capacity: 20, bookedCount: 3, schedule: { dayOfWeek, startTime: '18:00:00', durationMinutes: 60, isRecurring: true } });
  const cairoDay = (daysAhead: number) => new Date(Date.now() + daysAhead * 86_400_000).toLocaleDateString('en-US', { timeZone: 'Africa/Cairo', weekday: 'long' }).toLowerCase();
  await room.answers({ [`GET ${GYM}/classes`]: [at('Yoga today', cairoDay(0)), at('Boxing tomorrow', cairoDay(1))] });
  await enter('manager', '/');
  await expect(box(page, "Today's Schedule")).toContainText('Yoga today');
  await expect(box(page, "Today's Schedule")).not.toContainText('Boxing tomorrow');
});

test('a coach waiting for approval and a frozen member are flagged', async ({ page, enter }) => {
  await enter('manager', '/');
  await expect(box(page, 'Needs Attention')).toContainText('1 trainer awaiting review');
  await expect(box(page, 'Needs Attention')).toContainText('1 member account frozen');
});

test('everything that waits for somebody is under "Needs Attention", each line leading to its page', async ({ page, room, enter }) => {
  await room.answers({
    'GET /billing/package-interest': [{ id: 'l1', memberName: 'Ali Hassan' }],
    'GET /scheduling/sessions/review': [{ id: 's1', memberId: 'm1', trainerId: 't1', scheduledAt: '2026-12-20T16:00:00Z', memberConfirmation: 'Disputed' }],
  });
  await enter('manager', '/');
  const waiting = box(page, 'Needs Attention');
  await expect(waiting.getByRole('link', { name: /Disputed sessions/ })).toHaveAttribute('href', '/pt/review');
  await expect(waiting.getByRole('link', { name: /Interested in a package/ })).toHaveAttribute('href', '/pt/interests');
  await expect(page.getByText('All caught up')).toHaveCount(0);
  await waiting.getByRole('link', { name: /Disputed sessions/ }).click();
  await expect(page).toHaveURL(/\/pt\/review$/);
});

test('the desk lists who to call: interested members, finished trials, disputed sessions', async ({ page, room, enter }) => {
  await room.answers({ 'GET /billing/package-interest': [{ id: 'l1', memberName: 'Ali Hassan' }, { id: 'l2', memberName: 'Mona Adel' }] });
  await enter('receptionist', '/');
  const main = page.locator('main');
  // Said once on the page, and only what does wait.
  await expect(main.locator('a[href="/pt/interests"]')).toHaveCount(1);
  await expect(box(page, 'Needs Attention').locator('a[href="/pt/interests"]')).toContainText('2 members waiting for a call');
  for (const nobody of ['/pt/trials', '/pt/finished', '/pt/review']) await expect(main.locator(`a[href="${nobody}"]`)).toHaveCount(0);
  await expect(main.locator('a[href="/pt/dashboard"]')).toHaveCount(0);
});

test('the owner reads the private training of the month in one line, which opens all of it', async ({ page, enter }) => {
  await enter('owner', '/');
  const month = page.locator('main a[href="/pt/dashboard"]');
  await expect(month).toContainText('75%');
  await month.click();
  await expect(card(page, 'Package money kept (received EGP 3,400, given back EGP 500)')).toContainText('2,900');
});

test('the dashboard is Arabic for whoever works in Arabic', async ({ page, enter }) => {
  await enter('manager', '/', { lang: 'ar' });
  await expect(page.getByRole('heading', { name: 'محتاج متابعة' })).toBeVisible();
  await expect(page.locator('html')).toHaveAttribute('dir', 'rtl');
});

test('a receptionist cannot open pages of the owner or the manager', async ({ page, enter }) => {
  await enter('receptionist', '/');
  for (const path of ['/staff', '/analytics', '/settings', '/kiosk-pin', '/trainers/t1', '/pt/dashboard', '/pt/plan-templates', '/data-import']) {
    await page.goto(path);
    await expect(page, path).toHaveURL(/:\d+\/$/);
  }
});

test('a receptionist can open what the desk needs', async ({ page, enter }) => {
  await enter('receptionist', '/members');
  for (const [path, title] of [['/members', 'Members'], ['/check-ins', 'Check-Ins'], ['/billing', 'Billing'], ['/trainers', 'Trainers'], ['/pt/interests', 'Interested in a package']]) {
    await page.goto(path);
    await expect(page.getByRole('heading', { level: 1, name: title, exact: true })).toBeVisible();
  }
});

test('what a gym has not bought is not in its menu, and its address leads home', async ({ page, room, enter }) => {
  await room.answers(flags([K.GYM_MEMBERSHIPS, K.GYM_ATTENDANCE]));
  await enter('owner', '/');
  await expect(page.locator('aside').getByRole('link', { name: 'Check-Ins' })).toBeVisible();
  await expect(page.locator('aside').getByRole('link', { name: 'Classes' })).toHaveCount(0);
  await expect(page.locator('aside').getByRole('link', { name: 'Billing' })).toHaveCount(0);
  await page.goto('/classes');
  await expect(page).toHaveURL(/:\d+\/$/);
});
