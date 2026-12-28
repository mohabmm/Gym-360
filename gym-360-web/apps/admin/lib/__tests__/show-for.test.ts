import { expect, test } from '@playwright/test';
import { showFor } from '../show-for';

const after = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

// On the features page the clock of "Saved." also took away the refusal that came after it.
test('a refusal that follows a success stays its full time on the screen', async () => {
  let shown: { text: string } | null = null;
  const set = (next: unknown) => { shown = typeof next === 'function' ? next(shown) : (next as { text: string }); };
  showFor(set, { text: 'Saved.' }, 40);
  await after(20);
  showFor(set, { text: 'Refused' }, 200);
  await after(60);
  expect(shown).toEqual({ text: 'Refused' });
  await after(200);
  expect(shown).toBeNull();
});
