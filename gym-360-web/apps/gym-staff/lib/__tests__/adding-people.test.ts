import { test, expect } from '@playwright/test';
import { memberProblem } from '../../components/members/AddMemberModal';
import { staffProblem } from '../../components/staff/AddStaffModal';
import { loginMessage, loginWhatsApp } from '../login-details';
import { memberWords } from '../members-text';
import { fullName } from '../person-name';
import { staffWords } from '../staff-text';

const LOGIN = { name: 'عبد الرحمن محمد', firstName: 'عبد الرحمن', email: 'a@x.com', phone: '٠١٥٠١٢٣٤٥٦٧', password: 'x', app: 'member' as const };

test('«عبد الرحمن» is greeted by his whole first name', () => {
  expect(loginMessage(LOGIN)).toMatch(/^أهلاً عبد الرحمن،/);
});

test('a phone typed in Arabic digits still gets the WhatsApp button', () => {
  expect(loginWhatsApp(LOGIN)).toContain('https://wa.me/201501234567?text=');
  expect(loginWhatsApp({ ...LOGIN, phone: '' })).toBeNull();
});

test('a name is shown once and tidy, also when there is only one', () => {
  expect(fullName({ firstName: ' دينا ', lastName: '' })).toBe('دينا');
  expect(fullName({ firstName: 'عبد  الرحمن', lastName: ' محمد' })).toBe('عبد الرحمن محمد');
});

test('a member needs a first name, a phone and an email; the family name may stay empty', () => {
  const t = memberWords.en;
  const dina = { firstName: 'دينا', lastName: '', phone: '0100', email: 'd@x.com', section: 'Womens', nationalId: '' };
  expect(memberProblem(dina, t)).toBeNull();
  expect(memberProblem({ ...dina, firstName: ' ' }, t)).toBe(t.needsName);
  expect(memberProblem({ ...dina, email: 'd@x' }, t)).toBe(t.needsEmail);
  expect(memberProblem({ ...dina, nationalId: '123' }, t)).toBe(t.needsNationalId);
});

test('a colleague needs a first name and an email they can sign in with', () => {
  const t = staffWords.en;
  const nada = { firstName: 'Nada', lastName: '', phone: '', email: 'n@x.com', role: 'manager' };
  expect(staffProblem(nada, t)).toBeNull();
  expect(staffProblem({ ...nada, firstName: '' }, t)).toBe(t.needsName);
  expect(staffProblem({ ...nada, email: 'nada' }, t)).toBe(t.needsEmail);
});
