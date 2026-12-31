import { fetchFromSite, pageNet } from './net-page';

/** The part of a next-auth session the calls need. */
export interface OpenSession {
  accessToken?: string;
  user?: { role?: string; gymId?: string };
}

/** The site did not say who is signed in. That is not "nobody": ask again later. */
export class SiteAway extends Error {
  constructor() {
    super('Gym 360 could not be reached. Try again in a moment.');
    this.name = 'SiteAway';
  }
}

let kept: OpenSession | null = null;

/** The session the page was opened with, to go on with while the site is away; null once signed out. */
export function keepSession(session: OpenSession | null) {
  kept = session;
}

/** The time written in the token, or NaN when it cannot be read. */
function endOf(token: string): number {
  try {
    return JSON.parse(atob(token.split('.')[1].replace(/-/g, '+').replace(/_/g, '/'))).exp * 1000;
  } catch {
    return NaN;
  }
}

const stillGood = (session: OpenSession | null) => Date.now() < endOf(session?.accessToken ?? '');

/** next-auth's own `getSession` gives null both for "signed out" and for "no answer"; here only the first is null. */
async function askSite(): Promise<OpenSession | null> {
  if (pageNet.now() === 'noNetwork' || pageNet.now() === 'noInternet') throw new SiteAway();
  const answer = await fetchFromSite('/api/auth/session', { headers: { 'Content-Type': 'application/json' } });
  if (!answer.ok) throw new SiteAway();
  const session = await answer.json();
  return session && Object.keys(session).length > 0 ? session : null;
}

let asking: Promise<OpenSession | null> | null = null;
let changing: Promise<unknown> = Promise.resolve();

/** Calls that leave together share one question to the site. */
function askOnce() {
  asking ??= askSite().finally(() => { asking = null; });
  return asking;
}

/**
 * Writes another session, as when an owner moves to their other gym. The site's answer to a question asked before
 * writes the old session back when it comes late: so what is on its way ends first, and new calls wait for the change.
 */
export function changeSession<T>(change: () => Promise<T>): Promise<T> {
  const changed = changing.then(() => asking).catch(() => null).then(change);
  changing = changed.catch(() => null);
  return changed;
}

/**
 * Who is signed in, asked anew each time: the page's own copy is not renewed while its tab stays open, so an hour
 * later its calls would be refused. That copy serves while the site is away (a new release takes a moment), as long
 * as it is good; after that this throws `SiteAway`, so that no call leaves without a token and comes back as "signed out".
 */
export async function sessionNow(): Promise<OpenSession | null> {
  await changing;
  try {
    kept = await askOnce();
  } catch {
    if (!stillGood(kept)) throw new SiteAway();
  }
  return kept;
}

export const currentAccessToken = async () => (await sessionNow())?.accessToken || null;
