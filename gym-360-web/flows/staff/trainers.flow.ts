import { box, button, card, dialog, field } from '../support/page';
import { expect, test } from '../support/staff';
import { page as listPage } from '../support/pages';
import { GYM, OMAR } from '../support/staff-data';

const CREATE = 'POST /identity/users/staff-create-trainer';
const T1 = `${GYM}/trainers/t1`;

/** A badge writes the state small and draws its first letter as a capital: read what is drawn. */
const AS_DRAWN = { useInnerText: true };

test('coaches of the gym are shown; new ones wait for a decision', async ({ page, enter }) => {
  await enter('manager', '/trainers');
  await expect(page.getByText('2 trainers at Gold House')).toBeVisible();
  await expect(page.locator('a[href="/trainers/t1"]')).toContainText('Omar Fathy');
  await expect(page.getByRole('heading', { name: 'Pending Approval (1)' })).toBeVisible();
});

test('approving a coach tells the server and moves them to the active ones', async ({ page, room, enter }) => {
  await room.answers({ [`POST ${GYM}/trainers/t2/approve`]: {} });
  await enter('manager', '/trainers');
  await button(page, 'Approve').click();
  await expect(page.getByText('Karim Sami approved.')).toBeVisible();
  await expect(page.locator('a[href="/trainers/t2"]')).toBeVisible();
  await room.sent(`POST ${GYM}/trainers/t2/approve`);
});

test("a refused approval shows the server's reason and puts the coach back in the waiting list", async ({ page, room, enter }) => {
  await room.refuses(`POST ${GYM}/trainers/t2/approve`, 'The trainer request has already been rejected.', 400, 'Gyms.TrainerAlreadyRejected');
  await enter('manager', '/trainers');
  await button(page, 'Approve').click();
  await expect(page.getByText('The trainer request has already been rejected.')).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Pending Approval (1)' })).toBeVisible();
});

test('rejecting a coach asks first', async ({ page, room, enter }) => {
  await room.answers({ [`POST ${GYM}/trainers/t2/reject`]: {} });
  await enter('manager', '/trainers');
  await button(page, 'Reject').click();
  await expect(dialog(page, 'Reject Trainer')).toContainText('Reject Karim Sami?');
  await button(dialog(page, 'Reject Trainer'), 'Reject').click();
  await expect(page.getByText('Karim Sami rejected.')).toBeVisible();
  expect(await room.bodySent(`POST ${GYM}/trainers/t2/reject`)).toEqual({ reason: 'Rejected by manager' });
});

test('a coach the server would not reject goes back to the waiting list, with the reason', async ({ page, room, enter }) => {
  await room.refuses(`POST ${GYM}/trainers/t2/reject`, 'The trainer request has already been approved.');
  await enter('manager', '/trainers');
  await button(page, 'Reject').click();
  await button(dialog(page, 'Reject Trainer'), 'Reject').click();
  await expect(page.getByText('The trainer request has already been approved.')).toBeVisible();
  await expect(page.getByRole('heading', { name: 'Pending Approval (1)' })).toBeVisible();
});

test('a new coach needs a name, a phone and an email; a refusal keeps what was typed', async ({ page, room, enter }) => {
  await room.refuses(CREATE, 'This phone belongs to another coach.');
  await enter('manager', '/trainers');
  await button(page, /Add Trainer/).click();
  const window = dialog(page, 'Add Trainer');
  const add = button(window, 'Add Trainer');
  for (const [label, value, missing] of [
    ['First name', 'Hany', 'Name is required.'], ['Phone', '01000000001', 'Phone is required.'], ['Email', 'hany@x.com', 'A valid email is required'],
  ]) {
    await add.click();
    await expect(window).toContainText(missing);
    await field(window, label).fill(value);
  }
  expect(await room.calls(CREATE)).toEqual([]);
  await add.click();
  await expect(window).toContainText('This phone belongs to another coach.');
  await expect(field(window, 'First name')).toHaveValue('Hany');
  expect(await room.calls(`POST ${GYM}/trainers`)).toEqual([]);
});

