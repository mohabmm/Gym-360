import { answerBox, button, card, dialog, field, row } from '../support/page';
import { page as listPage } from '../support/pages';
import { PLAN_SETTINGS as SETTINGS, SUMMARY, TEMPLATES, week } from '../support/plan-data';
import { expect, test } from '../support/staff';

const LEAD = {
  id: 'l1', memberId: 'm1', memberName: 'Ali Hassan', memberPhone: '01001234567', trainerId: 't1', trainerName: 'Omar Fathy', source: 'TrialRecap',
  recommendedSessions: 12, requestedSessions: 24, requestedPackageName: 'Summer', state: 'pending', createdAt: '2026-12-20T10:00:00Z',
};
const REVIEW = { id: 's1', memberId: 'm1', trainerId: 't1', scheduledAt: '2026-12-20T16:00:00Z', memberConfirmation: 'Disputed' };
const AWARD = {
  awardId: 'w1', traineeId: 'm1', traineeName: 'Ali Hassan', trainerName: 'Omar Fathy', count: 8, target: 8, reachedAt: '2026-12-20T10:00:00Z',
  rewardTextAr: 'حصة هدية', rewardTextEn: 'A free session', deliveredAt: null, deliveredByName: null,
};

test('interested members: what they want, and one tap to call or WhatsApp', async ({ page, room, enter }) => {
  await room.answers({ 'GET /billing/package-interest': [LEAD], 'POST /billing/package-interest/l1/dismiss': {} });
  await enter('receptionist', '/pt/interests');
  await expect(row(page, 'Ali Hassan')).toContainText('After trial · Wants 24 sessions (Summer)');
  await expect(page.getByRole('link', { name: 'Call', exact: true })).toHaveAttribute('href', 'tel:01001234567');
  await expect(page.getByRole('link', { name: 'WhatsApp' })).toHaveAttribute('href', /201001234567/);
  await expect(page.getByRole('link', { name: 'Sell', exact: true })).toHaveAttribute('href', /memberId=/);
  answerBox(page);
  await button(page, 'Close lead').click();
  await expect(page.getByText('Lead closed.')).toBeVisible();
  await room.sent('POST /billing/package-interest/l1/dismiss');
});

test('the same list in Arabic', async ({ page, room, enter }) => {
  await room.answers({ 'GET /billing/package-interest': [LEAD] });
  await enter('receptionist', '/pt/interests', { lang: 'ar' });
  await expect(page.getByRole('heading', { level: 1, name: 'مهتمون بالباقات' })).toBeVisible();
  await expect(row(page, 'Ali Hassan')).toContainText('عايز 24 حصة (Summer)');
});

test('a list that cannot be loaded says so instead of looking empty', async ({ page, room, enter }) => {
  await room.refuses('GET /billing/package-interest', 'Down', 500);
  await enter('receptionist', '/pt/interests');
  await expect(page.getByText('Could not load this right now. Try again in a moment.')).toBeVisible();
  await expect(page.getByText(/No new requests/)).toHaveCount(0);
});

test('a session the member denies is reversed after a question, back to the package', async ({ page, room, enter }) => {
  await room.answers({ 'GET /scheduling/sessions/review': [REVIEW], 'POST /scheduling/sessions/s1/reverse': {} });
  await enter('receptionist', '/pt/review');
  await expect(row(page, 'Ali Hassan')).toContainText('Omar Fathy');
  await button(page, 'Reverse').click();
  await button(dialog(page, 'Reverse this session?'), 'Reverse').click();
  await expect(page.getByText('Session reversed and returned to the package.')).toBeVisible();
  await room.sent('POST /scheduling/sessions/s1/reverse');
});

test('a session that could not be reversed says why and stays in the list', async ({ page, room, enter }) => {
  await room.answers({ 'GET /scheduling/sessions/review': [REVIEW] });
  await room.refuses('POST /scheduling/sessions/s1/reverse', 'This session was already reversed.');
  await enter('receptionist', '/pt/review');
  await button(page, 'Reverse').click();
  await button(dialog(page, 'Reverse this session?'), 'Reverse').click();
  await expect(page.getByText('This session was already reversed.')).toBeVisible();
  await expect(page.getByText('Session reversed and returned to the package.')).toHaveCount(0);
  await expect(row(page, 'Ali Hassan')).toBeVisible();
});

