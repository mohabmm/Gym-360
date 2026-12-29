import type { Name } from '@gym360/ui/lib/said';
import { words } from '@gym360/ui/lib/words';

const spaced = (name: Name) => name.replace(/([a-z])([A-Z])/g, '$1 $2');

/** Muscles, equipment and kinds of exercise, by the server's own words. */
const NAMES_AR: Record<string, string> = {
  Chest: 'صدر', Back: 'ضهر', Shoulders: 'كتف', Biceps: 'باي', Triceps: 'تراي', Legs: 'رجل', Glutes: 'مؤخرة', Core: 'بطن', Cardio: 'كارديو', FullBody: 'الجسم كله',
  Quads: 'فخد أمامي', Quadriceps: 'فخد أمامي', Hamstrings: 'فخد خلفي', Calves: 'سمانة', Forearms: 'ساعد',
  Barbell: 'بار', Dumbbell: 'دمبل', Machine: 'جهاز', Cable: 'كابل', Bodyweight: 'وزن الجسم', Kettlebell: 'كيتل بل', Band: 'أستك', Other: 'حاجة تانية', None: 'من غير أدوات',
  Strength: 'قوة', Flexibility: 'مرونة', Plyometric: 'قفز',
};

/** The library of exercises and the gym's own. */
export const exerciseWords = words(
  {
    title: 'Exercises',
    description: 'Global exercise library and custom exercises',
    loadFailed: 'Could not load the exercises. Refresh the page to try again.',
    exercise: 'Exercise',
    muscle: 'Muscle Group',
    equipment: 'Equipment',
    category: 'Category',
    source: 'Source',
    custom: 'Custom',
    global: 'Global',
    library: 'Global Exercise Library',
    allMuscles: 'All Muscle Groups',
    search: 'Search exercises...',
    own: 'Custom Exercises',
    addOwn: 'Add Custom Exercise',
    noOwn: 'No custom exercises yet. Create one to get started.',
    searchOwn: 'Search custom exercises...',
    needsName: 'Exercise name is required.',
    added: (name: Name) => `${name} added.`,
    saveFailed: 'Could not save the exercise. Try again.',
    add: 'Add Exercise',
    nameEn: 'Name (English)',
    nameAr: 'Name (Arabic)',
    called: spaced,
  },
  {
    title: 'التمارين',
    description: 'مكتبة التمارين وتمارين الجيم',
    loadFailed: 'ما قدرناش نحمّل التمارين. حدّث الصفحة وجرّب تاني.',
    exercise: 'التمرين',
    muscle: 'العضلة',
    equipment: 'الأداة',
    category: 'النوع',
    source: 'المصدر',
    custom: 'بتاع الجيم',
    global: 'المكتبة',
    library: 'مكتبة التمارين',
    allMuscles: 'كل العضلات',
    search: 'دوّر على تمرين…',
    own: 'تمارين الجيم',
    addOwn: 'إضافة تمرين',
    noOwn: 'لسه مفيش تمارين خاصة بالجيم. ضيف أول واحد.',
    searchOwn: 'دوّر في تمارين الجيم…',
    needsName: 'اكتب اسم التمرين.',
    added: (name: Name) => `اتضاف «${name}».`,
    saveFailed: 'التمرين ما اتحفظش. جرّب تاني.',
    add: 'إضافة التمرين',
    nameEn: 'الاسم بالإنجليزي',
    nameAr: 'الاسم بالعربي',
    called: (name: Name) => NAMES_AR[name] ?? spaced(name),
  },
);

export type ExerciseText = typeof exerciseWords.en;
export const useExerciseText = exerciseWords.use;
