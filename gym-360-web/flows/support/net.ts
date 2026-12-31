import { expect, type BrowserContext, type Page } from '@playwright/test';
import { API_URL } from './addresses';

const INTERNET_PAGES = /^https:\/\/(www\.gstatic\.com|cp\.cloudflare\.com)\/generate_204$/;

export const answersInternetPages = (context: BrowserContext) => context.route(INTERNET_PAGES, (route) => route.fulfill({ status: 204 }));

/** What can happen to the net under an open page. Each gives back how to end it. */
export const troubles = {
  /** The Wi-Fi is off, or the phone is in the basement. */
  noNetwork: async (page: Page) => {
    await page.context().setOffline(true);
    return () => page.context().setOffline(false);
  },
  /** Connected to a Wi-Fi with nothing behind it: whatever is asked hangs, and the browser says "connected". */
  noInternet: async (page: Page) => {
    const everything = '**/*';
    let comesBack = () => {};
    const back = new Promise<void>((resolve) => { comesBack = resolve; });
    await page.route(everything, async (route) => {
      await back;
      await route.abort('internetdisconnected').catch(() => {}); // the page may have given it up
    });
    return async () => {
      comesBack();
      await page.unroute(everything);
    };
  },
  /** The proxy in front of our stopped server answers in its place, without the leave a page needs to read it. */
  serverDown: async (page: Page) => {
    const server = `${API_URL}/**`;
    await page.route(server, (route) => route.fulfill({ status: 404, contentType: 'text/plain', body: '404 page not found' }));
    return () => page.unroute(server);
  },
};

/** The line on top of every page. */
export const netLine = (page: Page, words: string) => page.getByRole('status').filter({ hasText: words });

/** The line is seen whole on top of the screen, and nothing of the page is under it. */
export async function movesPageDown(page: Page, words: string) {
  const line = await netLine(page, words).boundingBox();
  const bar = await page.locator('main > *').first().boundingBox();
  expect(line!.y).toBe(0);
  expect(bar!.y).toBeGreaterThanOrEqual(line!.y + line!.height - 1);
}

export const NO_NETWORK = 'No internet. Connect to Wi-Fi or mobile data.';
export const NO_INTERNET = 'Connected, but there is no internet. Try another network or a spot with better signal.';
export const SERVER_DOWN = "Gym 360 is down right now. The problem is on our side, and it will come back by itself.";
export const TRY_AGAIN = 'No internet. Connect and try again.';
export const SERVER_PROBLEM = 'The server has a problem right now. Please try again shortly.';

/** A dead Wi-Fi is known only once nothing has answered for a while. */
export const SOON = { timeout: 20_000 };
