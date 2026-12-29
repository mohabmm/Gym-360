'use client';

import type { Count, Name } from '@gym360/ui/lib/said';
import { arabicCount, useDocumentLocale, type Locale } from '@gym360/ui';
import type { DraftProblem, ExerciseBox, PlanGoal } from '@/lib/plan-draft';

/** Arabic + English labels for the gym plan-template pages. */
const TEXT = {
  en: {
    nav: 'Plan templates',
    title: 'Plan templates',
    description: 'Gym templates every coach can give a member in a few taps. Changing a template never changes plans already given.',
    empty: 'No templates yet.',
    newTemplate: 'New template',
    sample: 'Sample',
    edit: 'Edit',
    duplicate: 'Duplicate',
    archive: 'Archive',
    archiveConfirm: 'Archive this template? Coaches will no longer see it. Plans already given stay as they are.',
    archived: 'Template archived',
    copyName: (name: Name) => `${name} (copy)`,
    loadError: 'Could not load. Try again.',
    name: 'Template name',
    nameAr: 'Arabic name',
    goal: 'Goal',
    goalText: 'Describe the goal',
    goals: { GeneralFitness: 'General fitness', FatLoss: 'Fat loss', MuscleGain: 'Muscle gain', Other: 'Other' } as Record<PlanGoal, string>,
    duration: 'Weeks',
    sameEveryWeek: 'Same days every week',
    copyWeekOne: 'Copy week 1 to all weeks',
    week: (n: Count) => `Week ${n}`,
    weeks: (n: Count) => `${n} week${n === 1 ? '' : 's'}`,
    daysPerWeek: (n: Count) => `${n} day${n === 1 ? '' : 's'} a week`,
    workouts: (n: Count) => `${n} workouts`,
    day: (n: Count) => `Day ${n}`,
    dayTitle: 'Day name',
    dayTitleAr: 'Arabic day name',
    addDay: 'Add a workout day',
    removeDay: 'Remove day',
    duplicateDay: 'Duplicate day',
    addExercise: 'Add exercise',
    exercise: 'Exercise',
    searchLibrary: 'Search the library (Arabic or English)',
    freeText: 'free text',
    sets: 'Sets',
    reps: 'Reps',
    seconds: 'Seconds',
    timed: 'Timed',
    rest: 'Rest (s)',
    targetKg: 'Target kg',
    rpe: 'RPE',
    notes: 'Notes',
    video: 'Video link',
    moveUp: 'Move up',
    moveDown: 'Move down',
    remove: 'Remove',
    save: 'Save template',
    saved: 'Template saved',
    saveError: 'Could not save. Try again.',
    nameNeeded: 'Give the template a name.',
    goalNeeded: 'Write what the goal is.',
    dayAt: (week: number | null, day: Count) => (week ? `Week ${week}, day ${day}` : `Day ${day}`),
    daysNeeded: (week: number | null) => `${week ? `Week ${week}` : 'The plan'} needs 1 to 7 workout days.`,
    dayNameNeeded: (day: Name) => `${day}: write the day’s name.`,
    exercisesNeeded: (day: Name) => `${day}: add at least one exercise.`,
    exerciseAt: (day: Name, exercise: Name) => `${day}, ${exercise}`,
    exerciseNumber: (n: Count) => `exercise ${n}`,
    boxProblems: {
      name: 'write the exercise’s name.',
      sets: 'sets must be 1 to 20.',
      reps: 'write the reps, or tick “Timed”.',
      seconds: 'time must be 1 to 3600 seconds.',
      restSeconds: 'rest must be 0 to 900 seconds.',
      targetWeightKg: 'target weight must be 0 to 500 kg.',
      rpe: 'RPE must be 1 to 10.',
    } as Record<ExerciseBox, string>,
    leave: 'This template is not saved yet. Leave and lose what you wrote?',
    back: 'Back to templates',
  },
  ar: {
    nav: 'خطط جاهزة',
    title: 'خطط جاهزة',
    description: 'خطط الجيم اللي أي كابتن يقدر يديها للعضو بضغطتين. تعديل الخطة هنا مش بيغيّر اللي الأعضاء استلموه.',
    empty: 'لسه مفيش خطط جاهزة.',
    newTemplate: 'خطة جديدة',
    sample: 'نموذج',
    edit: 'تعديل',
    duplicate: 'اعمل نسخة',
    archive: 'شيلها',
    archiveConfirm: 'نشيل الخطة دي؟ مش هتظهر للمدربين، واللي الأعضاء استلموه هيفضل زي ما هو.',
    archived: 'الخطة اتشالت',
    copyName: (name: Name) => `${name} (نسخة)`,
    loadError: 'ما قدرناش نحمّلها. جرّب تاني.',
    name: 'اسم الخطة',
    nameAr: 'الاسم بالعربي',
    goal: 'الهدف',
    goalText: 'اكتب الهدف',
    goals: { GeneralFitness: 'لياقة عامة', FatLoss: 'حرق دهون', MuscleGain: 'بناء عضل', Other: 'هدف آخر' } as Record<PlanGoal, string>,
    duration: 'الأسابيع',
    sameEveryWeek: 'نفس الأيام كل أسبوع',
    copyWeekOne: 'انسخ الأسبوع 1 لكل الأسابيع',
    week: (n: Count) => `الأسبوع ${n}`,
    weeks: (n: Count) => arabicCount(n, ['أسبوع واحد', 'أسبوعين', 'أسابيع', 'أسبوع']),
    daysPerWeek: (n: Count) => `${arabicCount(n, ['يوم واحد', 'يومين', 'أيام', 'يوم'])} في الأسبوع`,
    workouts: (n: Count) => arabicCount(n, ['يوم تمرين واحد', 'يومين تمرين', 'أيام تمرين', 'يوم تمرين']),
    day: (n: Count) => `اليوم ${n}`,
    dayTitle: 'اسم اليوم (إنجليزي)',
    dayTitleAr: 'اسم اليوم',
    addDay: 'أضف يوم تمرين',
    removeDay: 'شيل اليوم',
    duplicateDay: 'كرّر اليوم',
    addExercise: 'أضف تمرين',
    exercise: 'التمرين',
    searchLibrary: 'دوّر في المكتبة (عربي أو إنجليزي)',
    freeText: 'اكتبه بنفسك',
    sets: 'المجموعات',
    reps: 'العدات',
    seconds: 'الثواني',
    timed: 'بالوقت',
    rest: 'الراحة (ث)',
    targetKg: 'الوزن (كجم)',
    rpe: 'المجهود (RPE)',
    notes: 'ملاحظات',
    video: 'رابط فيديو',
    moveUp: 'لفوق',
    moveDown: 'لتحت',
    remove: 'شيل',
    save: 'احفظ الخطة',
    saved: 'الخطة اتحفظت',
    saveError: 'الخطة ما اتحفظتش. جرّب تاني.',
    nameNeeded: 'اكتب اسم الخطة.',
    goalNeeded: 'اكتب الهدف إيه.',
    dayAt: (week: number | null, day: Count) => (week ? `الأسبوع ${week}، اليوم ${day}` : `اليوم ${day}`),
    daysNeeded: (week: number | null) => `${week ? `الأسبوع ${week} محتاج` : 'الخطة محتاجة'} من يوم لـ 7 أيام تمرين.`,
    dayNameNeeded: (day: Name) => `${day}: اكتب اسم اليوم.`,
    exercisesNeeded: (day: Name) => `${day}: أضف تمرين واحد على الأقل.`,
    exerciseAt: (day: Name, exercise: Name) => `${day}، ${exercise}`,
    exerciseNumber: (n: Count) => `التمرين رقم ${n}`,
    boxProblems: {
      name: 'اكتب اسم التمرين.',
      sets: 'المجموعات من 1 لـ 20.',
      reps: 'اكتب العدات، أو علّم على «بالوقت».',
      seconds: 'الوقت من 1 لـ 3600 ثانية.',
      restSeconds: 'الراحة من 0 لـ 900 ثانية.',
      targetWeightKg: 'الوزن من 0 لـ 500 كيلو.',
      rpe: 'درجة المجهود (RPE) من 1 لـ 10.',
    } as Record<ExerciseBox, string>,
    leave: 'الخطة لسه ما اتحفظتش. تخرج واللي كتبته يضيع؟',
    back: 'رجوع للخطط',
  },
} as const;

