import { test, expect } from '@playwright/test';
import { linkedTo } from '../../components/pt/plans/ExerciseRowEditor';
import { followsLink } from '../hooks/useLeaveGuard';
import { blankDraft, draftProblem, toContent, wrongBoxes, type PlanDay, type PlanDraft, type PlanExercise } from '../plan-draft';
import { planText, problemText } from '../plan-text';

const bench = (extra: Partial<PlanExercise> = {}): PlanExercise => ({ key: '', name: 'Bench', sets: 3, reps: '10', ...extra });
const day = (extra: Partial<PlanDay> = {}): PlanDay => ({ key: '', title: 'Push', exercises: [bench()], ...extra });
const draft = (extra: Partial<PlanDraft> = {}): PlanDraft => ({ ...blankDraft(), name: 'P', weeks: [[day()]], ...extra });
const library = (demoMediaUrl: string | null) => ({ id: 'ex1', name: 'Barbell Bench Press', nameAr: 'بنش بالبار', demoMediaUrl }) as never;

for (const [demo, link] of [
  ['/media/exercises/barbell-bench-press.webp', null],
  ['https://cdn.x.com/bench.webp', null],
  ['https://youtube.com/watch?v=1', 'https://youtube.com/watch?v=1'],
  [null, null],
] as const) {
  test(`an exercise picked from the library with the demo ${demo} gets ${link ?? 'no'} video link, so the plan saves`, () => {
    expect(linkedTo(library(demo), '').videoUrl).toBe(link);
  });
}

test('a video the coach already put stays when the exercise is picked', () => {
  expect(linkedTo(library('https://youtube.com/watch?v=1'), 'https://mine').videoUrl).toBe('https://mine');
});

const say = (d: PlanDraft, lang: 'ar' | 'en' = 'en') => problemText(draftProblem(d)!, !d.sameEveryWeek, planText(lang));

test('what stands in the way of saving is said with the day, the exercise and the box', () => {
  expect(draftProblem(draft())).toBeNull();
  expect(say(draft({ name: '' }))).toBe(planText('en').nameNeeded);
  expect(say(draft({ weeks: [[day({ title: '' })]] }))).toContain('Day 1');
  expect(say(draft({ weeks: [[day(), day({ exercises: [bench({ sets: 0 })] })]] }))).toMatch(/Day 2.*Bench.*sets/);
  expect(say(draft({ weeks: [[day({ exercises: [bench({ rpe: 11 })] })]] }), 'ar')).toMatch(/اليوم 1.*Bench.*المجهود/);
  expect(say(draft({ sameEveryWeek: false, weeks: [[day()], [day({ exercises: [] })]] }))).toContain('Week 2');
});

test('an Arabic page names the exercise in Arabic when it has an Arabic name', () => {
  const wrong = draft({ weeks: [[day({ exercises: [bench({ nameAr: 'بنش بالبار', sets: 0 })] })]] });
  expect(say(wrong, 'ar')).toContain('بنش بالبار');
  expect(say(wrong, 'ar')).not.toContain('Bench');
  expect(say(wrong, 'en')).toContain('Bench');
});

test('only the wrong boxes are marked', () => {
  expect(wrongBoxes(bench())).toEqual([]);
  expect(wrongBoxes(bench({ name: ' ', reps: '', restSeconds: 901 }))).toEqual(['name', 'reps', 'restSeconds']);
  expect(wrongBoxes(bench({ reps: null, seconds: 40 }))).toEqual([]);
});

test('a plan named in Arabic only can be saved: one name is enough', () => {
  const arabic = draft({ name: '', nameAr: 'خطة الشهر الأول' });
  expect(draftProblem(arabic)).toBeNull();
  expect(toContent(arabic)).toMatchObject({ name: 'خطة الشهر الأول', nameAr: 'خطة الشهر الأول' });
});

test('leaving is asked about for a link in this tab, not for a new tab or a button', () => {
  const click = (extra: object = {}, link: object | null = { target: '' }) =>
    followsLink({ button: 0, ctrlKey: false, metaKey: false, shiftKey: false, target: { closest: () => link } as never, ...extra });
  expect(click()).toBe(true);
  expect(click({}, null)).toBe(false);
  expect(click({}, { target: '_blank' })).toBe(false);
  expect(click({ ctrlKey: true })).toBe(false);
});
