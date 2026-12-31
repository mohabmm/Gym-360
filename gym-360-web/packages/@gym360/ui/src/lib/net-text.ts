import type { NetStatus } from './net-status';
import { words } from './words';

type Trouble = Exclude<NetStatus, 'online'>;

/** The words of the line on top. The phone apps say the same (gymapp_core, net_status_words.dart). */
export const netText = words(
  {
    trouble: {
      noNetwork: 'No internet. Connect to Wi-Fi or mobile data.',
      noInternet: 'Connected, but there is no internet. Try another network or a spot with better signal.',
      serverDown: "Gym 360 is down right now. The problem is on our side, and it will come back by itself.",
    } as Record<Trouble, string>,
    netIsBack: 'Back online.',
    serverIsBack: 'Gym 360 is back.',
    siteAway: 'Gym 360 could not be reached. Try again in a moment.',
  },
  {
    trouble: {
      noNetwork: 'مفيش نت. افتح الواي فاي أو الداتا.',
      noInternet: 'متوصّل بس النت مش شغال. جرّب شبكة تانية أو مكان إشارته أحسن.',
      serverDown: 'جيم 360 واقف دلوقتي. المشكلة من عندنا، وهيرجع لوحده.',
    },
    netIsBack: 'النت رجع.',
    serverIsBack: 'جيم 360 رجع يشتغل.',
    siteAway: 'مش قادرين نوصل لجيم 360 دلوقتي. جرّب تاني بعد شوية.',
  },
);
