import type { NetStatus } from './net-status';
import { words } from './words';

type Trouble = Exclude<NetStatus, 'online'>;

/** The words of the line on top. The phone apps say the same (gymapp_core, net_status_words.dart). */
export const netText = words(
  {
    trouble: {
      noNetwork: 'No internet. Connect to Wi-Fi or mobile data.',
      noInternet: 'This network has no internet. Try another one or mobile data.',
      serverDown: "Gym 360 isn't answering right now. Your internet works, and we'll reconnect you.",
    } as Record<Trouble, string>,
    netIsBack: 'Back online.',
    serverIsBack: 'Gym 360 is back.',
    siteAway: 'Gym 360 could not be reached. Try again in a moment.',
  },
  {
    trouble: {
      noNetwork: 'مفيش نت. وصّل الواي فاي أو الداتا.',
      noInternet: 'الشبكة دي مفيهاش نت. جرّب شبكة تانية أو الداتا.',
      serverDown: 'جيم 360 مش بيرد دلوقتي. النت عندك شغال، وهنرجّعك لوحدنا.',
    },
    netIsBack: 'النت رجع.',
    serverIsBack: 'جيم 360 رجع يشتغل.',
    siteAway: 'مش قادرين نوصل لجيم 360 دلوقتي. جرّب تاني بعد شوية.',
  },
);
