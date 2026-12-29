import type { Page } from '@playwright/test';
import { box, button, card, dialog, field, row } from '../support/page';
import { expect, test } from '../support/staff';
import { GYM } from '../support/staff-data';

/** The words of a member stand in a quotation: the page draws its marks around them. */
const reviewOn = (page: Page) => page.locator('q').getByText('Great coach', { exact: true });

const CREATE_STAFF = `POST ${GYM}/staff/create`;
const PROFILE = {
  id: 'gym-1', name: 'Gold House', description: 'Since 2010', contact: { phone: '0221234567', email: 'info@x.com', website: 'https://gold.eg' },
  address: { street: '9 Nile St', city: 'Cairo', state: 'Maadi', country: 'Egypt' }, branding: { primaryColor: '#111111', secondaryColor: '#222222', logoUrl: 'logo.png' },
};

test('the staff list and what each one may do', async ({ page, enter }) => {
  await enter('owner', '/staff');
  await expect(page.getByText('1 staff member at Gold House')).toBeVisible();
  await expect(row(page, 'nada@x.com')).toContainText('manager');
  await expect(box(page, 'What each role opens')).toContainText(/Owner.*Manager.*Receptionist.*Not the gym's income/);
});

test('the owner gives a manager who forgot theirs a new password; a manager has the button for reception only', async ({ page, room, enter }) => {
  const person = (userId: string, firstName: string, role: string) => ({ id: `line-${userId}`, userId, firstName, lastName: 'Ali', role, email: `${userId}@x.com`, phoneNumber: '01000000003' });
  await room.answers({
    [`GET ${GYM}/staff`]: [person('desk-1', 'Nada', 'Manager'), person('m2', 'Hany', 'Manager'), person('r1', 'Huda', 'Receptionist')],
    'POST /identity/users/m2/first-password': { userId: 'm2', email: 'm2@x.com', initialPassword: 'only-his' },
  });
  await enter('manager', '/staff');
  await expect(button(row(page, 'r1@x.com'), 'New password')).toBeVisible();
  await expect(button(page, 'New password')).toHaveCount(1);
  await enter('owner', '/staff');
  await button(row(page, 'm2@x.com'), 'New password').click();
  await button(dialog(page, 'New password for Hany Ali'), 'Make a password').click();
  for (const text of ['m2@x.com', 'only-his', 'staff app']) await expect(dialog(page, 'New password')).toContainText(text);
});

test('a receptionist is added with the least rights, and a used email keeps the form', async ({ page, room, enter }) => {
  await room.refuses(CREATE_STAFF, 'This email is already used', 409);
  await enter('owner', '/staff');
  await button(page, /Add Staff/).click();
  const window = dialog(page, 'Add Staff Member');
  await button(window, 'Add Staff').click();
  await expect(window).toContainText('First name is required.');
  for (const [label, value] of [['First Name', 'Huda'], ['Last Name', 'Samir'], ['Email', 'huda@x.com'], ['Phone', '01000000002']]) await field(window, label).fill(value);
  await field(window, 'Role').selectOption('receptionist');
  await button(window, 'Add Staff').click();
  await expect(window).toContainText('This email is already used');
  await room.answers({ [CREATE_STAFF]: { userId: 's9', initialPassword: 'first-pass' } });
  await button(window, 'Add Staff').click();
  await expect(window).toHaveCount(0);
  const login = dialog(page, 'Staff member added');
  for (const text of ['Huda Samir', 'huda@x.com', 'first-pass', 'Copy it or send it now.', 'the owner can make a new one']) await expect(login).toContainText(text);
  await button(login, 'Done').click();
  await expect(login).toHaveCount(0);
  expect(await room.bodySent(CREATE_STAFF)).toEqual({ firstName: 'Huda', lastName: 'Samir', email: 'huda@x.com', phone: '01000000002', staffSubRole: 'receptionist' });
});

test('settings open with the saved details and save the changed phone', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${GYM}`]: PROFILE, [`PUT ${GYM}`]: {} });
  await enter('owner', '/settings');
  const profile = box(page, 'Gym Profile');
  await expect(field(profile, 'Gym Name')).toHaveValue('Gold House');
  await expect(field(profile, 'Address')).toHaveValue('9 Nile St');
  await field(profile, 'Phone').fill('0229999999');
  await button(page, /Save Changes/).click();
  await expect(page.getByText('Settings saved successfully!')).toBeVisible();
  expect(await room.bodySent(`PUT ${GYM}`)).toMatchObject({
    name: 'Gold House', contact: { phone: '0229999999', email: 'info@x.com' }, address: { street: '9 Nile St', city: 'Cairo', state: 'Maadi', country: 'Egypt' },
  });
  expect(await room.calls(`PUT ${GYM}/branding`)).toEqual([]);
});

test('a gym without a name, or with a phone nobody can call, is not saved', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${GYM}`]: PROFILE });
  await enter('owner', '/settings');
  const profile = box(page, 'Gym Profile');
  await expect(field(profile, 'Gym Name')).toHaveValue('Gold House');
  await field(profile, 'Gym Name').fill(' ');
  await button(page, /Save Changes/).click();
  await expect(page.getByText('The gym needs a name.')).toBeVisible();
  await field(profile, 'Gym Name').fill('Gold House');
  await field(profile, 'Phone').fill('12');
  await button(page, /Save Changes/).click();
  await expect(page.getByText('The phone number is not valid. Write it like 01012345678.')).toBeVisible();
  expect(await room.calls(`PUT ${GYM}`)).toEqual([]);
});

