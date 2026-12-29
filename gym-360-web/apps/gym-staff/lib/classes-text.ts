import type { Count, Name } from '@gym360/ui/lib/said';
import { arabicCount } from '@gym360/ui/lib/utils';
import { words } from '@gym360/ui/lib/words';

/** The week's classes and the window that adds or changes one. */
export const classWords = words(
  {
    title: 'Classes',
    count: (n: Count, gym: Name) => `${n} weekly classes at ${gym}`,
    create: 'Create Class',
    addFirst: 'Add your first class',
    loading: 'Loading classes…',
    empty: 'No classes scheduled yet.',
    updated: 'Class updated.',
    created: 'Class created.',
    saveFailed: 'Failed to save class.',
    deleted: 'Class deleted.',
    deleteFailed: 'Failed to delete class.',
    deleteTitle: 'Delete Class',
    deleteQuestion: (name: Name) => `Delete "${name}"? Enrolled members will be notified.`,
    edit: 'Edit Class',
    name: 'Name',
    nameHint: 'e.g., Morning Yoga',
    trainer: 'Trainer',
    capacity: 'Capacity',
    day: 'Day',
    start: 'Start',
    end: 'End',
    weekly: 'Recurring weekly',
    shortDays: ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'],
  },
  {
    title: 'الكلاسات',
    count: (n: Count, gym: Name) => `${arabicCount(n, ['كلاس واحد', 'كلاسين', 'كلاسات', 'كلاس'])} في الأسبوع في ${gym}`,
    create: 'كلاس جديد',
    addFirst: 'ضيف أول كلاس',
    loading: 'بنحمّل الكلاسات…',
    empty: 'لسه مفيش كلاسات.',
    updated: 'الكلاس اتعدّل.',
    created: 'الكلاس اتضاف.',
    saveFailed: 'الكلاس ما اتحفظش. جرّب تاني.',
    deleted: 'الكلاس اتمسح.',
    deleteFailed: 'الكلاس ما اتمسحش. جرّب تاني.',
    deleteTitle: 'مسح الكلاس',
    deleteQuestion: (name: Name) => `نمسح «${name}»؟ المشتركين فيه هيوصلهم إشعار.`,
    edit: 'تعديل الكلاس',
    name: 'الاسم',
    nameHint: 'مثلاً: يوجا الصبح',
    trainer: 'المدرب',
    capacity: 'أقصى عدد',
    day: 'اليوم',
    start: 'من',
    end: 'لـ',
    weekly: 'بيتكرر كل أسبوع',
    shortDays: ['حد', 'اتنين', 'تلات', 'أربع', 'خميس', 'جمعة', 'سبت'],
  },
);

export type ClassText = typeof classWords.en;
export const useClassText = classWords.use;
