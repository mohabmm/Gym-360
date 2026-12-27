import { test, expect } from '@playwright/test';
import {
  blankDay, blankDraft, blankExercise, copyDay, draftFromDocument, isDayValid, isDraftValid, isExerciseValid, moveItem,
  setDurationWeeks, splitWeeks, toContent, workoutCount, type PlanDay, type PlanDraft, type PlanExercise,
} from '../plan-draft';

const META = { name: 'Push Pull', nameAr: '', goal: 'MuscleGain' as const, goalText: '' };
const bench = (extra: Partial<PlanExercise> = {}): PlanExercise => ({ key: 'x1', name: 'Bench', sets: 3, reps: '10', restSeconds: 60, ...extra });
const day = (extra: Partial<PlanDay> = {}, exercise: Partial<PlanExercise> = {}): PlanDay => ({ key: 'd1', title: 'Push', exercises: [bench(exercise)], ...extra });
const open = (...weeks: PlanDay[][]) => draftFromDocument({ schemaVersion: 1, weeks: weeks.map((days, i) => ({ week: i + 1, days })) }, META);
const draft = (extra: Partial<PlanDraft> = {}): PlanDraft => ({ ...blankDraft(), name: 'P', weeks: [[day()]], ...extra });

for (const [what, change] of Object.entries({
  'the rest time': { restSeconds: 90 }, 'the effort (RPE)': { rpe: 9 }, 'the note': { notes: 'slow down' },
  'the video': { videoUrl: 'https://v' }, 'the weight': { targetWeightKg: 50 }, 'the sets': { sets: 4 }, 'the time': { seconds: 40 },
})) {
  test(`a week where only ${what} differs stays its own week, so saving does not wipe it`, () => {
    const opened = open([day()], [day({ key: 'd2' }, { key: 'x2', ...change })]);
    expect(opened.sameEveryWeek).toBe(false);
    expect(opened.weeks[1][0].exercises[0]).toMatchObject(change);
    expect(toContent(opened).document.weeks).toHaveLength(2);
  });
}

test('a week with a different Arabic day name stays its own week', () => {
  expect(open([day({ titleAr: 'دفع' })], [day({ titleAr: 'سحب' })]).sameEveryWeek).toBe(false);
});

test('weeks that differ only in the server\'s own keys or in empty fields are the same week', () => {
  const opened = open([day()], [day({ key: 'd2', titleAr: null }, { key: 'x2', notes: '', rpe: null })]);
  expect([opened.sameEveryWeek, opened.durationWeeks, opened.weeks.length]).toEqual([true, 2, 1]);
});

test('weeks open in order even when the server sends them mixed up', () => {
  const doc = { schemaVersion: 1, weeks: [{ week: 2, days: [day({ title: 'Second' })] }, { week: 1, days: [day({ title: 'First' })] }] };
  expect(draftFromDocument(doc, META).weeks.map((w) => w[0].title)).toEqual(['First', 'Second']);
});

test('a template with no weeks opens as one week', () => {
  expect(open().durationWeeks).toBe(1);
});

test('a copied day is a new day; an opened day keeps its keys', () => {
  expect(copyDay(day())).toEqual({ ...day(), key: '', exercises: [bench({ key: '' })] });
  expect(open([day()]).weeks[0][0]).toEqual(day());
});

test('a new plan starts at 4 weeks, 3 sets of 10 with a minute of rest', () => {
  expect(blankDraft()).toMatchObject({ durationWeeks: 4, sameEveryWeek: true, goal: 'GeneralFitness', weeks: [[blankDay()]] });
  expect(blankExercise()).toMatchObject({ sets: 3, reps: '10', restSeconds: 60 });
});

for (const [typed, weeks] of [[0, 1], [-3, 1], [NaN, 1], [2.6, 3], [52, 52], [60, 52]]) {
  test(`${typed} weeks becomes ${weeks} (a plan lasts 1 to 52 weeks)`, () => {
    expect(setDurationWeeks(draft(), typed).durationWeeks).toBe(weeks);
  });
}

test('splitting weeks twice does not copy again; growing a split plan repeats its last week', () => {
  const split = splitWeeks(draft({ durationWeeks: 2 }));
  expect(splitWeeks(split)).toBe(split);
  split.weeks[1][0].title = 'Pull';
  const longer = setDurationWeeks(split, 3);
  expect(longer.weeks.map((w) => w[0].title)).toEqual(['Push', 'Pull', 'Pull']);
  expect(setDurationWeeks(longer, 1).weeks).toHaveLength(1);
});

