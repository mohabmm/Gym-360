import type { Locator, Page } from '@playwright/test';
import { answerBox, button } from '../support/page';
import { PLAN_SETTINGS, SUMMARY, TEMPLATES, week } from '../support/plan-data';
import { expect, test } from '../support/staff';

interface SavedExercise {
  name: string;
  exerciseId?: string | null;
  sets: number;
  reps: string | null;
  seconds?: number | null;
  restSeconds?: number | null;
  videoUrl?: string | null;
}
interface SavedPlan {
  goal: string;
  goalText: string | null;
  repeatWeekOneForWeeks: number | null;
  document: { weeks: { days: { title: string; exercises: SavedExercise[] }[] }[] };
}

const NEW = `POST ${TEMPLATES}`;
const saved = async (page: Page, sent: () => Promise<unknown>) => {
  await button(page, 'Save template').click();
  await expect(page).toHaveURL(/\/pt\/plan-templates$/);
  return (await sent()) as SavedPlan;
};

/** Empties the box and types, key by key, as a person does. */
async function retype(box: Locator, text: string) {
  await box.click();
  await box.press('End');
  for (let i = (await box.inputValue()).length; i > 0; i--) await box.press('Backspace');
  await box.pressSequentially(text);
}

const search = (page: Page) => page.getByPlaceholder('Search the library (Arabic or English)');
const list = { [`GET ${TEMPLATES}`]: [SUMMARY], 'GET /training/plan-settings': PLAN_SETTINGS };

test('a manager builds a template: an exercise from the library, one in his own words, and a second day', async ({ page, room, enter }) => {
  await room.answers({ ...list, [NEW]: {}, 'GET /training/plan-exercises': { items: [{ id: 'e1', name: 'Back Squat', nameAr: 'سكوات', demoMediaUrl: 'https://v.eg/squat' }] } });
  await enter('manager', '/pt/plan-templates/new');
  await page.getByLabel('Template name').fill('Climbers');
  await page.getByLabel('Goal').selectOption('Other');
  await page.getByLabel('Describe the goal').fill('Climb better');
  await page.getByPlaceholder('Day name', { exact: true }).fill('Legs');
  await button(page, '+ Add exercise').click();
  await search(page).fill('squ');
  await button(page, 'Back Squat').click();
  await expect(search(page)).toHaveValue('Back Squat');
  await retype(page.getByLabel('Sets'), '4');
  await button(page, '+ Add exercise').click();
  await search(page).last().fill('Farmer walk');
  await search(page).last().press('Tab');
  await page.getByLabel('Timed').last().check();
  await retype(page.getByLabel('Seconds'), '45');
  await button(page, 'Move up').last().click();
  await button(page, 'Duplicate day').click();
  await page.getByPlaceholder('Day name', { exact: true }).last().fill('Legs again');
  await button(page, 'Remove').last().click();
  await retype(page.getByLabel('Weeks'), '6');
  await page.getByLabel('Template name').click();
  await expect(page.getByText('12 workouts')).toBeVisible();

  const plan = await saved(page, () => room.bodySent(NEW).then((body) => (body as { content: unknown }).content));
  expect(plan).toMatchObject({ goal: 'Other', goalText: 'Climb better', repeatWeekOneForWeeks: 6 });
  const [legs, again] = plan.document.weeks[0].days;
  expect(legs.exercises).toMatchObject([
    { name: 'Farmer walk', exerciseId: null, sets: 3, seconds: 45, reps: null, restSeconds: 60 },
    { name: 'Back Squat', exerciseId: 'e1', sets: 4, reps: '10', videoUrl: 'https://v.eg/squat' },
  ]);
  expect([again.title, again.exercises.map((e) => e.name)]).toEqual(['Legs again', ['Farmer walk']]);
});

const withWeeks = (rests: number[]) => ({
  ...list, [`PUT ${TEMPLATES}/g1`]: {},
  [`GET ${TEMPLATES}/g1`]: { summary: SUMMARY, document: { schemaVersion: 1, weeks: rests.map((rest, i) => week(i + 1, rest)) } },
});
const restsOf = (plan: SavedPlan) => plan.document.weeks.map((w) => w.days[0].exercises[0].restSeconds);

