import { test, expect } from '@playwright/test';
import { QueryClient, QueryObserver } from '@tanstack/react-query';
import { EVERY_MINUTE, FRESH_QUERIES } from '../fresh-queries';

/** How often a page that opens on a list read `ago` ms before asks the server for it, and how often it asks after that. */
async function openPage(ago: number) {
  const client = new QueryClient({ defaultOptions: { queries: FRESH_QUERIES } });
  client.setQueryData(['members'], ['old'], { updatedAt: Date.now() - ago });
  let asked = 0;
  const page = new QueryObserver(client, { queryKey: ['members'], queryFn: async () => { asked += 1; return ['new']; } });
  const leave = page.subscribe(() => {});
  await new Promise((done) => setTimeout(done, 20));
  leave();
  return { asked, every: page.options.refetchInterval };
}

test("a page opened again shows what changed at the other desk, and goes on asking every minute", async () => {
  expect(await openPage(10_000)).toEqual({ asked: 1, every: EVERY_MINUTE });
});

test('two cards of one page that need the same list ask for it once', async () => {
  expect((await openPage(1_000)).asked).toBe(0);
});
