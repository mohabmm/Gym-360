import type { Count, Name } from './said';
import type { DAY_NAMES } from './utils';
import { words } from './words';

/** The server's words for a state or a job, as people read them. */
const STATES_EN: Record<string, string> = { deleted: 'account deleted' };

const STATES_AR: Record<string, string> = {
  active: 'نشط', inactive: 'غير نشط', suspended: 'موقوف', terminated: 'مقفول', deleted: 'الحساب اتمسح', pending: 'في الانتظار', pending_approval: 'مستني موافقة',
  completed: 'تمت', cancelled: 'ملغية', no_show: 'ما تمتش: غياب', confirmed: 'متأكدة', cancelled_by_trainer: 'لغاها المدرب', cancelled_by_member: 'لغاها العضو', late_cancelled: 'إلغاء متأخر', late_cancel: 'إلغاء متأخر', in_progress: 'شغالة', scheduled: 'مواعيدها محددة',
  overdue: 'متأخر', warning: 'تنبيه', current: 'مدفوع', voided: 'ملغية', failed: 'ما تمتش', approved: 'مقبول', rejected: 'مرفوض', expired: 'منتهي',
  frozen: 'مجمد', exhausted: 'خلصت', grace_period: 'فترة سماح', past_due: 'متأخر', refunded: 'مرتجع', full: 'كامل العدد', trial: 'تجربة', paid: 'مدفوع', unpaid: 'مش مدفوع',
  free: 'مجانية', starter: 'Starter', pro: 'Pro', business: 'Business',
  super_admin: 'سوبر أدمن', admin: 'أدمن', support: 'دعم', analyst: 'محلل', platform_admin: 'أدمن المنصة',
  owner: 'مالك', gym_owner: 'مالك جيم', manager: 'مدير', receptionist: 'استقبال', staff: 'موظف', gym_staff: 'موظف', trainer: 'مدرب', coach: 'مدرب', trainee: 'عضو', member: 'عضو',
};

type Day = (typeof DAY_NAMES)[number];

/** Words inside the shared parts: tables, windows, the menu, badges. */
export const uiText = words(
  {
    close: 'Close',
    cancel: 'Cancel',
    confirm: 'Confirm',
    working: 'Working…',
    loseTyped: 'Close this window? What you typed will be lost.',
    // Tables
    search: 'Search...',
    noData: 'No data found.',
    exportPage: 'Export this page',
    exportAll: 'Export',
    showing: (shown: Count, total: Count) => `Showing ${shown} of ${total} results`,
    pageOf: (page: Count, pages: Count) => `Page ${page} of ${pages}`,
    previousPage: 'Previous page',
    nextPage: 'Next page',
    clear: 'Clear',
    // The menu
    openMenu: 'Open the menu',
    closeMenu: 'Close the menu',
    narrowMenu: 'Make the menu narrow',
    wideMenu: 'Make the menu wide',
    signOut: 'Sign out',
    switchGym: (n: Count) => `Switch gym (${n})`,
    // The theme button
    themes: { light: 'Light', dark: 'Dark', system: 'System' },
    theme: (now: Name) => `Theme: ${now}`,
    themeNext: (now: Name, next: Name) => `Theme: ${now} (click for ${next})`,
    // Opening hours
    days: {
      Sunday: 'Sunday', Monday: 'Monday', Tuesday: 'Tuesday', Wednesday: 'Wednesday', Thursday: 'Thursday', Friday: 'Friday', Saturday: 'Saturday',
    } as Record<Day, string>,
    allDay: '24h',
    dayClosed: 'Closed',
    opens: (day: Name) => `${day} opens`,
    closes: (day: Name) => `${day} closes`,
    // Features the plan does not have
    notOnPlan: 'Not available on your current tier.',
    onPlan: (plan: Name) => ` Available on the ${plan} tier.`,
    upgrade: 'Upgrade Plan',
    // Number cards and dates
    vsLastMonth: 'vs last month',
    pickDates: 'Select date range',
    ranges: ['Last 7 days', 'Last 30 days', 'Last 90 days', 'This month', 'Last month', 'Last 6 months', 'Last year'],
    states: STATES_EN,
  },
  {
    close: 'إغلاق',
    cancel: 'إلغاء',
    confirm: 'تأكيد',
    working: 'لحظة…',
    loseTyped: 'تقفل النافذة؟ اللي كتبته هيضيع.',
    search: 'بحث…',
    noData: 'مفيش حاجة هنا.',
    exportPage: 'تنزيل الصفحة دي',
    exportAll: 'تنزيل',
    showing: (shown: Count, total: Count) => `ظاهر ${shown} من ${total}`,
    pageOf: (page: Count, pages: Count) => `صفحة ${page} من ${pages}`,
    previousPage: 'الصفحة اللي قبلها',
    nextPage: 'الصفحة اللي بعدها',
    clear: 'مسح',
    openMenu: 'افتح القائمة',
    closeMenu: 'اقفل القائمة',
    narrowMenu: 'صغّر القائمة',
    wideMenu: 'كبّر القائمة',
    signOut: 'تسجيل الخروج',
    switchGym: (n: Count) => `اختار الجيم (${n})`,
    themes: { light: 'فاتح', dark: 'غامق', system: 'زي الجهاز' },
    theme: (now: Name) => `الشكل: ${now}`,
    themeNext: (now: Name, next: Name) => `الشكل: ${now} (اضغط لـ ${next})`,
    days: {
      Sunday: 'الأحد', Monday: 'الاتنين', Tuesday: 'التلات', Wednesday: 'الأربع', Thursday: 'الخميس', Friday: 'الجمعة', Saturday: 'السبت',
    } as Record<Day, string>,
    allDay: '24 ساعة',
    dayClosed: 'مقفول',
    opens: (day: Name) => `${day}: بيفتح`,
    closes: (day: Name) => `${day}: بيقفل`,
    notOnPlan: 'مش موجودة في اشتراك الجيم الحالي.',
    onPlan: (plan: Name) => ` موجودة في اشتراك ${plan}.`,
    upgrade: 'كبّر الاشتراك',
    vsLastMonth: 'عن الشهر اللي فات',
    pickDates: 'اختار المدة',
    ranges: ['آخر 7 أيام', 'آخر 30 يوم', 'آخر 90 يوم', 'الشهر ده', 'الشهر اللي فات', 'آخر 6 شهور', 'آخر سنة'],
    states: STATES_AR,
  },
);

export type UiText = typeof uiText.en;

/** A state or a job in words: the ones we know, otherwise the server's own word with its lines taken out. */
export function stateText(state: string | undefined, t: UiText): string {
  const key = (state ?? '').replace(/([a-z])([A-Z])/g, '$1_$2').toLowerCase();
  return t.states[key] ?? key.replace(/_/g, ' ');
}