test('opening hours and amenities are kept after "save"', async ({ page, room, enter }) => {
  const FRIDAY = { dayOfWeek: 'Friday', openTime: '14:00', closeTime: '23:00', isClosed: false };
  await room.answers({
    [`GET ${GYM}`]: { ...PROFILE, amenities: ['Pool'] }, [`PUT ${GYM}`]: {}, [`GET ${GYM}/operating-hours`]: [FRIDAY], [`PUT ${GYM}/operating-hours`]: {},
  });
  await enter('owner', '/settings');
  await expect(page.getByLabel('Friday opens')).toHaveValue('14:00');
  await page.getByLabel('Friday opens').fill('15:30');
  await button(page, 'Save Hours').click();
  await expect(page.getByText('Operating hours saved.')).toBeVisible();
  const { hours } = (await room.bodySent(`PUT ${GYM}/operating-hours`)) as { hours: object[] };
  expect(hours[5]).toEqual({ ...FRIDAY, openTime: '15:30' });

  await expect(page.getByLabel('Pool')).toBeChecked();
  await field(box(page, 'Gym Profile'), 'Phone').fill('0228888888');
  await page.getByLabel('Sauna').check();
  await button(page, 'Save Amenities').click();
  await expect(page.getByText('Amenities saved.')).toBeVisible();
  expect(await room.bodySent(`PUT ${GYM}`)).toEqual({ amenities: ['Pool', 'Sauna'] });
  await expect.poll(async () => (await room.calls(`GET ${GYM}`)).length, { message: 'the gym is loaded again' }).toBeGreaterThan(1);
  await expect(field(box(page, 'Gym Profile'), 'Phone')).toHaveValue('0228888888');
});

test('details that could not be loaded cannot be saved over with empty boxes', async ({ page, room, enter }) => {
  await room.refuses(`GET ${GYM}`, 'Down', 500);
  await enter('owner', '/settings');
  await expect(page.getByText(/Some information could not be loaded/)).toBeVisible();
  await expect(field(box(page, 'Gym Profile'), 'Gym Name')).toHaveValue('');
  await expect(button(page, /Save Changes/)).toBeDisabled();
  await expect(page.getByText(/click to upload/)).toHaveCount(0);
});

