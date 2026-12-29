import { test, expect } from '@playwright/test';
import { createElement } from 'react';
import { WhileGymRuns } from '../../components/SuspendedGym';
import apiClient from '../api-client';
import { siteWords } from '../site-text';
import { drawPage } from '../../../../test-support/page';
import { ApiFailure, GYM, fakeNetwork } from './support';

const page = async (gym: unknown) => {
  fakeNetwork(apiClient, { [`GET /gyms/${GYM}`]: gym });
  return drawPage(WhileGymRuns, { gymName: 'First', children: createElement('p', null, 'THE PAGE') });
};

test('the staff of a suspended gym see that it is suspended and whom to call, not the page', async () => {
  const html = await page({ id: GYM, name: 'First', status: 'Suspended' });
  expect(html).toContain(siteWords.ar.suspendedTitle);
  expect(html).toContain('tel:+201156039209');
  expect(html).toContain('https://wa.me/201156039209?text=');
  expect(html).not.toContain('THE PAGE');
});

test('a closed gym says closed', async () => {
  expect(await page({ id: GYM, name: 'First', status: 'Terminated' })).toContain(siteWords.ar.closedTitle);
});

test('a running gym works, and a server that does not answer shuts nobody out', async () => {
  expect(await page({ id: GYM, name: 'First', status: 'Active' })).toContain('THE PAGE');
  expect(await page(new ApiFailure(500))).toContain('THE PAGE');
});