test('finished trials show whether there is still time to convert', async ({ page, room, enter }) => {
  const trial = { packageId: 'p1', memberId: 'm1', memberName: 'Ali Hassan', trainerName: 'Omar Fathy', finishedAt: '2026-12-20T10:00:00Z', daysSinceFinished: 6, conversionWindowClosed: false };
  await room.answers({ 'GET /billing/trials/not-converted': [trial, { ...trial, packageId: 'p2', memberName: 'Mona Adel', daysSinceFinished: 20, conversionWindowClosed: true }] });
  await enter('receptionist', '/pt/trials');
  await expect(row(page, 'Ali Hassan')).toContainText('6 days ago');
  await expect(row(page, 'Ali Hassan')).toContainText('Within 14 days');
  await expect(row(page, 'Mona Adel')).toContainText('Past 14-day window');
});

test('the training dashboard: packages sold per coach, for the days the owner picks', async ({ page, room, enter }) => {
  const omar = { trainerId: 't1', trainerName: 'Omar Fathy', trialsFinished: 4, trialsConverted: 3, conversionRate: 75, renewals: 2, newPaidPackages: 3, sessionsLogged: 41 };
  const { trainerId, trainerName, ...totals } = omar;
  await room.answers({ 'GET /billing/pt-dashboard': { totals, coaches: [{ trainerId, trainerName, ...totals }] } });
  await enter('owner', '/pt/dashboard');
  await expect(card(page, 'Packages sold (Renewals: 2)')).toContainText('5');
  await expect(card(page, 'Trial conversion')).toContainText('75%');
  await expect(row(page, 'Omar Fathy').getByRole('cell')).toHaveText(['Omar Fathy', '5', '3', '2', '4', '3', '75%', '41']);
  await expect(card(page, 'Members with an active plan')).toContainText('7');
  await button(page, 'Last 90 days').click();
  await expect.poll(async () => {
    const { query } = await room.sent('GET /billing/pt-dashboard');
    return Math.round((Date.parse(query.to) - Date.parse(query.from)) / 86_400_000);
  }).toBe(90);
});

test('a first-month reward is ticked once it is handed over', async ({ page, room, enter }) => {
  const TICK = 'PUT /training/challenge/awards/w1/delivered';
  await room.answers({ 'GET /training/challenge/awards': [AWARD], [TICK]: { ...AWARD, deliveredAt: '2026-12-26T10:00:00Z' } });
  await enter('manager', '/pt/challenge');
  await expect(row(page, 'Ali Hassan')).toContainText('8 / 8');
  await expect(row(page, 'Ali Hassan')).toContainText('A free session');
  await row(page, 'Ali Hassan').getByRole('checkbox').click();
  expect(await room.bodySent(TICK)).toEqual({ delivered: true });
  await page.getByRole('tab', { name: 'Delivered' }).click();
  await expect.poll(async () => (await room.sent('GET /training/challenge/awards')).query.delivered).toBe('true');
});

