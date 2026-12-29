import { test, expect } from '@playwright/test';
import { gymProblem, isCallable } from '../gym-profile';
import { settingsWords } from '../settings-text';

const t = settingsWords.en;
const gym = { name: 'First', phone: '01012345678', email: 'g@x.com', website: '' };

test("the gym's name cannot be saved empty, and a phone nobody can call is not taken", () => {
  expect(gymProblem(gym, t)).toBeNull();
  expect(gymProblem({ ...gym, name: '  ' }, t)).toBe(t.needsName);
  expect(gymProblem({ ...gym, phone: 'abc' }, t)).toBe(t.badPhone);
  expect(gymProblem({ ...gym, phone: '' }, t)).toBe(t.badPhone);
  expect(gymProblem({ ...gym, email: '' }, t)).toBe(t.needsEmail);
});

test('a gym that wrote nothing about how to reach it can still save its name', () => {
  expect(gymProblem({ name: 'First', phone: '', email: '', website: '' }, t)).toBeNull();
});

test('the street and the city go together: the server takes no half of an address', () => {
  expect(gymProblem({ ...gym, street: '9 El Tahrir', city: '' }, t)).toBe(t.needsAddress);
  expect(gymProblem({ ...gym, street: '9 El Tahrir', city: 'Giza' }, t)).toBeNull();
});

test('a mobile, a landline, a hotline and Arabic digits can all be called', () => {
  for (const phone of ['01012345678', '+20 101 234 5678', '(02) 2345-6789', '19123', '٠١٠١٢٣٤٥٦٧٨']) expect(isCallable(phone), phone).toBe(true);
  for (const phone of ['1234', '0101234567x', '0101234567890123']) expect(isCallable(phone), phone).toBe(false);
});
