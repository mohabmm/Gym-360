import { test as base, expect, type Page } from '@playwright/test';
import { answersInternetPages } from './net';
import { Room } from './room';

export interface SessionCookie {
  /** The signed next-auth session. */
  value: string;
  url: string;
  lang: 'ar' | 'en';
}

/** Puts a ready session in the browser, as if the person had signed in earlier. */
export async function useSession(page: Page, { value, url, lang }: SessionCookie) {
  // An open page still asks for its own session: an answer that lands after this would put the old person back.
  if (page.url() !== 'about:blank') await page.goto('about:blank');
  await page.context().addCookies([
    { name: 'next-auth.session-token', value, url, httpOnly: true },
    { name: 'gymapp_locale', value: lang, url },
  ]);
}

/**
 * The page as it is an hour after it was opened: it still holds the token it was given then, which has run
 * out. What the site gives when asked again is the token of now.
 */
export const openedAnHourAgo = (page: Page, oldToken: string) =>
  page.route('**/api/auth/session', async (route) => {
    const response = await route.fetch();
    await route.fulfill({ response, json: { ...(await response.json()), accessToken: oldToken } });
  }, { times: 1 });

/**
 * The site itself does not say who is signed in, as while a new release takes its place; the server behind it
 * still answers. Gives back how to end that.
 */
export async function siteAway(page: Page) {
  const session = '**/api/auth/session';
  await page.route(session, (route) => route.fulfill({ status: 502, body: 'Bad Gateway' }));
  return () => page.unroute(session);
}

interface SiteFixtures {
  /** The pretend API of this test, already answering like on a quiet day. */
  room: Room;
  /** Prints what the page showed when a test fails: there is no other way to see it in CI. */
  pageOnFailure: void;
  /** The two pages the sites ask to know whether there is internet at all: these tests ask nobody outside. */
  internet: void;
}

export const siteTest = (quietDay: () => Record<string, unknown>) =>
  base.extend<SiteFixtures>({
    room: async ({}, use) => {
      const room = new Room();
      await room.answers(quietDay());
      await use(room);
      const surprises = await room.surprises();
      await room.close();
      expect(surprises, 'addresses the page asked for that the test did not expect').toEqual([]);
    },
    internet: [async ({ context }, use) => { await answersInternetPages(context); await use(); }, { auto: true }],
    pageOnFailure: [
      async ({ page }, use, info) => {
        await use();
        if (info.status === info.expectedStatus) return;
        const seen = await page.locator('body').ariaSnapshot({ timeout: 2000 }).catch(() => 'nothing');
        console.log(`\n--- ${info.title}\n--- ${page.url()}\n${seen.slice(0, 5000)}\n`);
      },
      { auto: true },
    ],
  });
