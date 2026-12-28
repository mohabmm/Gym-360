import { test, expect } from '@playwright/test';
import { isAdminFormComplete } from '../../components/settings/use-settings-actions';

const RANA = { firstName: 'Rana', lastName: 'Said', email: 'rana@x.com', password: 'for-rana-1' };

// Left blank, the server made up a password and told nobody: the new admin could never sign in.
test('a platform admin is added only with a password somebody can give them', () => {
  expect(isAdminFormComplete(RANA)).toBe(true);
  for (const password of ['', '        ', 'short']) expect(isAdminFormComplete({ ...RANA, password })).toBe(false);
  for (const field of ['firstName', 'lastName', 'email']) expect(isAdminFormComplete({ ...RANA, [field]: ' ' })).toBe(false);
});
