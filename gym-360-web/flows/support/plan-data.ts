/** The gym's training plan templates, as the server sends them. */
export const SUMMARY = { id: 'g1', scope: 'Gym', name: 'Beginner', nameAr: 'مبتدئ', goal: 'FatLoss', goalText: null, durationWeeks: 2, daysPerWeek: 1, isSample: false, canEdit: true, updatedAt: '' };
const squat = (restSeconds: number) => ({ name: 'Squat', nameAr: null, exerciseId: 'e1', sets: 3, reps: '10', seconds: null, restSeconds, targetWeightKg: null, rpe: null, notes: null, videoUrl: null });

/** One week with one day; the weeks of a plan often differ in the rest only. */
export const week = (n: number, rest: number) => ({ week: n, days: [{ title: 'Legs', titleAr: null, exercises: [squat(rest)] }] });

export const PLAN_SETTINGS = { inactiveDays: 5, minInactiveDays: 2, maxInactiveDays: 30, challenge: null };
export const TEMPLATES = '/training/plan-templates';
