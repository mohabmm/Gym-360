import { test, expect } from '@playwright/test';
import type { AdminUser } from '@gym360/ui';
import { mayGetNewPassword } from '../owner-password';

const person = (role: AdminUser['role'], status: AdminUser['status'] = 'active') => ({ role, status });

test('a gym owner who forgot their password gets a new one from the super admin, and from no other admin', () => {
  expect(mayGetNewPassword(person('gym_owner'), 'super_admin')).toBe(true);
  for (const role of ['admin', 'support', 'analyst', undefined] as const) expect(mayGetNewPassword(person('gym_owner'), role)).toBe(false);
});

test('nobody else has the button: their gym helps them; a suspended owner is activated first', () => {
  for (const role of ['gym_staff', 'trainer', 'trainee', 'platform_admin'] as const) expect(mayGetNewPassword(person(role), 'super_admin')).toBe(false);
  expect(mayGetNewPassword(person('gym_owner', 'suspended'), 'super_admin')).toBe(false);
});
