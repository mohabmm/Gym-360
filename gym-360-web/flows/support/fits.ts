import { expect, type Locator, type Page } from '@playwright/test';

/** The page can be read without moving it sideways: neither it nor its main part is wider than the screen. */
export async function fitsAcross(page: Page) {
  const wider = () => page.evaluate(() => [document.documentElement, ...document.querySelectorAll('main')].map((part) => part.scrollWidth - part.clientWidth).filter((over) => over > 1));
  await expect.poll(wider, { message: `${page.url()} is wider than the screen by` }).toEqual([]);
}

/** Seen whole between the left and the right side of the screen, without moving the page or a table sideways. */
export async function isWithinReach(button: Locator) {
  const place = await button.first().evaluate((node) => {
    const { left, right } = node.getBoundingClientRect();
    return { left: Math.round(left), overRight: Math.round(right - document.documentElement.clientWidth) };
  });
  expect(place.left, `${button} from the left side`).toBeGreaterThanOrEqual(0);
  expect(place.overRight, `${button} past the right side`).toBeLessThanOrEqual(0);
}

/** What the browser reports while pages are drawn: a page drawn twice, in two languages, is reported as a mistake by React. */
export function noSurprisesWhileDrawing(page: Page) {
  const said: string[] = [];
  page.on('pageerror', (error) => said.push(error.message));
  return said;
}
