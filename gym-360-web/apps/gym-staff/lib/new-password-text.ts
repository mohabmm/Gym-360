'use client';

import { useDocumentLocale } from '@gym360/ui';
import type { PasswordProblem } from './new-password';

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
    signOut: 'Sign out',
    done: 'Your password is changed. Any other device with your account open has to sign in with it.',
    problems: {
      noCurrent: 'Type your current password',
      short: 'At least 8 characters',
      unchanged: 'Choose one that is not the current one',
      mismatch: 'The two are not the same',
      wrongCurrent: 'The current password is not right. If you forgot it, ask your manager for a new one.',
      shared: 'This is the password everybody starts with. Choose one only you know.',
      weak: 'The new password is too weak. Choose a longer one.',
      signedOut: 'You were signed out. Sign in and try again.',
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
    signOut: 'تسجيل الخروج',
    done: 'كلمة المرور اتغيّرت. أي جهاز تاني كان مفتوح بحسابك هيحتاج يسجّل الدخول بيها.',
    problems: {
      noCurrent: 'اكتب كلمة المرور الحالية',
      short: '8 حروف أو أرقام على الأقل',
      unchanged: 'اختار كلمة مرور غير الحالية',
      mismatch: 'الاتنين مش زي بعض',
      wrongCurrent: 'كلمة المرور الحالية مش صح. لو ناسيها، اطلب واحدة جديدة من المدير.',
      shared: 'دي كلمة المرور اللي الكل بيبدأ بيها. اختار واحدة انت بس اللي عارفها.',
      weak: 'كلمة المرور الجديدة ضعيفة. اختار واحدة أطول.',
      signedOut: 'تم تسجيل خروجك. سجّل دخولك وجرّب تاني.',
      failed: 'ماقدرناش نغيّر كلمة المرور. جرّب تاني.',
    } satisfies Record<PasswordProblem, string>,
  },
};

export const useNewPasswordText = () => TEXT[useDocumentLocale()];
