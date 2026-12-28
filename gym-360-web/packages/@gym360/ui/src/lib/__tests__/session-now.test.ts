import { test, expect } from '@playwright/test';
import { currentAccessToken, keepSession, sessionNow, SiteAway } from '../session-now';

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