test('new colours keep the logo; a plan without colours says so', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${GYM}`]: PROFILE, [`PUT ${GYM}`]: {} });
  await room.refuses(`PUT ${GYM}/branding`, 'Colours need the Pro plan');
  await enter('owner', '/settings');
  await expect(field(box(page, 'Gym Profile'), 'Gym Name')).toHaveValue('Gold House');
  await page.locator('input[type=color]').first().fill('#00aa00');
  await button(page, /Save Changes/).click();
  await expect(page.getByText('Colours need the Pro plan')).toBeVisible();
  await expect(page.getByText('Settings saved successfully!')).toHaveCount(0);
  expect(await room.bodySent(`PUT ${GYM}/branding`)).toEqual({ primaryColor: '#00aa00', secondaryColor: '#222222', logoUrl: 'logo.png', coverPhotoUrl: null });
});

const SUBSCRIPTION = {
  id: 'sub1', gymId: 'gym-1', planCode: 'pro', planName: 'Pro', startedAt: '2026-12-01T00:00:00Z', expiresAt: '2027-12-01T00:00:00Z', isActive: true, isTrial: false,
  trialExpiresAt: null, paymentStatus: 'Overdue', lastPaymentAt: null, nextPaymentDue: '2026-12-20T00:00:00Z', overdueSince: '2026-12-21T00:00:00Z', gracePeriodEndsAt: null,
};

test('the owner sees the plan, its limits and what is included', async ({ page, room, enter }) => {
  await room.answers({ 'GET /billing/my-subscription': SUBSCRIPTION });
  await enter('owner', '/subscription');
  await expect(page.getByRole('heading', { name: 'Pro', exact: true })).toBeVisible();
  await expect(page.getByText('Overdue Since')).toBeVisible();
  await expect(card(page, 'Member Limit')).toContainText('500');
  await expect(card(page, 'Staff Limit')).toContainText('Unlimited');
  await expect(page.getByText('Bulk Data Import')).toBeVisible();
  await expect(page.getByText('1 feature enabled on this plan')).toBeVisible();
});

test('a gym with no plan is told to contact us', async ({ page, room, enter }) => {
  await room.answers({ 'GET /billing/my-subscription': null });
  await enter('owner', '/subscription');
  await expect(page.getByText(/No active subscription found for this gym/)).toBeVisible();
});

const JOB = { id: 'j1', gymId: 'gym-1', source: 'Excel', status: 'CompletedWithErrors', originalFileName: 'members.xlsx', fileSizeBytes: 20480, successCount: 48, failureCount: 2, hasErrorReport: true, createdAt: '2026-12-20T10:00:00Z' };

test('importing members from a sheet: the file is sent and past imports show what failed', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${GYM}/imports`]: [JOB], [`POST ${GYM}/imports`]: 'j2' });
  await enter('owner', '/data-import');
  await expect(page.getByText('48 OK · 2 failed')).toBeVisible();
  await expect(button(page, /errors\.csv/)).toBeVisible();
  await expect(button(page, /Upload & start import/)).toBeDisabled();
  await page.locator('input[type=file]').setInputFiles({ name: 'members.xlsx', mimeType: 'application/octet-stream', buffer: Buffer.from('sheet') });
  await field(page, 'Source').selectOption('Daftra');
  await button(page, /Upload & start import/).click();
  const body = String(await room.bodySent(`POST ${GYM}/imports`));
  expect(body).toContain('members.xlsx');
  expect(body).toContain('Daftra');
});

