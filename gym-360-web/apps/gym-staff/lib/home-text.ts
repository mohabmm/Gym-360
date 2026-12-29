import { arabicCount } from '@gym360/ui/lib/utils';
import { words } from '@gym360/ui/lib/words';

const members = (n: number) => arabicCount(n, ['عضو واحد', 'عضوين', 'أعضاء', 'عضو']);

/** The home page. */
export const homeWords = words(
  {
    morning: 'Good morning',
    afternoon: 'Good afternoon',
    evening: 'Good evening',
    hello: (greeting: string, name: string) => `${greeting}, ${name}!`,
    someone: 'there',
    today: (gym: string) => `Here is what is happening at ${gym} today.`,
    // Numbers
    activeMembers: 'Active Members',
    newVsLastMonth: 'new vs last month',
    monthlyRevenue: 'Monthly Revenue',
    checkInsToday: 'Today\'s Check-ins',
    vsYesterday: 'vs yesterday',
    activeTrainers: 'Active Trainers',
    revenueTrend: 'Revenue Trend',
    lastSixMonths: 'Last 6 months (EGP)',
    // Boxes
    schedule: 'Today\'s Schedule',
    noClassesToday: 'No classes today.',
    topClasses: 'Top Classes',
    coachOfMonth: 'Coach of the Month',
    recent: 'Recent Activity',
    addMember: 'Add Member',
    recordPayment: 'Record Payment',
    createClass: 'Create Class',
    sendAnnouncement: 'Send Announcement',
    // What waits for somebody
    attention: 'Needs Attention',
    allDone: 'All caught up — nothing needs your attention.',
    trainersWaiting: { title: 'Trainer Pending Approval', count: (n: number) => `${n} trainer${n === 1 ? '' : 's'} awaiting review` },
    disputes: { title: 'Disputed sessions', count: (n: number) => `${n} session${n === 1 ? '' : 's'} to decide on` },
    interests: { title: 'Interested in a package', count: (n: number) => `${n} member${n === 1 ? '' : 's'} waiting for a call` },
    trials: { title: 'Finished trials', count: (n: number) => `${n} member${n === 1 ? '' : 's'} finished the trial and did not buy yet` },
    finished: { title: 'Finished, not renewed', count: (n: number) => `${n} member${n === 1 ? '' : 's'} with no sessions left` },
    stories: { title: 'Success stories', count: (n: number) => `${n} stor${n === 1 ? 'y' : 'ies'} waiting for your yes` },
    expired: { title: 'Expired Memberships', count: (n: number) => `${n} member${n === 1 ? '' : 's'} with expired memberships` },
    frozen: { title: 'Frozen Members', count: (n: number) => `${n} member account${n === 1 ? '' : 's'} frozen` },
  },
  {
    morning: 'صباح الخير',
    afternoon: 'مساء الخير',
    evening: 'مساء الخير',
    hello: (greeting: string, name: string) => `${greeting} ${name}`,
    someone: '',
    today: (gym: string) => `ده اللي بيحصل في ${gym} النهارده.`,
    activeMembers: 'الأعضاء النشطين',
    newVsLastMonth: 'أعضاء جداد عن الشهر اللي فات',
    monthlyRevenue: 'دخل الشهر',
    checkInsToday: 'حضور النهارده',
    vsYesterday: 'عن امبارح',
    activeTrainers: 'المدربين',
    revenueTrend: 'الدخل',
    lastSixMonths: 'آخر 6 شهور (جنيه)',
    schedule: 'مواعيد النهارده',
    noClassesToday: 'مفيش كلاسات النهارده.',
    topClasses: 'أكتر كلاسات عليها إقبال',
    coachOfMonth: 'مدرب الشهر',
    recent: 'آخر المدفوعات',
    addMember: 'إضافة عضو',
    recordPayment: 'تسجيل دفعة',
    createClass: 'كلاس جديد',
    sendAnnouncement: 'إعلان جديد',
    attention: 'محتاج متابعة',
    allDone: 'كله تمام، مفيش حاجة مستنياك.',
    trainersWaiting: { title: 'مدربين مستنيين موافقة', count: (n: number) => arabicCount(n, ['طلب واحد', 'طلبين', 'طلبات', 'طلب']) },
    disputes: { title: 'حصص معترض عليها', count: (n: number) => `${arabicCount(n, ['حصة واحدة', 'حصتين', 'حصص', 'حصة'])} محتاجة قرار` },
    interests: { title: 'مهتمين بباقة', count: (n: number) => `${members(n)} مستنيين مكالمة` },
    trials: { title: 'خلصوا التجربة', count: (n: number) => `${members(n)} خلصوا التجربة ولسه ما اشتروش` },
    finished: { title: 'خلصوا ومجددوش', count: (n: number) => `${members(n)} من غير حصص باقية` },
    stories: { title: 'قصص النجاح', count: (n: number) => `${arabicCount(n, ['قصة واحدة', 'قصتين', 'قصص', 'قصة'])} مستنية موافقتك` },
    expired: { title: 'اشتراكات منتهية', count: (n: number) => members(n) },
    frozen: { title: 'اشتراكات مجمدة', count: (n: number) => members(n) },
  },
);

export type HomeText = typeof homeWords.en;
export const useHomeText = homeWords.use;