test('a coach is added in two steps: an account, then a place in this gym', async ({ page, room, enter }) => {
  await room.answers({ [CREATE]: { userId: 'u5', initialPassword: 'first-pass' }, [`POST ${GYM}/trainers`]: {} });
  await enter('receptionist', '/trainers');
  await button(page, /Add Trainer/).click();
  const window = dialog(page, 'Add Trainer');
  // Only what the server keeps is asked for.
  await expect(window.locator('input')).toHaveCount(4);
  for (const [label, value] of [['First name', 'Hany'], ['Last name', 'Salah'], ['Email', 'hany@x.com'], ['Phone', '01000000001']]) await field(window, label).fill(value);
  await button(window, 'Add Trainer').click();
  await expect(page.getByText('Hany Salah added.')).toBeVisible();
  const login = dialog(page, 'Trainer added');
  for (const text of ['hany@x.com', 'first-pass', 'If it is lost, make a new one from their page']) await expect(login).toContainText(text);
  await expect(login.getByRole('link', { name: /Send on WhatsApp/ })).toHaveAttribute('href', /^https:\/\/wa\.me\/201000000001\?text=/);
  expect(await room.bodySent(CREATE)).toMatchObject({ firstName: 'Hany', lastName: 'Salah', email: 'hany@x.com', phone: '01000000001' });
  expect(await room.bodySent(`POST ${GYM}/trainers`)).toEqual({ trainerId: 'u5' });
});

test("the gym's list refuses a new coach: the desk still gets their password, and the reason", async ({ page, room, enter }) => {
  await room.answers({ [CREATE]: { userId: 'u5', initialPassword: 'first-pass' } });
  await room.refuses(`POST ${GYM}/trainers`, 'Please try again.', 409, 'Gyms.ChangedMeanwhile.Conflict');
  await enter('receptionist', '/trainers');
  await button(page, /Add Trainer/).click();
  const window = dialog(page, 'Add Trainer');
  for (const [label, value] of [['First name', 'Hany'], ['Last name', 'Salah'], ['Email', 'hany@x.com'], ['Phone', '01000000001']]) await field(window, label).fill(value);
  await button(window, 'Add Trainer').click();
  await expect(dialog(page, 'Trainer added')).toContainText('first-pass');
  await expect(page.getByText('Please try again.')).toBeVisible();
});

test('the desk sees coaches but cannot approve them or open their pages', async ({ page, enter }) => {
  await enter('receptionist', '/trainers');
  await expect(page.getByRole('heading', { name: 'Omar Fathy' })).toBeVisible();
  await expect(page.locator('a[href="/trainers/t1"]')).toHaveCount(0);
  await expect(button(page, 'Approve')).toHaveCount(0);
});

test('the desk, with no coach page to open, gives a coach who lost it a new password from their card', async ({ page, room, enter }) => {
  await room.answers({ 'POST /identity/users/t1/first-password': { userId: 't1', email: 'omar@x.com', initialPassword: 'new-pass' } });
  await enter('receptionist', '/trainers');
  await button(page, 'New password').click();
  await button(dialog(page, 'New password for Omar Fathy'), 'Make a password').click();
  await expect(page.getByText('new-pass', { exact: true })).toBeVisible();
});

