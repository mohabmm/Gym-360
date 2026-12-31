import { NetMonitor, type NetStatus, type NetWorld } from './net-status';

/** The server gets longer than the internet: on a weak signal both are slow, and it must not be called down for that. */
const SERVER_PATIENCE = 6_000;
const INTERNET_PATIENCE = 4_000;

/** Pages made for this question. Two of them, for one may be blocked or away. */
const INTERNET_PAGES = ['https://www.gstatic.com/generate_204', 'https://cp.cloudflare.com/generate_204'];

const healthPage = () => new URL('/health/live', process.env.NEXT_PUBLIC_API_URL ?? 'http://localhost:8080/api/v1').href;

/** `fetch` waits for as long as the line is open, and a dead Wi-Fi never closes it. */
export async function fetchWithin(patience: number, page: string, how: RequestInit = {}) {
  const patienceEnds = new AbortController();
  const end = setTimeout(() => patienceEnds.abort(), patience);
  try {
    return await fetch(page, { ...how, signal: patienceEnds.signal });
  } finally {
    clearTimeout(end);
  }
}

/** Whether the page answers in time, and as `isGood` wants. */
async function answers(page: string, patience: number, how: RequestInit = {}, isGood: (answer: Response) => boolean = () => true) {
  const answer = await fetchWithin(patience, page, { ...how, cache: 'no-store' }).catch(() => null);
  return answer !== null && isGood(answer);
}

const browser: NetWorld = {
  hasNetwork: () => navigator.onLine,
  // Its own page says 200 only while it runs; the proxy in front of a stopped server says 404 or 502.
  serverAnswers: () => answers(healthPage(), SERVER_PATIENCE, {}, ({ status }) => status === 200),
  // The browser does not let the page read another site's answer, but an answer that comes and one that does not are told apart.
  internetAnswers: async () => (await Promise.all(INTERNET_PAGES.map((page) => answers(page, INTERNET_PATIENCE, { mode: 'no-cors' })))).includes(true),
  onNetworkChange(tell) {
    const [on, off] = [() => tell(true), () => tell(false)];
    window.addEventListener('online', on);
    window.addEventListener('offline', off);
    return () => {
      window.removeEventListener('online', on);
      window.removeEventListener('offline', off);
    };
  },
};

/** The one watch over the net of this page. It asks nothing until the page is on screen (NetStatusLine starts it). */
export const pageNet = new NetMonitor(browser);

/** Starts the watch, which rests while the tab is hidden. */
export function watchPageNet() {
  const stop = pageNet.watch();
  const onTab = () => (document.visibilityState === 'hidden' ? pageNet.pageHidden() : pageNet.pageShown());
  document.addEventListener('visibilitychange', onTab);
  return () => {
    document.removeEventListener('visibilitychange', onTab);
    stop();
  };
}

const A_SECOND = 1_000;

/** Until something that just failed is worth trying again. */
export async function untilWorthTrying() {
  if ((await pageNet.callFailed()) === 'online') await new Promise((done) => { setTimeout(done, A_SECOND); });
  else await pageNet.untilOnline();
}

const SITE_PATIENCE = 6_000;
const SITE_IS_SLOW = 3_000;

/** A question to the site itself (who is signed in?), which other calls wait for. The net is asked about while it takes long. */
export async function fetchFromSite(page: string, how: RequestInit = {}) {
  const slow = setTimeout(() => void pageNet.callFailed(), SITE_IS_SLOW);
  try {
    return await fetchWithin(SITE_PATIENCE, page, how);
  } finally {
    clearTimeout(slow);
  }
}

export interface CallOutcome {
  response?: { status?: number; data?: unknown };
  /** What was found to be in the way of a call that got no answer. */
  net?: NetStatus;
}

/** The API refuses with its JSON object or a bare status; a page for "not found" or "bad gateway" is the proxy's: the server behind it is stopped. */
function isFromServer({ response }: CallOutcome) {
  if (!response) return false;
  const { status = 500, data } = response;
  return (typeof data === 'object' && data !== null) || (status < 500 && status !== 404);
}

/** Writes on a failed call what was in its way, for `failureWords`. */
export async function noteNet(error: CallOutcome, net: Pick<NetMonitor, 'callAnswered' | 'callFailed'> = pageNet) {
  if (isFromServer(error)) net.callAnswered();
  else error.net = await net.callFailed();
}
