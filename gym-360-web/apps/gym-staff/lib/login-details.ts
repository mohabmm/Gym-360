/**
 * What the desk hands somebody so they can sign in to the phone app. The site is in English; what
 * the member or coach reads is in Arabic, like the apps.
 */
export type LoginApp = 'member' | 'coach' | 'staff';

const APPS: Record<LoginApp, { link: string; ar: string; en: string }> = {
  member: { link: 'https://mohabmm.github.io/Gym-360/member/', ar: 'تطبيق الأعضاء', en: 'member app' },
  coach: { link: 'https://mohabmm.github.io/Gym-360/trainer/', ar: 'تطبيق المدرب', en: 'coach app' },
  staff: { link: 'https://mohabmm.github.io/Gym-360/staff/', ar: 'تطبيق الإدارة', en: 'staff app' },
};

export interface LoginDetails {
  name: string;
  email: string;
  phone?: string;
  memberNumber?: string | null;
  /** As the server answered it: one of their own, or the one everybody starts with. Null when they keep the one they have. */
  password: string | null;
  app: LoginApp;
}

export const appName = (app: LoginApp) => APPS[app].en;

/** Said on the form before somebody is added. */
export const FIRST_PASSWORD_HINT = 'Their password for the first sign-in shows after adding them. The app then asks them to choose a new one.';

/** "New password" is on a member's and a coach's page, not on a colleague's. */
export const canGetAnother = (app: LoginApp) => app !== 'staff';

/** The whole message for the person: the app link, their email and their password. */
export function loginMessage({ name, email, password, app }: LoginDetails) {
  const { link, ar } = APPS[app];
  return [
    `أهلاً ${name.trim().split(/\s+/)[0]}،`,
    `دي بيانات دخولك على ${ar}:`,
    link,
    `البريد الإلكتروني: ${email}`,
    password ? `كلمة المرور: ${password}` : 'ادخل بنفس كلمة المرور بتاعتك.',
  ].join('\n');
}

/** A WhatsApp chat with them, opening on the message; null without a usable number. */
export function loginWhatsApp(details: LoginDetails) {
  const digits = (details.phone ?? '').replace(/\D/g, '');
  if (digits.length < 10) return null;
  return `https://wa.me/${digits.startsWith('0') ? `2${digits}` : digits}?text=${encodeURIComponent(loginMessage(details))}`;
}

/** The server's stand-in address for somebody who came with no email: nobody can sign in with it. */
export const hasNoEmail = (email: string | undefined) => !email || email.endsWith('gymapp.local');

export const isEmail = (text: string) => /^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(text.trim());
