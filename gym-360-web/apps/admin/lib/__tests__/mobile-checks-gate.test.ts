/** The two small scripts that let a merge wait for the phone apps' checks, run exactly as GitHub runs them. */
import { execFileSync, spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { test, expect } from '@playwright/test';

const WORKFLOW = readFileSync(path.resolve(__dirname, '../../../../../.github/workflows/mobile-checks.yml'), 'utf8');

/** What GitHub runs in the step of this name. */
function script(step: string) {
  const [, body] = WORKFLOW.split(`- name: ${step}\n`)[1].split('        run: |\n');
  return body.split(/\n(?! {10}|\n)/)[0].replace(/^ {10}/gm, '');
}

const bash = (step: string, env: Record<string, string>, cwd = '/') =>
  spawnSync('bash', ['-e', '-c', script(step)], { cwd, env: { PATH: process.env.PATH, ...env } as unknown as NodeJS.ProcessEnv }).status;

test.describe('were the phone apps touched?', () => {
  let repo = '';
  const git = (...args: string[]) => execFileSync('git', ['-c', 'user.name=t', '-c', 'user.email=t@t', ...args], { cwd: repo });
  const commit = (file: string) => {
    mkdirSync(path.dirname(path.join(repo, file)), { recursive: true });
    writeFileSync(path.join(repo, file), file);
    git('add', '-A');
    git('commit', '-qm', file);
  };
  /** The answer for a pull request that changes this file, merged as GitHub merges it to test it. */
  const answer = (file: string, event = 'pull_request') => {
    git('checkout', '-qb', 'change');
    commit(file);
    git('checkout', '-q', 'develop');
    commit('gymapp-mobile/someone-elses.dart');
    git('merge', '-q', '--no-ff', '-m', 'merge', 'change');
    const output = path.join(repo, 'output');
    bash('Look at the changed files', { EVENT: event, GITHUB_OUTPUT: output }, repo);
    return readFileSync(output, 'utf8').trim();
  };

  test.beforeEach(() => {
    repo = mkdtempSync(path.join(tmpdir(), 'gate-'));
    git('init', '-qb', 'develop');
    commit('README.md');
  });
  test.afterEach(() => rmSync(repo, { recursive: true, force: true }));

  test('a phone app file: yes', () => expect(answer('gymapp-mobile/apps/a.dart')).toBe('mobile=true'));
  test('these checks themselves: yes', () => expect(answer('.github/workflows/mobile-checks.yml')).toBe('mobile=true'));
  test('only the server, while others changed the apps on develop: no', () => expect(answer('src/a.cs')).toBe('mobile=false'));
  test('a file that only looks like one: no', () => expect(answer('docs/gymapp-mobile/a.md')).toBe('mobile=false'));
  test('not a pull request: always yes', () => expect(answer('src/a.cs', 'push')).toBe('mobile=true'));

  test('a history that cannot be read fails, so nothing is let through unseen', () => {
    rmSync(path.join(repo, '.git'), { recursive: true });
    expect(bash('Look at the changed files', { EVENT: 'pull_request', GITHUB_OUTPUT: path.join(repo, 'output') }, repo)).not.toBe(0);
  });
});

test.describe('may it be merged?', () => {
  const passes = (LOOKED: string, MOBILE: string, CORE: string, APPS: string) =>
    bash('Every phone check passed, or none was needed', { LOOKED, MOBILE, CORE, APPS }) === 0;

  test('all passed', () => expect(passes('success', 'true', 'success', 'success')).toBe(true));
  test('no phone file changed', () => expect(passes('success', 'false', 'skipped', 'skipped')).toBe(true));

  for (const bad of ['failure', 'cancelled', 'skipped', '']) {
    test(`apps "${bad}"`, () => expect(passes('success', 'true', 'success', bad)).toBe(false));
    test(`shared package "${bad}"`, () => expect(passes('success', 'true', bad, 'success')).toBe(false));
    test(`the look at the files "${bad}"`, () => expect(passes(bad, '', 'skipped', 'skipped')).toBe(false));
  }
});

test('it runs on every pull request, and its answer is never skipped', () => {
  const pullRequest = WORKFLOW.split('  pull_request:\n')[1].split('  push:\n')[0];
  expect(pullRequest).not.toContain('paths');
  expect(WORKFLOW).toMatch(/name: Mobile apps\n\s+if: always\(\)\n\s+needs: \[changes, core, app\]/);
});
