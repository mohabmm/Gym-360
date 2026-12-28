import { test, expect } from '@playwright/test';
import { gymsOf } from '../hooks/useGymSwitch';

const GOLD = { gymId: 'g1', name: 'Gold House', slug: 'gold', schemaPrefix: 'g1_' };

test('an owner chooses between the gyms they own; the desk has the one they work at', () => {
  const owner = { role: 'gym_owner', gymId: 'g1', gymName: 'Gold House', ownedGyms: [GOLD, { ...GOLD, gymId: 'g2', name: 'Silver House' }] };
  expect(gymsOf(owner).map((g) => [g.id, g.name, g.role])).toEqual([['g1', 'Gold House', 'Owner'], ['g2', 'Silver House', 'Owner']]);
  expect(gymsOf({ role: 'gym_staff', gymId: 'g1', gymName: 'Gold House' }).map((g) => [g.id, g.name, g.role])).toEqual([['g1', 'Gold House', 'Staff']]);
});

test('nobody signed in, or somebody whose gym is gone, has no gym to show', () => {
  expect(gymsOf(undefined)).toEqual([]);
  expect(gymsOf({ role: 'gym_staff', gymId: '', gymName: '' })).toEqual([]);
  expect(gymsOf({ role: 'gym_owner', gymId: '', gymName: '' })).toEqual([]);
});
