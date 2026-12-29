import { test, expect } from '@playwright/test';
import { memberSheet } from '../member-export';
import { filterRoster, trainingByMember, type RosterFilters } from '../member-training';
import { memberWords } from '../members-text';
import { addressOf, placeFrom } from '../hooks/useMembersList';

const PLACE = { page: 3, search: 'علي', status: 'all', section: 'Womens', training: 'finishing' as const };

test("coming back from a member's page finds the same search, filter and page", () => {
  expect(placeFrom(new URLSearchParams(addressOf(PLACE)))).toEqual(PLACE);
  expect(addressOf({ page: 1, search: '', status: 'all', section: 'all', training: 'all' })).toBe('');
});

test('an address somebody typed wrong opens the plain list', () => {
  expect(placeFrom(new URLSearchParams('page=-4'))).toMatchObject({ page: 1, search: '' });
  expect(placeFrom(new URLSearchParams('page=x')).page).toBe(1);
});

const pkg = (extra: object) => ({ id: 'k', trainerName: 'Karim', memberId: 'm1', remaining: 2, total: 10, totalPrice: 2000, paidAmount: 500, isPaid: false, ...extra }) as never;
const person = (id: string, extra: object = {}) => ({ id, name: `Member ${id}`, email: `${id}@x.com`, phone: '01001234567', status: 'active', section: 'Mens', joinDate: '2026-12-01T09:00:00Z', ...extra }) as never;
const training = trainingByMember([pkg({}), pkg({ memberId: 'm2', remaining: 8 }), pkg({ memberId: 'm4', remaining: 3, total: 3 })], [pkg({})]);
const find = (filters: Partial<RosterFilters>) =>
  filterRoster([person('m1'), person('m2'), person('m3', { name: 'سارة أحمد', phone: '01119998887' }), person('m4')], training, { search: '', status: 'all', section: 'all', training: 'all', ...filters }).map((m) => m.id);

test('the desk sees who trains with whom, what is left and who still owes', () => {
  expect(training.get('m1')).toEqual({ coach: 'Karim', sessionsLeft: 2, sessionsBought: 10, owes: 1500 });
  expect(find({ training: 'owes' })).toEqual(['m1']);
  expect(find({ training: 'none' })).toEqual(['m3']);
  expect(find({ training: 'training' })).toEqual(['m1', 'm4', 'm2']);
});

test('"finishing soon" is who has a few left of a bigger package, not a small one just sold', () => {
  expect(find({ training: 'finishing' })).toEqual(['m1']);
});

test('a name is found however it is spelled, a phone also in Arabic digits', () => {
  expect(find({ search: 'ساره احمد' })).toEqual(['m3']);
  expect(find({ search: '٠١١١٩٩٩' })).toEqual(['m3']);
  expect(find({ search: 'nobody' })).toEqual([]);
});

test('the exported list has every member, their coach and what they still owe', () => {
  const [head, first, second] = memberSheet([person('m1'), person('m3')], training, memberWords.en);
  expect(head).toHaveLength(first.length);
  expect(first.slice(0, 7)).toEqual(['Member m1', '01001234567', 'm1@x.com', "Men's", 'Karim', 2, 1500]);
  expect(second.slice(4, 7)).toEqual(['', 0, 0]);
});
