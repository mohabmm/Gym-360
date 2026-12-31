import { expect, test } from '@playwright/test';
import { pagesWaitForNet } from '../net-navigation';

const PAGE = { headers: { RSC: '1', 'Next-Url': '/members' } };
const NO_NET = new TypeError('Failed to fetch');

/** A net that fails or answers in the order given, and lets waiting pages through when `back` is called. */
function site(...outcomes: (Error | Response)[]) {
  const asked: string[] = [];
  let back = () => {};
  const online = () => new Promise<void>((through) => { back = through; });
  const real = (async (input: string) => {
    asked.push(input);
    const outcome = outcomes.shift()!;
    if (outcome instanceof Error) throw outcome;
    return outcome;
  }) as typeof fetch;
  return { asked, fetch: pagesWaitForNet(real, online), back: () => back() };
}

const soon = () => new Promise((done) => { setTimeout(done, 5); });

for (const [name, outcome] of [['with no net', NO_NET], ['while the proxy answers in its place', new Response('404 page not found', { status: 404, headers: { 'Content-Type': 'text/plain; charset=utf-8' } })], ['while the site is started again', new Response('Bad Gateway', { status: 502 })]] as const) {
  test(`${name}, a pressed page waits and then opens`, async () => {
    const { asked, fetch, back } = site(outcome, new Response('page'));
    let opened = '';
    const opening = fetch('/billing', PAGE).then(async (answer) => { opened = await answer.text(); });
    await soon();
    expect([asked, opened]).toEqual([['/billing'], '']);
    back();
    await opening;
    expect([asked, opened]).toEqual([['/billing', '/billing'], 'page']);
  });
}

test('anything else fails at once: whoever pressed Save is told now', async () => {
  const { fetch } = site(NO_NET);
  await expect(fetch('/api/select-gym', { method: 'POST' })).rejects.toBe(NO_NET);
});

test('a page that is not there is an answer', async () => {
  const { fetch } = site(new Response('', { status: 404, headers: { 'Content-Type': 'text/x-component' } }));
  expect((await fetch('/nowhere', PAGE)).status).toBe(404);
});

test('a page nobody waits for any more is let go', async () => {
  const { asked, fetch } = site(NO_NET);
  await expect(fetch('/billing', { ...PAGE, signal: AbortSignal.abort() })).rejects.toThrow();
  expect(asked).toEqual(['/billing']);
});
