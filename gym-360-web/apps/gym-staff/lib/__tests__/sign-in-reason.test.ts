import { test, expect } from '@playwright/test';
import { SITE_AWAY } from '@gym360/ui/lib/log-in';
import { loginWords } from '../login-text';
import { NOT_STAFF, signInReason } from '../sign-in-reason';

test('the right password of a member, a coach or the platform team says "not this site", not "wrong password"', () => {
  expect(signInReason(NOT_STAFF, loginWords.ar, 'ar')).toBe(loginWords.ar.notStaff);
  expect(signInReason('CredentialsSignin', loginWords.ar, 'ar')).toBe(loginWords.ar.wrong);
  expect(loginWords.ar.notStaff).not.toBe(loginWords.ar.wrong);
});

test('a server that is away says so, and an unknown reason is never shown in English on an Arabic page', () => {
  expect(signInReason(SITE_AWAY, loginWords.ar, 'ar')).toBe(loginWords.ar.away);
  expect(signInReason('Some new refusal', loginWords.ar, 'ar')).not.toMatch(/[A-Za-z]/);
});
