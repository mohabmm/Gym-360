import { test, expect } from '@playwright/test';
import { changeSession, currentAccessToken, keepSession, sessionNow, SiteAway } from '../session-now';

const realFetch = globalThis.fetch;
test.afterEach(() => { globalThis.fetch = realFetch; keepSession(null); });

const site = (answer: () => Response) => { globalThis.fetch = (async () => answer()) as typeof fetch; };
const signedIn = (minutesLeft: number) =>
  ({ accessToken: `h.${Buffer.from(JSON.stringify({ exp: Date.now() / 1000 + minutesLeft * 60 })).toString('base64url')}.s` });

/** What a page gets while the site is being put up again: the proxy's own page, or no connection at all. */
const REDEPLOYS: [string, () => Response][] = [
  ['no connection', () => { throw new TypeError('Failed to fetch'); }],
  ['the proxy answers 502', () => new Response('Bad Gateway', { status: 502 })],
  ['the proxy answers with a page of its own', () => new Response('<html>starting</html>')],
];

for (const [name, answer] of REDEPLOYS) {
  test(`${name}: the page works on with the session it has, as long as that one is good`, async () => {
    const mine = signedIn(30);
    site(() => Response.json(mine));
    await sessionNow();
    site(answer);
    expect(await sessionNow()).toEqual(mine);
    expect(await currentAccessToken()).toBe(mine.accessToken);
  });

  test(`${name}, and the page's session has run out or it has none: "ask later", never "signed out"`, async () => {
    site(answer);
    for (const kept of [signedIn(-1), null, { accessToken: '' }]) {
      keepSession(kept);
      await expect(sessionNow()).rejects.toThrow(SiteAway);
    }
  });
}

test('someone who signed out is signed out, also when the site goes away right after', async () => {
  keepSession(signedIn(30));
  site(() => Response.json({}));
  expect([await sessionNow(), await currentAccessToken()]).toEqual([null, null]);
  site(() => new Response('', { status: 502 }));
  await expect(currentAccessToken()).rejects.toThrow(SiteAway);
});

test('a renewed session takes the place of the old one', async () => {
  keepSession(signedIn(1));
  const renewed = signedIn(60);
  site(() => Response.json(renewed));
  expect(await currentAccessToken()).toBe(renewed.accessToken);
  site(() => new Response('', { status: 502 }));
  expect(await currentAccessToken()).toBe(renewed.accessToken);
});

/** The site as next-auth works: each answer writes back the session as it was when it was asked for. */
function siteWithCookie(gymId: string) {
  let cookie = gymId;
  let answers: (() => void)[] = [];
  let asked = 0;
  globalThis.fetch = (async () => {
    const then = cookie;
    asked += 1;
    await new Promise<void>((resolve) => answers.push(resolve));
    cookie = then;
    return Response.json({ accessToken: then, user: { gymId: then } });
  }) as typeof fetch;
  return {
    get asked() { return asked; },
    choose: async (gym: string) => { cookie = gym; },
    /** Lets every question on its way be answered, the first asked last, and then those they lead to. */
    async answerAll() {
      for (let round = 0; round < 5; round++) {
        answers.reverse().forEach((answer) => answer());
        answers = [];
        await new Promise((resolve) => setTimeout(resolve, 0));
      }
    },
  };
}

test('an owner who moves to another gym while the page is still loading stays in the new one', async () => {
  const slow = siteWithCookie('gym-1');
  const loading = sessionNow();
  const moved = changeSession(() => slow.choose('gym-2'));
  const next = sessionNow();
  await slow.answerAll();

  await moved;
  expect((await loading)?.user?.gymId).toBe('gym-1');
  expect((await next)?.user?.gymId).toBe('gym-2');
  const later = sessionNow();
  await slow.answerAll();
  expect((await later)?.user?.gymId).toBe('gym-2');
});

test('a change that fails leaves the person where they were, and the calls go on', async () => {
  const slow = siteWithCookie('gym-1');
  await expect(changeSession(async () => { throw new Error('refused'); })).rejects.toThrow('refused');
  const next = sessionNow();
  await slow.answerAll();
  expect((await next)?.user?.gymId).toBe('gym-1');
});

test('calls that leave together ask the site once, and the next ones ask again', async () => {
  const slow = siteWithCookie('gym-1');
  const page = Promise.all([sessionNow(), sessionNow(), currentAccessToken()]);
  await slow.answerAll();
  await page;
  expect(slow.asked).toBe(1);
  const next = sessionNow();
  await slow.answerAll();
  await next;
  expect(slow.asked).toBe(2);
});
