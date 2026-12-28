import { expect, test } from '@playwright/test';
import { showFor } from '../show-for';

const realSetTimeout = globalThis.setTimeout;
test.afterEach(() => { globalThis.setTimeout = realSetTimeout; });

/** A clock the test moves by hand: a busy computer cannot make it run late. */
function handClock() {
  let now = 0;
  let waiting: { at: number; ring: () => void }[] = [];
  globalThis.setTimeout = ((ring: () => void, ms: number) => { waiting.push({ at: now + ms, ring }); }) as never;
  return (ms: number) => {
    now += ms;
    const due = waiting.filter((w) => w.at <= now);
    waiting = waiting.filter((w) => w.at > now);
    due.forEach((w) => w.ring());
  };
}

// On the features page the clock of "Saved." also took away the refusal that came after it.
test('a refusal that follows a success stays its full time on the screen', () => {
  const pass = handClock();
  let shown: { text: string } | null = null;
  const set = (next: unknown) => { shown = typeof next === 'function' ? next(shown) : (next as { text: string }); };
  showFor(set, { text: 'Saved.' }, 3000);
  pass(2000);
  showFor(set, { text: 'Refused' }, 5000);
  pass(4999);
  expect(shown).toEqual({ text: 'Refused' });
  pass(1);
  expect(shown).toBeNull();
});
