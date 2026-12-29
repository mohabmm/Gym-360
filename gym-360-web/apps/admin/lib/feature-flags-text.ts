'use client';

import type { Count, Name } from '@gym360/ui/lib/said';
import { arabicCount, useDocumentLocale, type Locale } from '@gym360/ui';

const gymsIn = (n: Count) => arabicCount(n, ['جيم واحد', 'جيمين', 'جيمات', 'جيم']);
const changesIn = (n: Count) => arabicCount(n, ['تغيير واحد', 'تغييرين', 'تغييرات', 'تغيير']);

/**
 * Arabic + English labels for the Feature Flags section. Arabic is the default locale
 * (RTL); the LocaleToggle in the header switches both the text and the direction.
 */
const TEXT = {
  en: {
    navLabel: 'Feature Flags',
    gymsTitle: 'Feature flags',
    gymsDescription: 'Choose which features each gym sees. A gym follows its preset; overrides change single flags.',
    presetsTitle: 'Presets',
    presetsDescription: 'Which flags each preset turns on. Changing a preset changes every gym on it.',
    auditTitle: 'Audit log',
    auditDescription: 'Every preset and flag change: who, when, gym, flag, old value and new value.',
    tabGyms: 'Gyms',
    tabPresets: 'Presets',
    tabAudit: 'Audit log',
    searchGyms: 'Search gyms…',
    allPresets: 'All presets',
    gym: 'Gym',
    status: 'Status',
    preset: 'Preset',
    overrides: 'Overrides',
    selected: (n: Count) => `${n} selected`,
    applyPreset: 'Apply preset',
    applyPresetTo: (n: Count) => `Apply a preset to ${n} gym(s)`,
    choosePreset: 'Choose a preset',
    flag: 'Flag',
    effective: 'Effective',
    source: 'Source',
    sourcePreset: 'Preset',
    sourceOverride: 'Override',
    on: 'On',
    off: 'Off',
    presetValue: (on: boolean) => `Preset: ${on ? 'on' : 'off'}`,
    resetToPreset: 'Reset to preset',
    setting: 'Setting',
    apps: 'Apps',
    reason: 'Reason (optional)',
    confirm: 'Confirm',
    cancel: 'Cancel',
    save: 'Save',
    confirmPresetTitle: 'Change preset?',
    confirmPresetBody: (gyms: Count, preset: Name) =>
      `${gyms} gym(s) will switch to “${preset}”. Their overrides are kept.`,
    confirmOverrideTitle: 'Change this flag for this gym?',
    confirmOverrideBody: (flag: Name, on: boolean, gym: Name) =>
      `“${flag}” will be turned ${on ? 'ON' : 'OFF'} for ${gym} only. Other gyms are not affected.`,
    confirmResetTitle: 'Reset to preset?',
    confirmResetBody: (flag: Name) => `The override on “${flag}” is removed and the preset value applies again.`,
    confirmPresetEditTitle: 'Save preset changes?',
    confirmPresetEditBody: (changes: Count, gyms: Count) =>
      `${changes} flag change(s) will apply to ${gyms} gym(s) on this preset.`,
    affectsGyms: (gyms: Count) => `Warning: ${gyms} gym(s) use this preset and will be affected.`,
    unsaved: (n: Count) => `${n} unsaved change(s)`,
    saved: 'Saved.',
    savedPropagation: 'Saved. The API applies it immediately; apps pick it up within 5 minutes or when reopened.',
    propagationNote:
      'How fast changes reach the apps: the API enforces a change immediately. The mobile apps and the staff web refresh flags when opened, when brought back to the foreground, and every 5 minutes while open. No new app release is needed.',
    error: 'Something went wrong. Please try again.',
    loadError: 'Could not load feature flags.',
    empty: 'Nothing here yet.',
    when: 'When',
    who: 'Who',
    change: 'Change',
    oldValue: 'Old',
    newValue: 'New',
    allGyms: 'All gyms',
    allFlags: 'All flags',
    previous: 'Previous',
    next: 'Next',
    changeTypes: {
      preset_assigned: 'Preset assigned',
      override_set: 'Override set',
      override_cleared: 'Override cleared',
      preset_edited: 'Preset edited',
    } as Record<string, string>,
    modules: {
      pt: 'PT', gym: 'Gym', training: 'Training', classes: 'Classes', coach: 'Coach', communication: 'Messages', gamification: 'Challenges', integrations: 'Other systems',
      nutrition: 'Nutrition', payments: 'Payments', progress: 'Progress', scheduling: 'Appointments', staff: 'Staff', analytics: 'Numbers',
    } as Record<string, string>,
    backToGyms: 'Back to gyms',
  },
  ar: {
    navLabel: 'مميزات الجيمات',
    gymsTitle: 'مميزات الجيمات',
    gymsDescription: 'اختار كل جيم يشوف إيه. الجيم ماشي على مجموعة مميزات، وتقدر تغيّر ميزة لوحدها لجيم لوحده.',
    presetsTitle: 'مجموعات المميزات',
    presetsDescription: 'المميزات المفتوحة في كل مجموعة. أي تغيير في المجموعة بيمشي على كل الجيمات اللي عليها.',
    auditTitle: 'سجل التغييرات',
    auditDescription: 'كل تغيير في المجموعات والمميزات: مين، وإمتى، وأي جيم، وأي ميزة، وكانت إيه وبقت إيه.',
    tabGyms: 'الجيمات',
    tabPresets: 'المجموعات',
    tabAudit: 'سجل التغييرات',
    searchGyms: 'دوّر على جيم…',
    allPresets: 'كل المجموعات',
    gym: 'الجيم',
    status: 'الحالة',
    preset: 'المجموعة',
    overrides: 'متغيّر لوحده',
    selected: (n: Count) => `اخترت ${n}`,
    applyPreset: 'تغيير المجموعة',
    applyPresetTo: (n: Count) => `تغيير المجموعة لـ ${gymsIn(n)}`,
    choosePreset: 'اختار مجموعة',
    flag: 'الميزة',
    effective: 'دلوقتي',
    source: 'جاية منين',
    sourcePreset: 'المجموعة',
    sourceOverride: 'متغيّرة للجيم',
    on: 'مفتوحة',
    off: 'مقفولة',
    presetValue: (on: boolean) => `في المجموعة: ${on ? 'مفتوحة' : 'مقفولة'}`,
    resetToPreset: 'رجّعها زي المجموعة',
    setting: 'إعداد',
    apps: 'التطبيقات',
    reason: 'السبب (اختياري)',
    confirm: 'تأكيد',
    cancel: 'إلغاء',
    save: 'حفظ',
    confirmPresetTitle: 'نغيّر المجموعة؟',
    confirmPresetBody: (gyms: Count, preset: Name) => `${gymsIn(gyms)} على «${preset}» من دلوقتي. اللي متغيّر لوحده هيفضل زي ما هو.`,
    confirmOverrideTitle: 'نغيّر الميزة دي للجيم ده؟',
    confirmOverrideBody: (flag: Name, on: boolean, gym: Name) => `«${flag}» هتبقى ${on ? 'مفتوحة' : 'مقفولة'} في ${gym} بس. باقي الجيمات زي ما هي.`,
    confirmResetTitle: 'نرجّعها زي المجموعة؟',
    confirmResetBody: (flag: Name) => `«${flag}» هترجع زي ما هي في المجموعة.`,
    confirmPresetEditTitle: 'نحفظ تغييرات المجموعة؟',
    confirmPresetEditBody: (changes: Count, gyms: Count) => `هيتغيّر ${changesIn(changes)} في ${gymsIn(gyms)} على المجموعة دي.`,
    affectsGyms: (gyms: Count) => `خد بالك: المجموعة دي عليها ${gymsIn(gyms)}، والتغيير هيمشي عليهم.`,
    unsaved: (n: Count) => `${changesIn(n)} لسه ما اتحفظش`,
    saved: 'اتحفظ.',
    savedPropagation: 'اتحفظ. شغال من دلوقتي، والتطبيقات بتشوفه خلال 5 دقايق أو أول ما تتفتح.',
    propagationNote: 'التغيير بيشتغل على السيرفر على طول. التطبيقات وموقع الموظفين بيشوفوه لما يتفتحوا، وكل 5 دقايق وهما مفتوحين. مش محتاج نسخة جديدة من التطبيق.',
    error: 'حصلت مشكلة. جرّب تاني.',
    loadError: 'ما قدرناش نحمّل المميزات.',
    empty: 'لسه مفيش حاجة هنا.',
    when: 'إمتى',
    who: 'مين',
    change: 'التغيير',
    oldValue: 'كانت',
    newValue: 'بقت',
    allGyms: 'كل الجيمات',
    allFlags: 'كل المميزات',
    previous: 'اللي قبله',
    next: 'اللي بعده',
    changeTypes: {
      preset_assigned: 'الجيم بقى على مجموعة',
      override_set: 'ميزة اتغيّرت لجيم',
      override_cleared: 'ميزة رجعت زي المجموعة',
      preset_edited: 'المجموعة اتعدلت',
    } as Record<string, string>,
    modules: {
      pt: 'التدريب الخاص', gym: 'الجيم', training: 'التمرين', classes: 'الكلاسات', coach: 'المدرب', communication: 'الرسايل', gamification: 'التحديات', integrations: 'أنظمة تانية',
      nutrition: 'الأكل', payments: 'الدفع', progress: 'التقدم', scheduling: 'المواعيد', staff: 'الموظفين', analytics: 'الأرقام',
    } as Record<string, string>,
    backToGyms: 'كل الجيمات',
  },
} as const;

export type FlagsText = (typeof TEXT)['en'];

export function flagsText(locale: Locale): FlagsText {
  return (locale === 'ar' ? TEXT.ar : TEXT.en) as FlagsText;
}

/** Labels for the current locale plus the localized name helpers. */
export function useFlagsText() {
  const locale = useDocumentLocale();
  const t = flagsText(locale);
  return {
    t,
    locale,
    flagName: (f: { nameEn: string; nameAr: string }) => (locale === 'ar' ? f.nameAr : f.nameEn),
    flagDescription: (f: { descriptionEn: string; descriptionAr: string }) =>
      locale === 'ar' ? f.descriptionAr : f.descriptionEn,
    presetName: (p: { nameEn: string; nameAr: string } | undefined, code: Name) =>
      p ? (locale === 'ar' ? p.nameAr : p.nameEn) : code,
    moduleName: (module: Name) => t.modules[module] ?? module,
    changeType: (type: Name) => t.changeTypes[type] ?? type,
  };
}
