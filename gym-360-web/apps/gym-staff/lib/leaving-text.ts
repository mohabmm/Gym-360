import type { Count, Name } from '@gym360/ui/lib/said';
import { arabicCount } from '@gym360/ui/lib/utils';
import { words } from '@gym360/ui/lib/words';

const enCount = (n: Count, one: Name) => `${n} ${one}${n === 1 ? '' : 's'}`;
const arClients = (n: Count) => arabicCount(n, ['عميل واحد', 'عميلين', 'عملاء', 'عميل']);
const arSessions = (n: Count) => arabicCount(n, ['حصة واحدة', 'حصتين', 'حصص', 'حصة']);

/** Somebody who no longer works at the gym: the same words as in the desk app. */
export const leavingWords = words(
  {
    left: 'Left the gym',
    leftQuestion: (name: Name) => `Did ${name} leave the gym?`,
    whatHappens: 'They cannot open this gym from now on, and an open app signs out. Their name stays on what they did, and another gym can add them. If they come back, add them again with the same phone and email.',
    gone: (name: Name) => `${name} is no longer in the gym.`,
    failed: 'It was not saved. Try again.',
    loading: 'Loading the clients…',
    loadFailed: 'Could not load the clients. Try again in a moment.',
    onHand: (clients: Count, sessions: Count) => `They have ${enCount(clients, 'client')} with ${enCount(sessions, 'session')} left.`,
    notASale: 'This is not a new sale: money and sessions stay as they are, and each client is told who the new coach is.',
    nobodyElse: 'The gym has no other coach now, so the sessions are kept until you add one and hand them over from the Trainers page.',
    stillWaiting: (name: Name) => `${name} left and still has clients with sessions. Pick who goes on with them.`,
    withoutCoach: 'Clients without a coach',
    handOver: 'Hand them over',
    handedOver: 'The clients were handed over with their sessions.',
    whoGoesOn: 'Who goes on with them?',
    pickCoach: 'Pick a coach',
    sessionsLeft: (n: Count) => `${enCount(n, 'session')} left`,
    coachFor: (client: Name) => `Coach for ${client}`,
  },
  {
    left: 'ساب الجيم',
    leftQuestion: (name: Name) => `${name} ساب الجيم؟`,
    whatHappens: 'مش هيقدر يدخل على الجيم ده من دلوقتي، ولو فاتح التطبيق هيخرج منه. اسمه هيفضل على كل حاجة عملها، ويقدر يشتغل مع جيم تاني. ولو رجع، ضيفه تاني بنفس الموبايل والإيميل.',
    gone: (name: Name) => `${name} مابقاش في الجيم.`,
    failed: 'ما اتسجلتش. جرّب تاني.',
    loading: 'بنحمّل العملاء…',
    loadFailed: 'ماقدرناش نحمّل العملاء. جرّب تاني بعد شوية.',
    onHand: (clients: Count, sessions: Count) => `معاه ${arClients(clients)}، وباقي لهم ${arSessions(sessions)}.`,
    notASale: 'دي مش بيعة جديدة: الفلوس وعدد الحصص زي ما هي، وكل عميل هيوصله إشعار باسم المدرب الجديد.',
    nobodyElse: 'مفيش مدرب تاني في الجيم دلوقتي، فالحصص هتفضل محفوظة لحد ما تضيف مدرب وتنقلهم له من صفحة المدربين.',
    stillWaiting: (name: Name) => `${name} ساب الجيم ولسه له عملاء بحصص باقية. اختار مين يكمل معاهم.`,
    withoutCoach: 'عملاء من غير مدرب',
    handOver: 'انقل العملاء',
    handedOver: 'العملاء اتنقلوا بحصصهم.',
    whoGoesOn: 'مين هيكمل معاهم؟',
    pickCoach: 'اختار مدرب',
    sessionsLeft: (n: Count) => `باقي ${arSessions(n)}`,
    coachFor: (client: Name) => `المدرب اللي هيكمل مع ${client}`,
  },
);

export type LeavingText = typeof leavingWords.en;
export const useLeavingText = leavingWords.use;