export type PlanText = (typeof TEXT)['en'];

export const planText = (locale: Locale): PlanText => TEXT[locale] as PlanText;

/** As the page shows it: the Arabic name on an Arabic page, its number while it has none. */
function exerciseName({ name, nameAr, exercise }: Extract<DraftProblem, { what: 'exercise' }>, t: PlanText): string {
  const shown = t === planText('ar') ? nameAr || name : name;
  return shown || t.exerciseNumber(exercise);
}

/** What stands in the way of saving, said with the place it is in. The week is named only when the weeks differ. */
export function problemText(problem: DraftProblem, weeksDiffer: boolean, t: PlanText): string {
  if (problem.what === 'name') return t.nameNeeded;
  if (problem.what === 'goal') return t.goalNeeded;
  const week = weeksDiffer ? problem.week : null;
  if (problem.what === 'days') return t.daysNeeded(week);
  const day = t.dayAt(week, problem.day);
  if (problem.what === 'dayTitle') return t.dayNameNeeded(day);
  if (problem.what === 'exercises') return t.exercisesNeeded(day);
  return `${t.exerciseAt(day, exerciseName(problem, t))}: ${t.boxProblems[problem.box]}`;
}

export function usePlanText(): PlanText {
  return planText(useDocumentLocale());
}
