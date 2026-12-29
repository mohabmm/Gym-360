/**
 * pt.training_plan — plan schema v1 as the API sends it, and the pure editing logic of the gym
 * template editor (mirrors the trainer app's PlanDraft).
 */
export type PlanGoal = 'GeneralFitness' | 'FatLoss' | 'MuscleGain' | 'Other';

export const PLAN_GOALS: readonly PlanGoal[] = ['GeneralFitness', 'FatLoss', 'MuscleGain', 'Other'];

export interface PlanExercise {
  key: string;
  exerciseId?: string | null;
  name: string;
  nameAr?: string | null;
  sets: number;
  reps?: string | null;
  seconds?: number | null;
  restSeconds?: number | null;
  targetWeightKg?: number | null;
  rpe?: number | null;
  notes?: string | null;
  videoUrl?: string | null;
}

export interface PlanDay {
  key: string;
  title: string;
  titleAr?: string | null;
  exercises: PlanExercise[];
}

export interface PlanWeek {
  week: number;
  days: PlanDay[];
}

export interface PlanDocument {
  schemaVersion: number;
  weeks: PlanWeek[];
}

export interface PlanDraft {
  name: string;
  nameAr: string;
  goal: PlanGoal;
  goalText: string;
  durationWeeks: number;
  sameEveryWeek: boolean;
  /** One entry when sameEveryWeek; otherwise one per week. */
  weeks: PlanDay[][];
}

export const MAX_WEEKS = 52;
export const MAX_DAYS = 7;

export const blankExercise = (): PlanExercise => ({ key: '', name: '', sets: 3, reps: '10', restSeconds: 60 });

export const blankDay = (): PlanDay => ({ key: '', title: '', exercises: [] });

export const blankDraft = (): PlanDraft => ({
  name: '', nameAr: '', goal: 'GeneralFitness', goalText: '', durationWeeks: 4, sameEveryWeek: true, weeks: [[blankDay()]],
});

/** Everything a coach typed (rest, RPE, notes… included); not the server's keys, which differ in every week. */
const shape = (days: PlanDay[]) =>
  JSON.stringify(days, (field, value) => (field === 'key' || value === '' || value === null ? undefined : value));

/** Opens a template; identical weeks collapse into "same days every week". */
export function draftFromDocument(doc: PlanDocument, meta: Pick<PlanDraft, 'name' | 'nameAr' | 'goal' | 'goalText'>): PlanDraft {
  const weeks = [...doc.weeks].sort((a, b) => a.week - b.week).map((w) => w.days);
  const same = weeks.length <= 1 || weeks.every((w) => shape(w) === shape(weeks[0]));
  return {
    ...meta,
    durationWeeks: Math.max(weeks.length, 1),
    sameEveryWeek: same,
    weeks: (same ? weeks.slice(0, 1) : weeks).map((days) => days.map(cloneDay(true))),
  };
}

/** A deep copy; without keys it is a new day the server gives fresh keys. */
const cloneDay = (keepKeys: boolean) => (d: PlanDay): PlanDay => ({
  ...d,
  key: keepKeys ? d.key : '',
  exercises: d.exercises.map((e) => ({ ...e, key: keepKeys ? e.key : '' })),
});

export const copyDay = cloneDay(false);

export function splitWeeks(draft: PlanDraft): PlanDraft {
  if (!draft.sameEveryWeek) return draft;
  const first = draft.weeks[0];
  return {
    ...draft,
    sameEveryWeek: false,
    weeks: [first, ...Array.from({ length: draft.durationWeeks - 1 }, () => first.map(copyDay))],
  };
}

/** "Copy week 1 to all weeks". */
export const copyWeekOneToAll = (draft: PlanDraft): PlanDraft => ({ ...draft, sameEveryWeek: true, weeks: [draft.weeks[0]] });

export function setDurationWeeks(draft: PlanDraft, value: number): PlanDraft {
  const durationWeeks = Math.min(Math.max(Math.round(value) || 1, 1), MAX_WEEKS);
  if (draft.sameEveryWeek) return { ...draft, durationWeeks };
  const weeks = draft.weeks.slice(0, durationWeeks);
  while (weeks.length < durationWeeks) weeks.push(weeks[weeks.length - 1].map(copyDay));
  return { ...draft, durationWeeks, weeks };
}

export function moveItem<T>(items: T[], from: number, to: number): T[] {
  if (to < 0 || to >= items.length) return items;
  const next = [...items];
  const [item] = next.splice(from, 1);
  next.splice(to, 0, item);
  return next;
}

/** The boxes of an exercise that must be right before the server takes the plan. */
export type ExerciseBox = 'name' | 'sets' | 'reps' | 'seconds' | 'restSeconds' | 'targetWeightKg' | 'rpe';

