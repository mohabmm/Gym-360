import { test, expect } from '@playwright/test';
import { SITE_AWAY } from '../log-in';
import { siteAwayWords, whyNoSignIn } from '../sign-in-here';

const AWAY = 'مش قادرين نوصل لجيم 360 دلوقتي. جرّب تاني بعد شوية.';

/** The site answers whether it is there with this, or not at all. */
async function whenSite(answer: Response | Error) {
  const real = globalThis.fetch;
  globalThis.fetch = (async () => { if (answer instanceof Error) throw answer; return answer; }) as typeof fetch;
  try {
    return await whyNoSignIn('ar');
  } finally {
    globalThis.fetch = real;
  }
}

test('nobody is sent to sign in at a site that is not there: they are told, on the same page', async () => {
  expect(await whenSite(new TypeError('Failed to fetch'))).toBe(AWAY);
  expect(await whenSite(new Response('Bad Gateway', { status: 502 }))).toBe(AWAY);
  expect(await whenSite(new Response('{}'))).toBeUndefined();
});

// The super admin's Arabic page said it in English.
test('Gym 360 not answering behind the site is told in the language of the page; a wrong password is not that', async () => {
  expect(await siteAwayWords(SITE_AWAY, 'ar')).toBe(AWAY);
  expect(await siteAwayWords('CredentialsSignin', 'ar')).toBeUndefined();
});
