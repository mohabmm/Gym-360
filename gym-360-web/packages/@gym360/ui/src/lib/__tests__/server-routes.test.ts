/** Every address the two sites call must exist on the server, with the same method. */
import { test, expect } from '@playwright/test';
import { calledFrom, fits, servedAddresses } from '../../../../../../test-support/addresses-called';

test('every address the sites call exists on the server', () => {
  const served = servedAddresses();
  const called = calledFrom('apps/gym-staff', 'apps/admin', 'packages/@gym360/ui/src');
  expect(new Set(served).size).toBeGreaterThan(250);
  expect(called.length).toBeGreaterThan(90);
  expect(called.filter((call) => !served.some((route) => fits(route, call))).sort()).toEqual([]);
});
