import { test, expect } from '@playwright/test';
import apiClient from '../api-client';
import { existingLogin, hasNoEmail, loginMessage, loginWhatsApp, type LoginDetails } from '../login-details';
import { useGiveFirstPassword } from '../hooks/useFirstPassword';
import { ApiFailure, GYM, fakeNetwork, runMutation } from './support';

const GIVE = 'POST /identity/users/m1/first-password';
const MONA: LoginDetails = { name: 'Mona Ali', email: 'mona@x.com', phone: '0100 123 4567', password: 'own-pass', app: 'member' };

test('a new password is asked for that person and handed back once, with the email they sign in with', async () => {
  const sent = fakeNetwork(apiClient, { [GIVE]: { userId: 'm1', email: 'mona@x.com', initialPassword: 'own-pass' } });
  const { data, refreshed } = await runMutation(useGiveFirstPassword, { userId: 'm1' });
  expect(sent).toEqual([{ method: 'POST', url: '/identity/users/m1/first-password', body: {} }]);
  expect(data).toEqual({ email: 'mona@x.com', initialPassword: 'own-pass' });
  expect(refreshed).toEqual([['members', GYM], ['trainers', GYM]]);
});

test('someone who came with no email is sent with the one the desk typed', async () => {
  const sent = fakeNetwork(apiClient, { [GIVE]: { userId: 'm1', email: 'mona@x.com', initialPassword: 'own-pass' } });
  await runMutation(useGiveFirstPassword, { userId: 'm1', email: ' mona@x.com ' });
  expect(sent[0].body).toEqual({ email: 'mona@x.com' });
});

test("a refusal keeps the server's reason", async () => {
  fakeNetwork(apiClient, { [GIVE]: new ApiFailure(400, { errors: [{ code: 'User.EmailAlreadyExists', message: 'A user with this email already exists.' }] }) });
  await expect(runMutation(useGiveFirstPassword, { userId: 'm1', email: 'taken@x.com' })).rejects.toMatchObject({
    response: { data: { errors: [{ message: 'A user with this email already exists.' }] } },
  });
});

test('the message opens their own WhatsApp chat with the right app, their email and their password', () => {
  const link = new URL(loginWhatsApp(MONA)!);
  expect(link.origin + link.pathname).toBe('https://wa.me/201001234567');
  for (const part of ['أهلاً Mona', 'Gym-360/member/', 'mona@x.com', 'كلمة المرور: own-pass']) expect(link.searchParams.get('text')).toContain(part);
  expect(loginMessage({ ...MONA, app: 'coach' })).toContain('Gym-360/trainer/');
  expect(loginWhatsApp({ ...MONA, phone: undefined })).toBeNull();
});

test('someone who keeps their password is told so, not given one', () => {
  const message = loginMessage({ ...MONA, password: null });
  expect(message).toContain('ادخل بنفس كلمة المرور بتاعتك.');
  expect(message).not.toContain('null');
});

test("the server's stand-in addresses count as no email", () => {
  expect(['imported-7-abc@gymapp.local', '010@placeholder.gymapp.local', '', undefined].map(hasNoEmail)).toEqual([true, true, true, true]);
  expect(hasNoEmail('mona@x.com')).toBe(false);
});

// The lookup hides a stranger's email and family name: the desk sent "s***@x.com" for them to sign in with.
test('somebody who already had an account is told the email they really sign in with, and their number here', () => {
  const found = { firstName: 'Sara', lastName: 'M.', email: 's***@x.com', phone: '01005556667' };
  const login = existingLogin(found, { memberNumber: '0031', email: 'sara@x.com', firstName: 'Sara', lastName: 'Magdy' });
  expect(login).toEqual({ name: 'Sara Magdy', firstName: 'Sara', email: 'sara@x.com', phone: '01005556667', memberNumber: '0031', password: null, app: 'member' });
  expect(loginMessage(login)).toContain('sara@x.com');
});
