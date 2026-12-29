import type { Count } from '@gym360/ui/lib/said';
import { words } from '@gym360/ui/lib/words';

const FEATURES_EN: Record<string, string> = {
  session_packages: 'Session Packages', trainer_earnings: 'Trainer Earnings', data_import: 'Bulk Data Import', remote_workouts: 'Remote Workouts', branding: 'Custom Branding',
  peak_hours_analytics: 'Peak Hours Analytics', testimonials: 'Member Testimonials', trainer_leaderboard: 'Trainer Leaderboard', trainer_ratings: 'Trainer Ratings',
  data_export: 'Data Export', classes: 'Classes', programs: 'Workout Programs', exercises: 'Exercise Library', meal_plans: 'Meal Plans', progress_photos: 'Progress Photos',
  body_metrics: 'Body Metrics', announcements: 'Announcements',
};

const FEATURES_AR: Record<string, string> = {
  session_packages: 'باقات الحصص', trainer_earnings: 'حساب المدربين', data_import: 'استيراد البيانات', remote_workouts: 'تمارين عن بُعد', remote_training: 'تدريب عن بُعد',
  branding: 'ألوان الجيم ولوجو', gym_branding: 'ألوان الجيم ولوجو', peak_hours_analytics: 'أوقات الزحمة', testimonials: 'آراء الأعضاء', trainer_leaderboard: 'ترتيب المدربين',
  member_leaderboard: 'ترتيب الأعضاء', trainer_ratings: 'تقييم المدربين', data_export: 'تنزيل البيانات', export_data: 'تنزيل البيانات', classes: 'الكلاسات', class_management: 'الكلاسات',
  programs: 'برامج التمرين', exercises: 'مكتبة التمارين', custom_exercise_library: 'تمارين الجيم الخاصة', workout_builder: 'عمل التمارين', workout_assignment: 'إعطاء التمارين للأعضاء',
  meal_plans: 'خطط الأكل', nutrition_tracking: 'متابعة الأكل', progress_photos: 'صور التقدم', body_metrics: 'مقاسات الجسم', announcements: 'الإعلانات', advanced_analytics: 'التحليلات',
  multi_staff: 'أكتر من موظف', qr_check_in: 'الحضور بالكود', chat: 'الرسائل', gamification: 'النقاط والترتيب', seasonal_hours: 'مواعيد المواسم', gym_sections: 'أدوار الجيم',
  bulk_actions: 'تعديل كذا عضو مرة واحدة', notification_preferences: 'اختيار الإشعارات', payment_tracking: 'متابعة المدفوعات', storage_upgrade: 'مساحة أكبر للصور',
  trainer_multi_gym: 'مدرب في أكتر من جيم', live_session_mode: 'تسجيل الحصة لايف', streaks: 'أيام ورا بعض', water_tracking: 'متابعة المية', custom_permissions: 'صلاحيات خاصة',
};

/** The gym's own subscription to Gym 360. */
export const subscriptionWords = words(
  {
    title: 'My Subscription',
    description: 'Active plan, features and renewal status for your gym',
    loading: 'Loading...',
    none: 'No active subscription found for this gym. Contact the Gym 360 team to activate a plan.',
    toChange: 'Need to upgrade or change your plan? Talk to the Gym 360 team: they change it for you.',
    current: 'Current Plan',
    trial: 'Trial',
    started: 'Started',
    expires: 'Expires',
    lastPayment: 'Last Payment',
    nextPayment: 'Next Payment Due',
    overdueSince: 'Overdue Since',
    unlimited: 'Unlimited',
    memberLimit: 'Member Limit',
    trainerLimit: 'Trainer Limit',
    staffLimit: 'Staff Limit',
    features: 'Plan Features',
    enabled: (n: Count) => `${n} feature${n === 1 ? '' : 's'} enabled on this plan`,
    noFeatures: 'No premium features on the current plan.',
    featureNames: FEATURES_EN,
  },
  {
    title: 'اشتراك الجيم',
    description: 'الاشتراك الحالي ومميزاته وميعاد التجديد',
    loading: 'لحظة…',
    none: 'الجيم ده مالوش اشتراك شغال. كلّم فريق جيم 360 عشان يفعّله.',
    toChange: 'عايز تغيّر الاشتراك أو تكبّره؟ كلّم فريق جيم 360 وهما يغيّروه.',
    current: 'الاشتراك الحالي',
    trial: 'تجربة',
    started: 'بدأ',
    expires: 'ينتهي',
    lastPayment: 'آخر دفعة',
    nextPayment: 'ميعاد الدفعة الجاية',
    overdueSince: 'متأخر من',
    unlimited: 'من غير حد',
    memberLimit: 'أقصى عدد أعضاء',
    trainerLimit: 'أقصى عدد مدربين',
    staffLimit: 'أقصى عدد موظفين',
    features: 'مميزات الاشتراك',
    enabled: (n: Count) => `عدد المميزات الشغالة: ${n}`,
    noFeatures: 'مفيش مميزات إضافية في الاشتراك ده.',
    featureNames: FEATURES_AR,
  },
);

export type SubscriptionText = typeof subscriptionWords.en;
export const useSubscriptionText = subscriptionWords.use;