const within = (value: number | null | undefined, min: number, max: number) => value != null && value >= min && value <= max;
const emptyOrWithin = (value: number | null | undefined, min: number, max: number) => value == null || within(value, min, max);

/** The same limits as the server's (PlanDocumentRules), in the order the boxes stand. */
const BOX_RULES: [ExerciseBox, (e: PlanExercise) => boolean][] = [
  ['name', (e) => e.name.trim() !== ''],
  ['sets', (e) => within(e.sets, 1, 20)],
  ['reps', (e) => e.seconds != null || (e.reps ?? '').trim() !== ''],
  ['seconds', (e) => emptyOrWithin(e.seconds, 1, 3600)],
  ['restSeconds', (e) => emptyOrWithin(e.restSeconds, 0, 900)],
  ['targetWeightKg', (e) => emptyOrWithin(e.targetWeightKg, 0, 500)],
  ['rpe', (e) => emptyOrWithin(e.rpe, 1, 10)],
];

/** The boxes of this exercise that are not right, first to last. */
export const wrongBoxes = (e: PlanExercise): ExerciseBox[] => BOX_RULES.filter(([, isRight]) => !isRight(e)).map(([box]) => box);

export const isExerciseValid = (e: PlanExercise) => wrongBoxes(e).length === 0;

/** A day needs a name (English or Arabic) and at least one complete exercise. */
export const dayTitle = (d: PlanDay) => d.title.trim() || (d.titleAr ?? '').trim();

/** One name is enough, in either language: the server wants the first of them. */
const templateName = (draft: PlanDraft) => draft.name.trim() || draft.nameAr.trim();

/** What stands in the way of saving, and where: the week and the day count from 1. */
export type DraftProblem =
  | { what: 'name' }
  | { what: 'goal' }
  | { what: 'days'; week: number }
  | { what: 'dayTitle'; week: number; day: number }
  | { what: 'exercises'; week: number; day: number }
  | { what: 'exercise'; week: number; day: number; exercise: number; name: string; nameAr: string; box: ExerciseBox };

function dayProblem(d: PlanDay, at: { week: number; day: number }): DraftProblem | null {
  if (dayTitle(d) === '') return { what: 'dayTitle', ...at };
  if (d.exercises.length === 0) return { what: 'exercises', ...at };
  const index = d.exercises.findIndex((e) => !isExerciseValid(e));
  if (index < 0) return null;
  const wrong = d.exercises[index];
  return { what: 'exercise', ...at, exercise: index + 1, name: wrong.name.trim(), nameAr: (wrong.nameAr ?? '').trim(), box: wrongBoxes(wrong)[0] };
}

function weekProblem(days: PlanDay[], week: number): DraftProblem | null {
  if (days.length === 0 || days.length > MAX_DAYS) return { what: 'days', week };
  return firstOf(days.map((d, i) => dayProblem(d, { week, day: i + 1 })));
}

const firstOf = <T>(found: (T | null)[]): T | null => found.find((x) => x !== null) ?? null;

export function draftProblem(draft: PlanDraft): DraftProblem | null {
  if (templateName(draft) === '') return { what: 'name' };
  if (draft.goal === 'Other' && draft.goalText.trim() === '') return { what: 'goal' };
  return firstOf(draft.weeks.map((days, i) => weekProblem(days, i + 1)));
}

export const isDayValid = (d: PlanDay) => dayProblem(d, { week: 1, day: 1 }) === null;

export const isDraftValid = (draft: PlanDraft) => draftProblem(draft) === null;

export const workoutCount = (draft: PlanDraft) =>
  draft.sameEveryWeek ? draft.weeks[0].length * draft.durationWeeks : draft.weeks.reduce((n, w) => n + w.length, 0);

const blankToNull = (v?: string | null) => (v && v.trim() !== '' ? v.trim() : null);

/** Body of POST/PUT /training/plan-templates (PlanContentInput). */
export function toContent(draft: PlanDraft) {
  return {
    name: templateName(draft),
    nameAr: blankToNull(draft.nameAr),
    goal: draft.goal,
    goalText: draft.goal === 'Other' ? draft.goalText.trim() : null,
    repeatWeekOneForWeeks: draft.sameEveryWeek ? draft.durationWeeks : null,
    document: {
      schemaVersion: 1,
      weeks: draft.weeks.map((days, i) => ({
        week: i + 1,
        days: days.map((d) => ({
          ...d,
          title: dayTitle(d),
          titleAr: blankToNull(d.titleAr),
          exercises: d.exercises.map((e) => ({
            ...e,
            name: e.name.trim(),
            reps: e.seconds != null ? null : blankToNull(e.reps),
            notes: blankToNull(e.notes),
            videoUrl: blankToNull(e.videoUrl),
          })),
        })),
      })),
    },
  };
}