test('the import sheet and the list of failed rows are downloaded; one that fails says so', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${GYM}/imports`]: [JOB], 'GET /gyms/imports/template.xlsx': 'sheet' });
  await room.refuses(`GET ${GYM}/imports/j1/errors.csv`, 'The report is gone', 404);
  await enter('owner', '/data-import');
  const file = page.waitForEvent('download');
  await button(page, /Download Excel template/).click();
  expect((await file).suggestedFilename()).toBe('gymapp-import-template.xlsx');
  await button(page, /errors\.csv/).click();
  await expect(page.getByText('The file could not be downloaded. Try again in a moment.')).toBeVisible();
});

test('importing is locked when the plan does not include it', async ({ page, room, enter }) => {
  await room.answers({ 'GET /billing/plan-features': { features: [{ featureCode: 'data_import', isEnabled: false }] } });
  await enter('owner', '/data-import');
  await expect(page.getByText(/Not available on your current tier/)).toBeVisible();
  await expect(page.locator('input[type=file]')).toHaveCount(0);
});

test('analytics adds up the real revenue and shows the busy hours', async ({ page, room, enter }) => {
  await room.answers({
    'GET /billing/revenue': { totalRevenue: 10000, currency: 'EGP' },
    [`GET ${GYM}/analytics`]: { totalMembers: 212, checkInsToday: 37, totalClasses: 9 },
    [`GET ${GYM}/analytics/peak-hours`]: { buckets: [{ dayOfWeek: 6, hour: 19, count: 23 }] },
  });
  await enter('manager', '/analytics');
  await expect(page.getByText('Gold House performance insights')).toBeVisible();
  await expect(card(page, 'Active Members')).toContainText('212');
  await expect(card(page, 'Revenue')).toContainText('60,000');
  await expect(card(page, 'Daily Check-ins')).toContainText('37');
  await expect(page.getByText('7:00 PM')).toBeVisible();
  expect((await room.sent(`GET ${GYM}/analytics/peak-hours`)).query.tzOffsetMinutes).toBe('120');
});

test('leaderboards of members and coaches', async ({ page, room, enter }) => {
  await room.answers({
    'GET /gamification/leaderboards/Attendance': { entries: [{ position: 1, memberId: 'm1', memberName: 'Ali Hassan', memberPhotoUrl: null, score: 88, scoreLabel: null }] },
    'GET /gamification/testimonials/pending': [],
  });
  await enter('manager', '/gamification');
  await expect(row(page, 'Ali Hassan')).toContainText('88');
  await button(page, 'Coach Rankings').click();
  await expect(box(page, 'Omar Fathy')).toContainText('91');
  await expect(box(page, 'Omar Fathy')).toContainText('4.6');
});

test('a review is approved, or rejected after a question', async ({ page, room, enter }) => {
  await room.answers({
    'GET /gamification/leaderboards/Attendance': { entries: [] },
    'GET /gamification/testimonials/pending': [{ id: 'r1', trainerId: 't1', gymId: 'gym-1', commentText: 'Great coach', createdAt: '2026-12-20T10:00:00Z' }],
    'PUT /gamification/testimonials/r1/moderate': {},
  });
  await enter('manager', '/gamification');
  await button(page, 'Testimonials').click();
  await expect(reviewOn(page)).toBeVisible();
  await button(page, 'Approve').click();
  expect(await room.bodySent('PUT /gamification/testimonials/r1/moderate')).toEqual({ status: 'approved' });
  await button(page, 'Reject').click();
  await button(dialog(page, 'Reject Testimonial'), 'Reject').click();
  await expect.poll(() => room.bodySent('PUT /gamification/testimonials/r1/moderate')).toEqual({ status: 'rejected' });
});

test('a review that could not be approved says so and stays in the list', async ({ page, room, enter }) => {
  await room.answers({
    'GET /gamification/leaderboards/Attendance': { entries: [] },
    'GET /gamification/testimonials/pending': [{ id: 'r1', trainerId: 't1', gymId: 'gym-1', commentText: 'Great coach', createdAt: '2026-12-20T10:00:00Z' }],
  });
  await room.refuses('PUT /gamification/testimonials/r1/moderate', 'Already decided', 409);
  await enter('manager', '/gamification');
  await button(page, 'Testimonials').click();
  await button(page, 'Approve').click();
  await expect(page.getByText('Already decided')).toBeVisible();
  await expect(reviewOn(page)).toBeVisible();
});