test('plan templates are listed; copying and archiving work on the right one', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${TEMPLATES}`]: [SUMMARY, { ...SUMMARY, id: 'c1', scope: 'Coach', name: 'Private' }], 'GET /training/plan-settings': SETTINGS, [`POST ${TEMPLATES}/g1/duplicate`]: {}, [`DELETE ${TEMPLATES}/g1`]: {} });
  await enter('manager', '/pt/plan-templates');
  await expect(row(page, 'Beginner')).toContainText('1 day a week · 2 weeks');
  await expect(row(page, 'Private')).toHaveCount(0);
  await button(page, 'Duplicate').click();
  expect(await room.bodySent(`POST ${TEMPLATES}/g1/duplicate`)).toEqual({ asGymTemplate: true, name: 'Beginner (copy)' });
  const asked = answerBox(page);
  await button(page, 'Archive').click();
  await room.sent(`DELETE ${TEMPLATES}/g1`);
  expect(asked[0]).toContain('Plans already given stay as they are');
});

const WITH_CUSTOM_EXERCISES = { 'GET /billing/plan-features': { features: [{ featureCode: 'custom_exercise_library', isEnabled: true }] } };

test('a custom exercise is saved in the gym, next to the shared library', async ({ page, room, enter }) => {
  const SQUAT = { id: 'e1', name: 'Squat', nameAr: 'سكوات', muscleGroups: ['Legs'], equipment: 'Barbell', category: 'Strength', scope: 'Global' };
  await room.answers({ 'GET /training/exercises': listPage([SQUAT]), 'POST /training/exercises': 'e2', ...WITH_CUSTOM_EXERCISES });
  await enter('manager', '/exercises');
  await expect(row(page, 'Squat')).toContainText('Barbell');
  await button(page, /Add Custom Exercise/).click();
  const window = dialog(page, 'Add Custom Exercise');
  await field(window, 'Name (English)').fill('Sled push');
  await field(window, 'Muscle Group').selectOption('Legs');
  await room.answers({ 'GET /training/exercises': listPage([SQUAT, { ...SQUAT, id: 'e2', name: 'Sled push', scope: 'GymSpecific' }]) });
  await button(window, 'Add Exercise').click();
  await expect(row(page, 'Sled push')).toContainText('Custom');
  expect(await room.bodySent('POST /training/exercises')).toMatchObject({ name: 'Sled push', muscleGroups: ['Legs'], equipment: 'Barbell', scope: 'GymSpecific', gymId: 'gym-1' });
});

test('how many days without training before a coach follows up', async ({ page, room, enter }) => {
  await room.answers({ [`GET ${TEMPLATES}`]: [], 'GET /training/plan-settings': SETTINGS, 'PUT /training/plan-settings': { ...SETTINGS, inactiveDays: 7 } });
  await enter('owner', '/pt/plan-templates');
  const days = page.getByLabel('A member needs a nudge after');
  await days.fill('60');
  await expect(button(page, 'Save')).toBeDisabled();
  await days.fill('7');
  await button(page, 'Save').click();
  await expect(page.getByText('Saved', { exact: true })).toBeVisible();
  expect(await room.bodySent('PUT /training/plan-settings')).toEqual({ inactiveDays: 7 });
});

test('weeks that differ only in rest time are kept apart when a template is saved', async ({ page, room, enter }) => {
  await room.answers({
    [`GET ${TEMPLATES}/g1`]: { summary: SUMMARY, document: { schemaVersion: 1, weeks: [week(1, 60), week(2, 120)] } },
    [`PUT ${TEMPLATES}/g1`]: {}, [`GET ${TEMPLATES}`]: [SUMMARY], 'GET /training/plan-settings': SETTINGS,
  });
  await enter('manager', '/pt/plan-templates/g1');
  await expect(page.getByLabel('Same days every week')).not.toBeChecked();
  await page.getByLabel('Template name').fill('Beginner 2');
  await button(page, 'Save template').click();
  await expect(page).toHaveURL(/\/pt\/plan-templates$/);
  const { name, document } = (await room.bodySent(`PUT ${TEMPLATES}/g1`)) as { name: string; document: { weeks: { days: { exercises: { restSeconds: number }[] }[] }[] } };
  expect(name).toBe('Beginner 2');
  expect(document.weeks.map((w) => w.days[0].exercises[0].restSeconds)).toEqual([60, 120]);
});

test('a template with an empty day is not saved', async ({ page, room, enter }) => {
  await enter('manager', '/pt/plan-templates/new');
  await page.getByLabel('Template name').fill('Empty');
  await button(page, 'Save template').click();
  await expect(page.getByText(/every day a name and at least one exercise/)).toBeVisible();
  expect(await room.calls(`POST ${TEMPLATES}`)).toEqual([]);
});
