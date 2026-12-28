import { DAY_NAMES, type GymClass, type TrainerListItem } from '@gym360/ui';

/** The coach a class is saved with: the one picked, else the first approved one, which is what the form's list shows. */
export const classCoach = (picked: string, trainers: TrainerListItem[]) => picked || (trainers.find((t) => t.status === 'active')?.id ?? '');

const byTime = (a: GymClass, b: GymClass) => a.startTime.localeCompare(b.startTime);

/** The week's classes under their day, in week order and the earliest first; days with no class are left out. */
export const groupByDay = (classes: GymClass[]) =>
  DAY_NAMES.map((day, index) => ({ day, classes: classes.filter((c) => c.dayOfWeek === index).sort(byTime) })).filter((d) => d.classes.length > 0);
