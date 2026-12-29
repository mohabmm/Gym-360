import { readFile } from 'node:fs/promises';
import type { Page } from '@playwright/test';
import type { Room } from '../support/room';
import { button, dialog, field, row } from '../support/page';
import { expect, test } from '../support/staff';
import { page as listPage } from '../support/pages';
import { ALI, GYM, MONA } from '../support/staff-data';

const CREATE = 'POST /identity/users/staff-create';
const LOOKUP = 'GET /identity/users/staff-lookup';
const LINK = 'POST /identity/users/staff-link-existing';

async function fillNewMember(page: Page, member: { 'First name': string; 'Last name': string; Phone: string; Email: string; 'National ID'?: string }) {
  await button(page, /Add Member/).click();
  for (const [label, value] of Object.entries(member)) await field(dialog(page, 'Add Member'), label).fill(value);
}
const add = (page: Page) => button(dialog(page, 'Add Member'), 'Add Member').click();

const ACTIVE_ELSEWHERE =
  'This person already has an active membership at another gym. Trainers, trainees and staff can belong to only one gym at a time (One-Gym rule) — offboard them from the other gym first.';

const SARA = { 'First name': 'Sara', 'Last name': 'Magdy Nabil', Phone: '01005556667', Email: 'sara@x.com' };

test('the list shows each member with phone and state', async ({ page, enter }) => {
  await enter('receptionist', '/members');
  await expect(row(page, 'Ali Hassan')).toContainText('01001234567');
  await expect(row(page, 'Ali Hassan')).toContainText('active');
  await expect(row(page, 'Mona Adel')).toContainText('frozen');
  await expect(page.getByText('2 members')).toBeVisible();
});

test('searching and filtering ask the server, from the first page', async ({ page, room, enter }) => {
  await enter('receptionist', '/members');
  await page.getByPlaceholder(/Search by name, phone/).fill('0100');
  await expect.poll(async () => (await room.calls(`GET ${GYM}/members`)).at(-1)?.query.search).toBe('0100');
  await page.locator('main select').first().selectOption('Frozen');
  await expect.poll(async () => (await room.calls(`GET ${GYM}/members`)).at(-1)?.query).toMatchObject({ page: '1', search: '0100', status: 'frozen' });
  await page.locator('main select').nth(1).selectOption('Womens');
  await expect.poll(async () => (await room.calls(`GET ${GYM}/members`)).at(-1)?.query).toMatchObject({ page: '1', status: 'frozen', section: 'Womens' });
});

test('each member shows the coach, the sessions left and what is still to pay, and the desk can list only who owes', async ({ page, enter }) => {
  await enter('receptionist', '/members');
  await expect(row(page, 'Ali Hassan')).toContainText(/Omar Fathy.*5.*1,000/);
  await page.getByLabel('Training', { exact: true }).selectOption('owes');
  await expect(row(page, 'Ali Hassan')).toBeVisible();
  await expect(row(page, 'Mona Adel')).toHaveCount(0);
  await expect(page.getByText('1 member', { exact: true })).toBeVisible();
});

test('coming back from a member finds the list as it was left', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${GYM}/members/m2`]: MONA, 'GET /billing/members/m2/payments': [], 'GET /training/plan-unlocks': { traineeId: 'm2', coaches: [] } });
  await enter('receptionist', '/members');
  await page.getByLabel('Status', { exact: true }).selectOption('frozen');
  await expect(page).toHaveURL(/status=frozen/);
  await row(page, 'Mona Adel').click();
  await expect(page).toHaveURL(/\/members\/m2$/);
  await page.goBack();
  await expect(page.getByLabel('Status', { exact: true })).toHaveValue('frozen');
});

test('"Export all" saves every member with the coach and the sessions, not only this page', async ({ page, enter }) => {
  await enter('receptionist', '/members');
  await expect(row(page, 'Ali Hassan')).toBeVisible();
  const [file] = await Promise.all([page.waitForEvent('download'), button(page, 'Export all').click()]);
  const saved = await readFile(await file.path(), 'utf8');
  for (const text of ['Ali Hassan', 'Omar Fathy', 'Mona Adel']) expect(saved).toContain(text);
});

test('somebody with one name is added with that name alone', async ({ page, room, enter }) => {
  await room.answers({ [CREATE]: { userId: 'm9', initialPassword: 'first-pass', memberNumber: '0043' } });
  await enter('receptionist', '/members');
  await fillNewMember(page, { ...SARA, 'First name': 'Zizo', 'Last name': '' });
  await add(page);
  await expect(page.getByText('Member Zizo added.')).toBeVisible();
  expect(await room.bodySent(CREATE)).toMatchObject({ firstName: 'Zizo', lastName: '' });
});

test('the desk is not offered the import page, which only the manager can open', async ({ page, enter }) => {
  await enter('receptionist', '/members');
  await expect(row(page, 'Ali Hassan')).toBeVisible();
  await expect(page.getByRole('link', { name: /Bulk Import/ })).toHaveCount(0);
  await expect(page.getByText('Never')).toHaveCount(0);
});

test('"Bulk Import" opens the real import page', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${GYM}/imports`]: [] });
  await enter('owner', '/members');
  await page.getByRole('link', { name: /Bulk Import/ }).click();
  await expect(page).toHaveURL(/\/data-import$/);
  await expect(button(page, /Upload & start import/)).toBeVisible();
});

