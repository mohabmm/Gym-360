import { test, expect } from '@playwright/test';
import { quietPlatform } from '../../../../flows/support/admin-data';
import { GYM, quietGym } from '../../../../flows/support/staff-data';
import { answerDifferences, serverRoute } from '../../../../test-support/server-contract';

/** The addresses the sites use most. The flow tests answer them; the server's C# records say how. */
const STAFF = [`${GYM}/members`, `${GYM}/trainers`, `${GYM}/check-ins`, `${GYM}/staff`, '/billing/payments', '/billing/plans', '/billing/package-templates', '/billing/packages'];
const SUPER_ADMIN = ['/gyms', '/gyms/pending', '/admin/users', '/admin/plans'];

const pretend: Record<string, unknown> = { ...quietGym(), ...quietPlatform() };

for (const address of [...STAFF, ...SUPER_ADMIN]) {
  test(`the pretend ${address.replace(GYM, '/gyms/…')} has exactly the server's fields`, () => {
    expect(answerDifferences(`GET ${address}`, pretend[`GET ${address}`])).toEqual([]);
  });
}

test('a field the server does not have, or one left out, is noticed', () => {
  const { shown, ...plan } = { ...(pretend['GET /admin/plans'] as object[])[0], shown: 1 } as Record<string, unknown>;
  expect(shown).toBe(1);
  expect(answerDifferences('GET /admin/plans', [{ ...plan, gymCount: 4 }])).toEqual(['data[0].gymCount is not sent by the server']);
  expect(answerDifferences('GET /admin/plans', [{ ...plan, code: undefined }])).toEqual([]);
  delete plan.code;
  expect(answerDifferences('GET /admin/plans', [plan])).toEqual(['data[0].code is missing']);
});

test('the pretend API answers with the status the server uses', () => {
  const statusOf = (key: string) => serverRoute(key).status;
  expect([`GET ${GYM}/members`, 'POST /billing/payments', `POST ${GYM}/check-in`, 'POST /billing/payments/p1/void', 'POST /scheduling/sessions/s1/reverse', 'PATCH /admin/security-settings', 'PUT /billing/plans/p1'].map(statusOf))
    .toEqual([200, 201, 201, 204, 204, 204, 200]);
  expect(() => statusOf('POST /gyms/g1/fly')).toThrow('The server has no address');
});
