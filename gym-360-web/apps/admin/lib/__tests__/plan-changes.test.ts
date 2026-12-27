import { test, expect } from '@playwright/test';
import type { PlanChangeLog } from '@gym360/ui';
import { planChangeLine } from '../plan-changes';

const NAMES = {
  gyms: [{ id: 'g1', name: 'Gold House' }], plans: [{ id: 'p1', name: 'Starter' }, { id: 'p2', name: 'Pro' }],
  features: [{ id: 'f1', name: 'Data import' }], people: [{ id: 'u1', name: 'Head Admin' }],
};
const LOG: PlanChangeLog = { id: 'x', gymId: 'g1', changeType: 'PlanChanged', entityId: 's1', oldValue: 'p1', newValue: 'p2', reason: 'Growing', changedBy: 'u1', changedAt: '2026-12-20T10:00:00Z' };
const line = (extra: Partial<PlanChangeLog>) => planChangeLine({ ...LOG, ...extra }, NAMES);

// The server keeps ids; the table read names nobody sent, so gym, plans and person were all blank.
test('a gym moved to another plan: which gym, from what to what, by whom and why', () => {
  expect(line({})).toMatchObject({ gym: 'Gold House', what: 'Plan', from: 'Starter', to: 'Pro', by: 'Head Admin', reason: 'Growing' });
});

test('a feature forced on or off for a gym is named', () => {
  const forced = { changeType: 'FeatureOverrideSet', entityId: 'f1', oldValue: null, reason: null };
  expect(line({ ...forced, newValue: 'True' })).toMatchObject({ what: 'Data import', from: '—', to: 'Force ON', reason: '—' });
  expect(line({ ...forced, newValue: 'False' }).to).toBe('Force OFF');
});

test('a publish touches all gyms; a plan deleted since still leaves its id', () => {
  expect(line({ changeType: 'Deploy', gymId: null, oldValue: null, newValue: 'all' })).toMatchObject({ gym: 'All gyms', what: 'Deploy', from: '—', to: 'all' });
  expect(line({ oldValue: 'gone' }).from).toBe('gone');
});