test('moving past either end leaves the order alone', () => {
  const items = ['a', 'b', 'c'];
  expect([moveItem(items, 0, -1), moveItem(items, 2, 3)]).toEqual([items, items]);
  expect(moveItem(items, 0, 2)).toEqual(['b', 'c', 'a']);
  expect(moveItem(items, 1, 0)).toEqual(['b', 'a', 'c']);
});

for (const [what, exercise, ok] of [
  ['3 sets of 10', bench(), true], ['one set', bench({ sets: 1 }), true], ['no sets', bench({ sets: 0 }), false],
  ['no name', bench({ name: '  ' }), false], ['no reps', bench({ reps: ' ' }), false], ['missing reps', bench({ reps: null }), false],
  ['a 1-second hold', bench({ reps: null, seconds: 1 }), true], ['a 0-second hold', bench({ seconds: 0 }), false],
] as const) {
  test(`an exercise with ${what} is ${ok ? 'complete' : 'not complete'}`, () => {
    expect(isExerciseValid(exercise)).toBe(ok);
  });
}

test('a day needs a name in either language and only complete exercises', () => {
  expect(isDayValid(day())).toBe(true);
  expect(isDayValid(day({ title: ' ', titleAr: 'دفع' }))).toBe(true);
  expect(isDayValid(day({ title: ' ', titleAr: null }))).toBe(false);
  expect(isDayValid(day({ exercises: [] }))).toBe(false);
  expect(isDayValid(day({ exercises: [bench(), bench({ name: '' })] }))).toBe(false);
});

test('a plan cannot be saved without a name, a written goal for "Other", or with 0 or more than 7 days', () => {
  expect(isDraftValid(draft())).toBe(true);
  expect(isDraftValid(draft({ name: ' ' }))).toBe(false);
  expect(isDraftValid(draft({ goal: 'Other' }))).toBe(false);
  expect(isDraftValid(draft({ goal: 'Other', goalText: 'Marathon' }))).toBe(true);
  expect(isDraftValid(draft({ weeks: [[]] }))).toBe(false);
  expect(isDraftValid(draft({ weeks: [Array.from({ length: 7 }, () => day())] }))).toBe(true);
  expect(isDraftValid(draft({ weeks: [Array.from({ length: 8 }, () => day())] }))).toBe(false);
});

test('the number of workouts counts every week', () => {
  expect(workoutCount(draft({ durationWeeks: 4, weeks: [[day(), day()]] }))).toBe(8);
  expect(workoutCount(draft({ sameEveryWeek: false, durationWeeks: 2, weeks: [[day(), day()], [day()]] }))).toBe(3);
});

test('a saved plan is tidied: trimmed, empty fields sent as none, timed exercises without reps', () => {
  const body = toContent(draft({
    name: ' Plan ', nameAr: ' ', goal: 'Other', goalText: ' Marathon ',
    weeks: [[day({ title: '', titleAr: ' دفع ' }, { name: ' Plank ', reps: '10', seconds: 40, notes: ' ', videoUrl: ' https://v ' })]],
  }));
  expect(body).toMatchObject({ name: 'Plan', nameAr: null, goal: 'Other', goalText: 'Marathon', repeatWeekOneForWeeks: 4 });
  expect(body.document.schemaVersion).toBe(1);
  expect(body.document.weeks[0].week).toBe(1);
  expect(body.document.weeks[0].days[0]).toMatchObject({ title: 'دفع', titleAr: 'دفع' });
  expect(body.document.weeks[0].days[0].exercises[0]).toMatchObject({ name: 'Plank', reps: null, seconds: 40, notes: null, videoUrl: 'https://v' });
});

test('a goal text left from "Other" is not sent with another goal, nor a repeat for split weeks', () => {
  const body = toContent(draft({ goal: 'FatLoss', goalText: 'old', sameEveryWeek: false, durationWeeks: 2, weeks: [[day()], [day()]] }));
  expect([body.goalText, body.repeatWeekOneForWeeks]).toEqual([null, null]);
  expect(body.document.weeks.map((w) => w.week)).toEqual([1, 2]);
});