test('typing a new number of weeks keeps the weeks already written, and adds one like the last', async ({ page, room, enter }) => {
  await room.answers(withWeeks([60, 90, 120]));
  await enter('manager', '/pt/plan-templates/g1');
  await retype(page.getByLabel('Weeks', { exact: true }), '4');
  await page.getByLabel('Template name').click();
  await button(page, 'Week 4').click();
  await expect(page.getByLabel('Rest (s)')).toHaveValue('120');
  await retype(page.getByLabel('Rest (s)'), '150');
  expect(restsOf(await saved(page, () => room.bodySent(`PUT ${TEMPLATES}/g1`)))).toEqual([60, 90, 120, 150]);
});

test('"copy week 1 to all weeks" makes every week the same; an emptied rest is no rest', async ({ page, room, enter }) => {
  await room.answers(withWeeks([60, 90]));
  await enter('manager', '/pt/plan-templates/g1');
  await button(page, 'Copy week 1 to all weeks').click();
  await expect(page.getByLabel('Same days every week')).toBeChecked();
  await retype(page.getByLabel('Rest (s)'), '');
  const plan = await saved(page, () => room.bodySent(`PUT ${TEMPLATES}/g1`));
  expect(plan.repeatWeekOneForWeeks).toBe(2);
  expect(restsOf(plan)).toEqual([null]);
});

test('a template changed by someone else opens as it is now, not as this browser remembers it', async ({ page, room, enter }) => {
  await room.answers(withWeeks([60]));
  await enter('manager', '/pt/plan-templates/g1');
  await expect(page.getByLabel('Rest (s)')).toHaveValue('60');
  await page.getByRole('link', { name: 'Back to templates' }).click();
  await room.answers(withWeeks([45]));
  await page.getByRole('link', { name: 'Edit' }).click();
  await expect(page.getByLabel('Rest (s)')).toHaveValue('45');
});

test("a template that could not be saved says the server's reason and keeps everything on screen", async ({ page, room, enter }) => {
  await room.answers(withWeeks([60]));
  await room.refuses(`PUT ${TEMPLATES}/g1`, 'Bad day', 400);
  await enter('manager', '/pt/plan-templates/g1');
  await page.getByLabel('Rest (s)').fill('75');
  await button(page, 'Save template').click();
  await expect(page.getByText('Bad day')).toBeVisible();
  await expect(page.getByLabel('Rest (s)')).toHaveValue('75');
});

test('leaving a template that is not saved asks first', async ({ page, room, enter }) => {
  await room.answers(withWeeks([60]));
  await enter('manager', '/pt/plan-templates/g1');
  await page.getByLabel('Rest (s)').fill('75');
  const asked: string[] = [];
  page.once('dialog', (question) => {
    asked.push(question.message());
    void question.dismiss();
  });
  await page.getByRole('link', { name: 'Back to templates' }).click();
  await expect(page.getByLabel('Rest (s)')).toHaveValue('75');
  expect(asked[0]).toContain('not saved yet');
  answerBox(page);
  await page.getByRole('link', { name: 'Back to templates' }).click();
  await expect(page).toHaveURL(/\/pt\/plan-templates$/);
});

const CHALLENGE = {
  target: 8, windowDays: 30, rewardTextAr: 'حصة هدية', rewardTextEn: '', isDefaultReward: false, minTarget: 1, maxTarget: 60, minWindowDays: 7, maxWindowDays: 90, maxRewardLength: 120,
  defaultRewardTextAr: 'هدية', defaultRewardTextEn: 'A gift',
};

test("the first-month challenge: the target, the days and the reward are the gym's to set", async ({ page, room, enter }) => {
  await room.answers({ ...list, 'GET /training/plan-settings': { ...PLAN_SETTINGS, challenge: CHALLENGE }, 'PUT /training/plan-settings': PLAN_SETTINGS });
  await enter('owner', '/pt/plan-templates');
  const card = page.getByRole('region', { name: 'First-month challenge' });
  await expect(button(card, 'Save')).toBeDisabled();
  await card.getByLabel('Target').fill('61');
  await expect(button(card, 'Save')).toBeDisabled();
  await card.getByLabel('Target').fill('10');
  await card.getByLabel('within').fill('45');
  await card.getByLabel('Reward (English)').fill('A free session');
  await button(card, 'Save').click();
  await expect(page.getByText('Saved', { exact: true })).toBeVisible();
  expect(await room.bodySent('PUT /training/plan-settings')).toEqual({ challenge: { target: 10, windowDays: 45, rewardTextAr: 'حصة هدية', rewardTextEn: 'A free session' } });
});
