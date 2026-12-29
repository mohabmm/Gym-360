import { expect, test } from '@playwright/test';
import { failureWords, noConnectionWords, refusalWords } from '../server-refusal';

const refused = (status: number, code: string, message: string) => ({ response: { status, data: { errors: [{ code, message }] } } });

test('an English page shows what the server said', () => {
  expect(failureWords(refused(409, 'Billing.Trial.AlreadyExists', 'This trainee already had a free trial.'), 'en')).toBe('This trainee already had a free trial.');
});

test('an Arabic page never shows an English reason, known or not', () => {
  const answers = [
    refused(409, 'Billing.Trial.AlreadyExists', 'This trainee already had a free trial.'),
    refused(400, 'Training.TrainingPlan.Invalid', '"Bench": the video link must be a web address.'),
    refused(400, 'VALIDATION_ERROR', "'Name' must not be empty."),
    refused(403, 'FEATURE_DISABLED:pt.packages', 'This feature is off.'),
    refused(503, '', 'Service Unavailable'),
    refused(409, 'Something.New', 'A sentence nobody translated.'),
  ].map((e) => failureWords(e, 'ar'));
  for (const words of answers) expect(words).toMatch(/[\u0600-\u06FF]/);
  expect(answers[0]).toContain('التجربة مرة واحدة');
  expect(answers[1]).toBe('«Bench»: رابط الفيديو لازم يكون عنوان موقع يبدأ بـ https.');
  expect(answers.slice(2).join(' ')).not.toMatch(/must not|Unavailable|nobody/);
});

// WA-12: the desk read "the details are not right" and had to guess which of the five boxes it was.
test('a wrong box is named: the phone, the email or the name', () => {
  const said = (message: string) => failureWords(refused(400, 'VALIDATION_ERROR', message), 'ar');
  expect(said('Phone number is too short.')).toContain('رقم التليفون مش صحيح');
  expect(said('A valid email address is required.')).toContain('الإيميل مش صحيح');
  expect(said('First name cannot exceed 100 characters.')).toContain('الاسم طويل');
});

test('a reason the server already gives in Arabic stays', () => {
  expect(refusalWords({ status: 400, message: 'اكتب السبب' }, 'ar')).toBe('اكتب السبب');
});

test('no connection says so in words, not "Network Error"; an error of the page itself says nothing here', () => {
  for (const code of ['ERR_NETWORK', 'ECONNABORTED']) expect(failureWords({ code, message: 'Network Error' }, 'en')).toBe(noConnectionWords('en'));
  expect(failureWords({ code: 'ERR_NETWORK' }, 'ar')).toBe(noConnectionWords('ar'));
  expect(failureWords(new Error('No gym selected.'), 'ar')).toBeUndefined();
  expect(failureWords(refused(404, '', ''), 'en')).toBeUndefined();
});
