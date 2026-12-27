/** The morning check of the database copy, run exactly as GitHub runs it, against a small server here. */
import { spawn } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { createServer } from 'node:http';
import type { AddressInfo } from 'node:net';
import path from 'node:path';
import { test, expect } from '@playwright/test';

const WORKFLOW = readFileSync(path.resolve(__dirname, '../../../../../.github/workflows/daily-backup-check.yml'), 'utf8');
const SCRIPT = WORKFLOW.split('        run: |\n')[1].replace(/^ {10}/gm, '');

type Answer = [status: number, body: string];

/** Gives the answers one after the other, the last one again and again, and tells how the check ended. */
async function check(answers: Answer[], tries = 3) {
  let asked = 0;
  const server = createServer((_, res) => {
    const [status, body] = answers[Math.min(asked++, answers.length - 1)];
    res.writeHead(status).end(body);
  });
  await new Promise<void>((ready) => server.listen(0, '127.0.0.1', ready));
  const address = `http://127.0.0.1:${(server.address() as AddressInfo).port}/health/backup`;
  if (answers.length === 0) server.close();
  const run = spawn('bash', ['-e', '-c', SCRIPT], { env: { PATH: process.env.PATH, ADDRESS: address, TRIES: `${tries}`, WAIT_SECONDS: '0' } as unknown as NodeJS.ProcessEnv });
  const code = await new Promise<number | null>((done) => run.on('close', done));
  server.close();
  return { passed: code === 0, asked };
}

test('a copy that was taken passes at once', async () => {
  expect(await check([[200, 'ok']])).toEqual({ passed: true, asked: 1 });
});

for (const [what, answer] of [['a missing copy', [503, 'late']], ['copies switched off', [503, 'off']], ['a page that is not the answer', [200, '<html>ok</html>']], ['an address that is gone', [404, '']]] as [string, Answer][]) {
  test(`${what} fails the check, after every try`, async () => {
    expect(await check([answer])).toEqual({ passed: false, asked: 3 });
  });
}

test('a server that does not answer fails the check', async () => {
  expect((await check([])).passed).toBe(false);
});

test('a server that is just being updated is given time', async () => {
  expect(await check([[502, 'Bad Gateway'], [200, 'ok']])).toEqual({ passed: true, asked: 2 });
});

test('it asks every morning after the copy counts as late, and before seven, on the clock in Cairo', () => {
  const [, minute, hour] = /cron: "(\d+) (\d+) \* \* \*"\n\s+timezone: "Africa\/Cairo"/.exec(WORKFLOW)!;
  const at = Number(hour) * 60 + Number(minute);
  expect(at > 5 * 60 + 30 && at < 7 * 60, `${hour}:${minute}`).toBe(true);
});
