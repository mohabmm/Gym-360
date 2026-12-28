import { test, expect } from '@playwright/test';
import { apiClient } from '@gym360/ui';
import { fakeNetwork, runQuery } from '../../../../test-support/hooks';
import { backupWarning } from '../backup-text';
import { useBackupStatus } from '../hooks/use-backup-status';

const TAKEN = '2027-01-08T01:30:00Z';

test('a good day, and an answer still on its way, warn about nothing', () => {
  expect([backupWarning({ state: 'ok', lastGoodCopyAt: TAKEN }, 'ar'), backupWarning(undefined, 'ar')]).toEqual([null, null]);
});

test('a missing copy says so with the time of the last good one, in Cairo', () => {
  expect(backupWarning({ state: 'late', lastGoodCopyAt: TAKEN }, 'en')).toEqual({
    title: 'Today’s copy of the database was not taken', detail: expect.stringMatching(/8 Jan 2027.*03:30/),
  });
  expect(backupWarning({ state: 'late', lastGoodCopyAt: TAKEN }, 'ar')!.title).toContain('ما اتاخدتش');
});

test('copies that are switched off, or were never taken, are told apart from a late one', () => {
  expect(backupWarning({ state: 'off', lastGoodCopyAt: null }, 'en')).toEqual({ title: 'The daily copy of the database is switched off', detail: 'There is no copy yet.' });
});

test('a state that cannot be read is not taken for a good day', () => {
  expect(backupWarning('unreadable', 'en')!.title).toBe('The state of the daily database copy could not be read');
});

test('the state is read from the server', async () => {
  const sent = fakeNetwork(apiClient, { 'GET /admin/backup-status': { state: 'late', lastGoodCopyAt: null } });
  expect((await runQuery(useBackupStatus)).data).toMatchObject({ data: { state: 'late', lastGoodCopyAt: null } });
  expect(sent).toEqual([{ method: 'GET', url: '/admin/backup-status' }]);
});
