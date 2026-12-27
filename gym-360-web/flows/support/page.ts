import type { Locator, Page } from '@playwright/test';

type Scope = Page | Locator;

/** The open window (dialog) with this title. */
export const dialog = (page: Page, title: string | RegExp) =>
  page.locator('.fixed.inset-0.z-50').filter({ has: page.getByRole('heading', { name: title }) });

const CONTROL = '*[self::input or self::select or self::textarea]';

/** The box to type in or pick from that goes with a label, inside it or right after it. */
export const field = (scope: Scope, label: string | RegExp) =>
  scope.locator('label').filter({ hasText: label }).first()
    .locator(`xpath=(.//${CONTROL} | ./following-sibling::${CONTROL} | ./following-sibling::*//${CONTROL})[1]`);

export const button = (scope: Scope, name: string | RegExp) => scope.getByRole('button', { name, exact: typeof name === 'string' });

/** A table row (or card) that holds this text. */
export const row = (scope: Scope, text: string | RegExp) => scope.getByRole('row').filter({ hasText: text });

/** The number card (KPI) with exactly this label. */
export const card = (page: Page, label: string) => page.locator(`div:has(> p:text-is("${label}"))`);

/** A titled box on the page: the closest frame around its heading. */
export const box = (page: Page, title: string | RegExp) => page.getByRole('heading', { name: title }).locator('xpath=ancestor::*[contains(@class,"rounded-")][1]');

/** A warning on the page with these words (Next keeps an empty alert of its own on every page). */
export const warning = (scope: Scope, words: string | RegExp) => scope.getByRole('alert').filter({ hasText: words });

/** Answers the browser's own confirm/prompt box, and keeps what it asked. */
export function answerBox(page: Page, reply?: string) {
  const asked: string[] = [];
  page.once('dialog', (box) => {
    asked.push(box.message());
    void box.accept(reply);
  });
  return asked;
}