test.describe('the page of one coach', () => {
  test.beforeEach(({ room }) =>
    room.answers({
      [`GET ${T1}`]: OMAR,
      [`GET ${T1}/rate`]: { ratePerSession: 150, effectiveFrom: '2026-12-01T00:00:00Z' },
      'GET /billing/trainers/t1/earnings': { totalSessions: 14, totalEarningsEgp: 2100, records: [{ sessionId: 'abcdefgh-1', earnedAt: '2026-12-10T10:00:00Z', rateApplied: 150 }] },
    }).then(() => undefined));

  test('what the coach earned this month, from the first of the month', async ({ page, room, enter }) => {
    await enter('owner', '/trainers/t1');
    await expect(card(page, 'Session Rate')).toContainText('150');
    await button(page, 'Earnings').click();
    await expect(box(page, 'Earnings This Month')).toContainText('2,100');
    await expect(box(page, 'Earnings This Month')).toContainText('14');
    expect((await room.sent('GET /billing/trainers/t1/earnings')).query.from).toMatch(/-01/);
  });

  test('changing the rate per session; more than 10,000 is stopped', async ({ page, room, enter }) => {
    await room.answers({ [`PUT ${T1}/rate`]: {} });
    await enter('owner', '/trainers/t1');
    await button(page, 'Earnings').click();
    await button(page, /Edit Rate/).click();
    const window = dialog(page, 'Edit Session Rate');
    await window.getByRole('spinbutton').fill('15000');
    await expect(window).toContainText('Rate must be between 0 and 10,000 EGP.');
    await expect(button(window, 'Save Rate')).toBeDisabled();
    await window.getByRole('spinbutton').fill('200');
    await button(window, 'Save Rate').click();
    await expect(window).toHaveCount(0);
    expect(await room.bodySent(`PUT ${T1}/rate`)).toMatchObject({ ratePerSession: 200 });
  });

  test('editing the profile saves the skills as a list; a refusal keeps the form', async ({ page, room, enter }) => {
    await room.refuses(`PUT ${T1}/profile`, 'Bio is too long');
    await enter('manager', '/trainers/t1');
    await button(page, /Edit Profile/).click();
    const window = dialog(page, 'Edit Trainer Profile');
    await field(window, 'Specializations').fill('Strength, Boxing ,');
    await button(window, 'Save Changes').click();
    await expect(page.getByText('Bio is too long')).toBeVisible();
    await expect(window).toBeVisible();
    expect(await room.bodySent(`PUT ${T1}/profile`)).toEqual({ bio: 'Ten years', specializations: ['Strength', 'Boxing'] });
  });

  test('skills typed on an Arabic keyboard, with its own comma, are separate skills too', async ({ page, room, enter }) => {
    await room.answers({ [`PUT ${T1}/profile`]: {} });
    await enter('manager', '/trainers/t1');
    await button(page, /Edit Profile/).click();
    const window = dialog(page, 'Edit Trainer Profile');
    await field(window, 'Specializations').fill('قوة، لياقة');
    await field(window, 'Bio').fill('Twelve years');
    await button(window, 'Save Changes').click();
    await expect(page.getByText('Profile saved.')).toBeVisible();
    await expect(window).toHaveCount(0);
    expect(await room.bodySent(`PUT ${T1}/profile`)).toEqual({ bio: 'Twelve years', specializations: ['قوة', 'لياقة'] });
  });

  test('his clients and his sessions', async ({ page, room, enter }) => {
    await room.answers({
      [`GET ${T1}/clients`]: [{ memberId: 'm1', firstName: 'Ali', lastName: 'Hassan', memberNumber: '101', phoneNumber: '010', joinedAt: '2026-12-01T10:00:00Z' }],
      'GET /scheduling/sessions': listPage([{ id: 's1', memberId: 'm1', scheduledAt: '2026-12-20T16:00:00Z', status: 'Completed', sessionType: 'PersonalTraining' }]),
    });
    await enter('manager', '/trainers/t1');
    await button(page, 'Members').click();
    await expect(page.locator('main a[href="/members/m1"]')).toContainText('#101 · 010');
    await button(page, 'Sessions').click();
    await expect(page.getByText('completed', { exact: true })).toHaveText('Completed', AS_DRAWN);
    await expect(page.getByText('Ali Hassan · Private session')).toBeVisible();
    expect((await room.sent('GET /scheduling/sessions')).query).toMatchObject({ gymId: 'gym-1', trainerId: 't1' });
  });
});

test('what members said about a coach is shown, the newest first', async ({ page, room, enter }) => {
  const said = (id: string, clientId: string, stars: number, createdAt: string) => ({ id, trainerId: 't1', clientId, sessionId: 's1', stars, comment: `Words of ${id}`, createdAt });
  await room.answers({
    [`GET ${T1}`]: OMAR, [`GET ${T1}/rate`]: { ratePerSession: 150, effectiveFrom: '2026-12-01T00:00:00Z' },
    'GET /gamification/trainers/t1/ratings': [said('r1', 'm1', 2, '2026-12-01T10:00:00Z'), said('r2', 'gone', 5, '2026-12-20T10:00:00Z')],
  });
  await enter('manager', '/trainers/t1');
  await button(page, 'Ratings').click();
  const ratings = box(page, 'Client Ratings');
  await expect(ratings).toContainText(/A former member[\s\S]*5\/5[\s\S]*Words of r2[\s\S]*Ali Hassan[\s\S]*2\/5[\s\S]*Words of r1/);
  await expect(page.getByText('No ratings submitted yet.')).toHaveCount(0);
});

test('a coach who does not exist says so', async ({ page, room, enter }) => {
  await room.refuses(`GET ${GYM}/trainers/zz`, 'The trainer was not found in this gym.', 404, 'Gyms.TrainerNotFound');
  await room.refuses(`GET ${GYM}/trainers/zz/rate`, 'No rate has been configured for this trainer at this gym.', 404, 'Gyms.TrainerRateNotFound');
  await enter('manager', '/trainers/zz');
  await expect(page.getByRole('heading', { name: 'Trainer not found' })).toBeVisible();
});
