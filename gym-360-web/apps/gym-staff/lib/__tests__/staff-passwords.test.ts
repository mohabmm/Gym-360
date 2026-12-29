import { test, expect } from '@playwright/test';
import type { StaffSubRole } from '@gym360/ui';
import { whereToGetAnother } from '../login-details';
import { loginWords } from '../login-text';
import { mayGivePassword } from '../staff-passwords';

const JOBS: StaffSubRole[] = ['owner', 'manager', 'receptionist'];
const helps = (staffSubRole: StaffSubRole | undefined) => JOBS.filter((job) => mayGivePassword({ userId: 'me', staffSubRole }, { userId: 'u2', staffSubRole: job }));

test('the owner helps all the staff, a manager only reception, and reception nobody', () => {
  expect(helps('owner')).toEqual(JOBS);
  expect(helps('manager')).toEqual(['receptionist']);
  expect(helps('receptionist')).toEqual([]);
  expect(helps(undefined)).toEqual([]);
});

test('nobody has the button next to their own name, or next to someone without an account', () => {
  expect(mayGivePassword({ userId: 'me', staffSubRole: 'owner' }, { userId: 'me', staffSubRole: 'manager' })).toBe(false);
  expect(mayGivePassword({ staffSubRole: 'owner' }, { userId: '', staffSubRole: 'manager' })).toBe(false);
});

test('the window with a password says where another one comes from', () => {
  expect(whereToGetAnother('staff', loginWords.en)).toContain('the owner');
  expect(whereToGetAnother('member', loginWords.en)).toContain('their page');
});
