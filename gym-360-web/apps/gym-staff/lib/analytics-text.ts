import type { Name } from '@gym360/ui/lib/said';
import { words } from '@gym360/ui/lib/words';

/** The analytics page. */
export const analyticsWords = words(
  {
    title: 'Analytics',
    description: (gym: Name) => `${gym} performance insights`,
    members: 'Active Members',
    revenue: 'Revenue',
    checkIns: 'Daily Check-ins',
    classes: 'Total Classes',
    monthly: 'Monthly revenue (EGP)',
    growth: 'Member Growth',
    growthHint: 'Active members and new signups',
    active: 'Active',
    fresh: 'New',
    peak: 'Peak Hours Heatmap',
    days: { mon: 'Mon', tue: 'Tue', wed: 'Wed', thu: 'Thu', fri: 'Fri', sat: 'Sat', sun: 'Sun' },
    use: 'Class Utilization',
    useHint: 'Enrollment vs capacity',
  },
  {
    title: 'التحليلات',
    description: (gym: Name) => `${gym} ماشي إزاي`,
    members: 'الأعضاء النشطين',
    revenue: 'الدخل',
    checkIns: 'حضور النهارده',
    classes: 'عدد الكلاسات',
    monthly: 'دخل كل شهر (جنيه)',
    growth: 'زيادة الأعضاء',
    growthHint: 'النشطين واللي انضموا جديد',
    active: 'نشط',
    fresh: 'جديد',
    peak: 'أوقات الزحمة',
    days: { mon: 'اتنين', tue: 'تلات', wed: 'أربع', thu: 'خميس', fri: 'جمعة', sat: 'سبت', sun: 'حد' },
    use: 'الإقبال على الكلاسات',
    useHint: 'المشتركين من أقصى عدد',
  },
);

export const useAnalyticsText = analyticsWords.use;
