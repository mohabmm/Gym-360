import { test, expect } from '@playwright/test';
import { signOutFully } from '../sign-out';

/** A browser where `late` answers of a page still loading put the session back after a sign-out. */
function browser(late: number) {
  let signedIn = true;
  const steps: string[] = [];
  return {
    steps,
    signOut: async () => { steps.push('out'); signedIn = late-- > 0; },
    getSession: async () => { steps.push('check'); return signedIn ? { user: {} } : null; },
  };
}

test('signing out while the page is still loading really signs out, so the next person at the desk is not signed in', async () => {
  const pc = browser(1);
  await signOutFully(pc.signOut, pc.getSession);
  expect(pc.steps).toEqual(['out', 'check', 'out', 'check']);
});

test('a normal sign-out is done once, and it never loops for ever', async () => {
  const pc = browser(0);
  await signOutFully(pc.signOut, pc.getSession);
  expect(pc.steps).toEqual(['out', 'check']);
  const stuck = browser(99);
  await signOutFully(stuck.signOut, stuck.getSession);
  expect(stuck.steps.filter((s) => s === 'out')).toHaveLength(3);
});