test('a click on a member opens their page', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${GYM}/members/m1`]: ALI, 'GET /billing/members/m1/payments': [], 'GET /training/plan-unlocks': { traineeId: 'm1', coaches: [] } });
  await enter('receptionist', '/members');
  await row(page, 'Ali Hassan').click();
  await expect(page).toHaveURL(/\/members\/m1$/);
});

test('a new member is added with the first and last name as typed and the floor the desk picked', async ({ page, room, enter }) => {
  await room.answers({ [CREATE]: { userId: 'm9', initialPassword: 'first-pass', memberNumber: '0042' } });
  await enter('receptionist', '/members');
  await fillNewMember(page, { ...SARA, 'National ID': '29001011234567' });
  await field(dialog(page, 'Add Member'), 'Floor').selectOption('Womens');
  await add(page);
  await expect(page.getByText('Member Sara Magdy Nabil added.')).toBeVisible();
  await expect(dialog(page, 'Add Member')).toHaveCount(0);
  expect(await room.bodySent(CREATE)).toMatchObject({ firstName: 'Sara', lastName: 'Magdy Nabil', phone: SARA.Phone, email: 'sara@x.com', section: 'Womens', nationalId: '29001011234567' });
  // Their own password, said once: a click beside the window must not lose it.
  const login = dialog(page, 'Member added');
  await page.mouse.click(5, 5);
  for (const text of ['sara@x.com', 'first-pass', '0042', 'If it is lost, make a new one from their page']) await expect(login).toContainText(text);
  await expect(login.getByRole('link', { name: /Send on WhatsApp/ })).toHaveAttribute('href', /^https:\/\/wa\.me\/201005556667\?text=/);
  await button(login, 'Done').click();
  await expect(login).toHaveCount(0);
});

test('a new member with no email or a short national ID is not sent', async ({ page, room, enter }) => {
  await enter('receptionist', '/members');
  await fillNewMember(page, { ...SARA, Email: 'sara' });
  await add(page);
  await expect(dialog(page, 'Add Member')).toContainText('A valid email is required');
  await field(dialog(page, 'Add Member'), 'Email').fill('sara@x.com');
  await field(dialog(page, 'Add Member'), 'National ID').fill('123');
  await add(page);
  await expect(dialog(page, 'Add Member')).toContainText('National ID must be exactly 14 digits.');
  expect(await room.calls(CREATE)).toEqual([]);
});

const alreadyKnown = async (room: Room, isAlreadyMemberOfThisGym: boolean) => {
  await room.refuses(CREATE, 'Phone already registered', 409);
  // As the server answers a gym the person never belonged to: enough to ask "is this you?".
  await room.answers({ [LOOKUP]: { userId: 'u7', firstName: 'Sara', lastName: 'M.', email: 's***@x.com', phone: SARA.Phone, isAlreadyMemberOfThisGym } });
};

test('someone who used to train elsewhere is offered to be added, not made twice', async ({ page, room, enter }) => {
  await alreadyKnown(room, false);
  await room.answers({ [LINK]: { userId: 'u7', memberNumber: '0031', email: 'sara.old@x.com', firstName: 'Sara', lastName: 'Magdy' } });
  await enter('receptionist', '/members');
  await fillNewMember(page, SARA);
  await add(page);
  await expect(dialog(page, 'Add Member')).toContainText('Sara M. is already registered');
  await button(page, 'Add existing member').click();
  await expect(page.getByText('Sara Magdy added to your gym.')).toBeVisible();
  const login = dialog(page, 'Member added');
  for (const text of ['Sara Magdy', 'sara.old@x.com', '0031', 'Their current password.']) await expect(login).toContainText(text);
  const message = new URL((await login.getByRole('link', { name: /WhatsApp/ }).getAttribute('href'))!).searchParams.get('text');
  expect(message).toContain('sara.old@x.com');
  expect(message).not.toContain('***');
  expect((await room.sent(LOOKUP)).query).toEqual({ phone: SARA.Phone, email: SARA.Email });
  expect(await room.bodySent(LINK)).toEqual({ phone: SARA.Phone, email: SARA.Email, section: 'Mens' });
});

test('someone still active in another gym cannot be added, and the desk reads why', async ({ page, room, enter }) => {
  await alreadyKnown(room, false);
  await room.refuses(LINK, ACTIVE_ELSEWHERE, 409, 'User.AlreadyActiveInAnotherGym');
  await enter('receptionist', '/members');
  await fillNewMember(page, SARA);
  await add(page);
  await button(page, 'Add existing member').click();
  await expect(dialog(page, 'Add Member')).toContainText(ACTIVE_ELSEWHERE);
  await expect(page.getByText('Sara Magdy added to your gym.')).toHaveCount(0);
});

test('someone already in this gym cannot be added again', async ({ page, room, enter }) => {
  await alreadyKnown(room, true);
  await enter('receptionist', '/members');
  await fillNewMember(page, SARA);
  await add(page);
  const window = dialog(page, 'Add Member');
  await expect(window).toContainText('This person is already a member of your gym.');
  await expect(button(page, 'Add existing member')).toHaveCount(0);
  await expect(window.getByRole('link', { name: 'Open their page' })).toHaveAttribute('href', '/members/u7');
});

test('added, but the answer was lost: the second press finds the member and gives them a password', async ({ page, room, enter }) => {
  await alreadyKnown(room, true);
  await room.answers({ 'POST /identity/users/u7/first-password': { userId: 'u7', email: 'sara@x.com', initialPassword: 'only-hers' } });
  await enter('receptionist', '/members');
  await fillNewMember(page, SARA);
  await add(page);
  await button(dialog(page, 'Add Member'), 'New password').click();
  await button(dialog(page, 'New password for Sara M.'), 'Make a password').click();
  for (const text of ['sara@x.com', 'only-hers']) await expect(dialog(page, 'New password')).toContainText(text);
});

test('who deleted their account stays while sessions are left: marked, nothing to sell, and the rest can be settled', async ({ page, room, enter }) => {
  const gone = { ...ALI, status: 'Deleted' };
  await room.answers({
    [`GET ${GYM}/members`]: listPage([gone, MONA]), [`GET ${GYM}/members/m1`]: gone, 'GET /billing/members/m1/payments': [],
    'GET /training/plan-unlocks': { traineeId: 'm1', coaches: [] }, 'GET /scheduling/sessions': { items: [] },
  });
  await enter('manager', '/members');
  await expect(row(page, 'Ali Hassan')).toContainText('Account deleted');
  await row(page, 'Ali Hassan').click();
  await expect(page.getByRole('status').filter({ hasText: 'Account deleted' })).toBeVisible();
  await expect(button(page, /Sell sessions/)).toHaveCount(0);
  await button(page, 'Sessions').click();
  await button(page, 'Wrong sale? Cancel or correct').click();
  await button(dialog(page, 'What was wrong with this sale?'), /The package itself/).click();
  await expect(dialog(page, 'Cancel the rest of the package?')).toContainText('5 sessions will be cancelled');
});

test("the server's reason for refusing a member is shown in the form", async ({ page, room, enter }) => {
  await room.refuses(CREATE, 'Your plan allows 500 members');
  await enter('receptionist', '/members');
  await fillNewMember(page, SARA);
  await add(page);
  await expect(dialog(page, 'Add Member')).toContainText('Your plan allows 500 members');
});
