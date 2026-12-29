import { whatsAppLink } from '@gym360/ui/lib/utils';
import type { LoginText } from '@/lib/login-text';

/**
 * What the desk hands somebody so they can sign in to the phone app. The desk's own words are in the
 * page's language (login-text.ts); what the member or coach reads is in Arabic, like the apps.
 */
export type LoginApp = 'member' | 'coach' | 'staff';

const APPS: Record<LoginApp, { link: string; ar: string }> = {
  member: { link: 'https://mohabmm.github.io/Gym-360/member/', ar: 'تطبيق الأعضاء' },
  coach: { link: 'https://mohabmm.github.io/Gym-360/trainer/', ar: 'تطبيق المدرب' },
  staff: { link: 'https://mohabmm.github.io/Gym-360/staff/', ar: 'تطبيق الإدارة' },
};

export interface LoginDetails {
  name: string;
  /** Where it is known apart: a first name of two words («عبد الرحمن») greets them whole. */
  firstName?: string;
  email: string;
  phone?: string;
  memberNumber?: string | null;
  /** As the server answered it: one of their own, or the one everybody starts with. Null when they keep the one they have. */
  password: string | null;
  app: LoginApp;
}

/** What adding somebody who already had an account answers; the lookup before it hides most of a stranger's name and email. */
export interface LinkedPerson { memberNumber?: string | null; email?: string; firstName?: string; lastName?: string }

/** For a person added with the account they already had: the real email and name, now that they are this gym's. */
export function existingLogin(found: { firstName: string; lastName: string; email: string; phone: string }, linked: LinkedPerson): LoginDetails {
  const { firstName, lastName, email } = { ...found, ...linked };
  return { name: `${firstName} ${lastName}`, firstName, email, phone: found.phone, memberNumber: linked.memberNumber, password: null, app: 'member' };
}

/** Where another password comes from. A colleague's: the owner may always make one, a manager only for reception. */
export const whereToGetAnother = (app: LoginApp, t: LoginText) => (app === 'staff' ? t.fromStaffPage : t.fromTheirPage);

/** The whole message for the person: the app link, their email and their password. */
export function loginMessage({ name, firstName, email, password, app }: LoginDetails) {
  const { link, ar } = APPS[app];
  return [
    `أهلاً ${firstName?.trim() || name.trim().split(/\s+/)[0]}،`,
    `دي بيانات دخولك على ${ar}:`,
    link,
    `البريد الإلكتروني: ${email}`,
    password ? `كلمة المرور: ${password}` : 'ادخل بنفس كلمة المرور بتاعتك.',
  ].join('\n');
}

/** A WhatsApp chat with them, opening on the message; null without a usable number. */
export const loginWhatsApp = (details: LoginDetails) => whatsAppLink(details.phone, loginMessage(details));

/** The server's stand-in address for somebody who came with no email: nobody can sign in with it. */
export const hasNoEmail = (email: string | undefined) => !email || email.endsWith('gymapp.local');

export const isEmail = (text: string) => /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(text.trim());
