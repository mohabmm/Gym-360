import type { Locale } from './locale';
import { SITE_AWAY } from './log-in';
import { fetchFromSite, noteNet, type CallOutcome } from './net-page';
import { netText } from './net-text';
import { failureWords } from './server-refusal';

/** The words for a sign-in that got no answer. */
async function noAnswerWords(locale: Locale) {
  const failed: CallOutcome = {};
  await noteNet(failed);
  return failed.net === 'online' ? netText.of(locale).siteAway : failureWords(failed, locale);
}

/**
 * Why nobody can sign in at this moment, or undefined when they can. Asked before next-auth is: when the site does
 * not answer, next-auth leaves the page for one of its own, which with no net is the browser's "no internet" page,
 * and the email and password typed are gone.
 */
export async function whyNoSignIn(locale: Locale) {
  const site = await fetchFromSite('/api/auth/providers', { cache: 'no-store' }).catch(() => null);
  return site?.ok ? undefined : noAnswerWords(locale);
}

/** The words for a sign-in that the site took and Gym 360 behind it did not answer; undefined for any other refusal. */
export const siteAwayWords = async (refusal: string, locale: Locale) => (refusal === SITE_AWAY ? noAnswerWords(locale) : undefined);
