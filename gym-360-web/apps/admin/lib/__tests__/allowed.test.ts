import { readFileSync } from 'node:fs';
import path from 'node:path';
import { test, expect } from '@playwright/test';
import { calledFrom, fits } from '../../../../test-support/addresses-called';

/** What the server really answered each kind of person, kept by its own tests: "GET /api/v1/gyms/{gymId:guid}: 401 403 … 200". */
const APPROVED = path.resolve(__dirname, '../../../../../tests/GymApp.Tests.Integration/Access/Approved');

function refusedToTheSuperAdmin() {
  const lines = ['reading.txt', 'changing.txt'].flatMap((file) => readFileSync(path.join(APPROVED, file), 'utf8').split('\n').slice(1));
  return lines.filter((line) => /(401|403)\*?$/.test(line.trim())).map((line) => line.replace('/api/v1', '').replace(/: 401.*$/, '').replace(/\{[^}]*\}/g, '*'));
}

// Decide first: a gym's payments carry its clients' names, and the server keeps them from the platform's own people.
const WAITING_FOR_A_DECISION = ['GET /billing/payments'];

test('the super admin site calls nothing the server refuses to the super admin', () => {
  const refused = refusedToTheSuperAdmin();
  expect(refused.length).toBeGreaterThan(20);
  expect(calledFrom('apps/admin').filter((call) => refused.some((route) => fits(route, call)))).toEqual(WAITING_FOR_A_DECISION);
});
