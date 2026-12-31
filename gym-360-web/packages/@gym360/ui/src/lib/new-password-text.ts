'use client';

import { useDocumentLocale } from '../hooks/use-document-locale';
import type { StaffSubRole } from '../types';
import type { PasswordProblem } from './new-password';

/** Whose account it is: that decides who can give them a new password. */
export type AccountJob = StaffSubRole | 'platform_admin';

const TEXT = {
  en: {
    title: 'Choose a new password',
    why: 'Other people know the password you signed in with. Choose one only you know.',
    changeTitle: 'Change password',
    current: 'Current password',
    next: 'New password',
    again: 'Type it again',
    save: 'Save',
    saving: 'Saving…',
    skip: 'Skip',
    later: 'You can change it later from the key at the top of the page.',
    back: 'Back',
    ok: 'OK',
    signOut: 'Sign out',
    done: 'Your password is changed. Any other device with your account open has to sign in with it.',
    // Who above them can give a new one (the server's rule: PasswordReach). Nobody gives a platform admin one.
    askForNew: {
      receptionist: 'If you forgot it, ask your manager or the owner for a new one.',
      manager: 'If you forgot it, ask the owner for a new one.',
      owner: 'If you forgot it, ask the Gym 360 team for a new one.',
      platform_admin: '',
    } satisfies Record<AccountJob, string>,
    problems: {
      noCurrent: 'Type your current password',
      short: 'At least 8 characters',
      unchanged: 'Choose one that is not the current one',
      mismatch: 'The two are not the same',
      wrongCurrent: 'The current password is not right.',
      shared: 'This is the password everybody starts with. Choose one only you know.',
      weak: 'The new password is too weak. Choose a longer one.',
      signedOut: 'You were signed out. Sign in and try again.',
      noNet: 'No internet. Connect and try again.',
      failed: 'Could not change the password. Try again.',
    } satisfies Record<PasswordProblem, string>,
  },
  ar: {
    title: 'اختار كلمة مرور جديدة',
    why: 'كلمة المرور اللي دخلت بيها فيه غيرك عارفها. اختار واحدة انت بس اللي عارفها.',
    changeTitle: 'تغيير كلمة المرور',
    current: 'كلمة المرور الحالية',
    next: 'كلمة المرور الجديدة',
    again: 'اكتبها تاني',
    save: 'حفظ',
    saving: 'جاري الحفظ…',
    skip: 'تخطي',
    later: 'تقدر تغيّرها بعدين من علامة المفتاح فوق في الصفحة.',
    back: 'رجوع',
    ok: 'تمام',
    signOut: 'تسجيل الخروج',
    done: 'كلمة المرور اتغيّرت. أي جهاز تاني كان مفتوح بحسابك هيحتاج يسجّل الدخول بيها.',
    askForNew: {
      receptionist: 'لو ناسيها، اطلب واحدة جديدة من المدير أو المالك.',
      manager: 'لو ناسيها، اطلب واحدة جديدة من المالك.',
      owner: 'لو ناسيها، اطلب واحدة جديدة من فريق جيم 360.',
      platform_admin: '',
    } satisfies Record<AccountJob, string>,
    problems: {
      noCurrent: 'اكتب كلمة المرور الحالية',
      short: '8 حروف أو أرقام على الأقل',
      unchanged: 'اختار كلمة مرور غير الحالية',
      mismatch: 'الاتنين مش زي بعض',
      wrongCurrent: 'كلمة المرور الحالية مش صح.',
      shared: 'دي كلمة المرور اللي الكل بيبدأ بيها. اختار واحدة انت بس اللي عارفها.',
      weak: 'كلمة المرور الجديدة ضعيفة. اختار واحدة أطول.',
      signedOut: 'تم تسجيل خروجك. سجّل دخولك وجرّب تاني.',
      noNet: 'مفيش نت. جرّب تاني لما يرجع.',
      failed: 'ماقدرناش نغيّر كلمة المرور. جرّب تاني.',
    } satisfies Record<PasswordProblem, string>,
  },
};

export type NewPasswordText = (typeof TEXT)['en'] | (typeof TEXT)['ar'];

/** Why it was refused; for a wrong current password, also who can give this person a new one. */
export const problemText = (text: NewPasswordText, problem: PasswordProblem, job: AccountJob) =>
  problem === 'wrongCurrent' ? `${text.problems.wrongCurrent} ${text.askForNew[job]}`.trim() : text.problems[problem];

export const newPasswordText = (locale: keyof typeof TEXT): NewPasswordText => TEXT[locale];

export const useNewPasswordText = () => newPasswordText(useDocumentLocale());
