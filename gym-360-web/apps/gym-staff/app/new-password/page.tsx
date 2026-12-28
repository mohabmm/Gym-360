'use client';

import { useEffect, useState } from 'react';
import { useRouter } from 'next/navigation';
import { getSession, signOut, useSession } from 'next-auth/react';
import { toast } from 'sonner';
import { KeyRound } from 'lucide-react';
import { signOutFully } from '@gym360/ui/lib/sign-out';
import { useNewPasswordText } from '@/lib/new-password-text';
import {
  changePassword, forgetTypedPassword, formProblem, skippedCookie, typedPassword, type PasswordProblem,
} from '@/lib/new-password';

const LINK = 'w-full rounded-xl py-2 text-sm font-medium text-muted-foreground hover:text-foreground disabled:opacity-50';

function PasswordInput({ label, value, onChange }: { label: string; value: string; onChange: (typed: string) => void }) {
  return (
    <label className="block">
      <span className="block text-sm font-medium mb-1.5">{label}</span>
      <input
        type="password"
        value={value}
        onChange={(e) => onChange(e.target.value)}
        className="w-full h-11 px-4 rounded-xl border border-border bg-background text-sm focus:outline-none focus:ring-2 focus:ring-primary/30 focus:border-primary transition"
      />
    </label>
  );
}

/** The form: sends the change, and says why when it cannot. `known` is the password typed at sign-in. */
function usePasswordForm(onSaved: () => Promise<void>) {
  const [known, setKnown] = useState<string | null>(null);
  const [typed, setTyped] = useState({ current: '', next: '', again: '' });
  const [problem, setProblem] = useState<PasswordProblem | null>(null);
  const [saving, setSaving] = useState(false);
  // After the first paint: the server draws this page too, and knows nothing of what was typed.
  useEffect(() => setKnown(typedPassword()), []);

  const save = async (event: React.FormEvent) => {
    event.preventDefault();
    const change = { ...typed, current: known ?? typed.current };
    const wrong = formProblem(change);
    setProblem(wrong);
    if (wrong) return;
    setSaving(true);
    // Renews this browser's session first when it is about to run out.
    await getSession();
    const refused = await changePassword(change);
    if (refused === null) await onSaved();
    if (refused === 'wrongCurrent') setKnown(null);
    setProblem(refused);
    setSaving(false);
  };
  const set = (field: keyof typeof typed) => (value: string) => setTyped((before) => ({ ...before, [field]: value }));
  return { asksCurrent: known === null, typed, set, problem, saving, save };
}

/**
 * At the first sign-in the middleware sends people here before any page; later it is where they
 * change their password. Without a skip, the only other way is to sign out.
 */
export default function NewPasswordPage() {
  const router = useRouter();
  const text = useNewPasswordText();
  const { data: session, update } = useSession();
  const isFirst = !!session?.user?.onFirstPassword;
  const canLeave = !isFirst || !!session?.user?.canSkipNewPassword;

  const enter = () => {
    forgetTypedPassword();
    router.replace('/');
    router.refresh();
  };
  const form = usePasswordForm(async () => {
    await update({ readAgain: true });
    toast.success(text.done);
    enter();
  });
  const leave = () => {
    if (isFirst && session?.user?.id) document.cookie = skippedCookie(document.cookie, session.user.id);
    enter();
  };
  const leaveAccount = async () => {
    forgetTypedPassword();
    await signOutFully(() => signOut({ redirect: false }), () => getSession());
    router.push('/login');
  };

  return (
    <div className="min-h-screen flex items-center justify-center bg-background p-4">
      <div className="w-full max-w-md rounded-2xl border border-border bg-card p-8 shadow-sm">
        <KeyRound className="mx-auto h-10 w-10 text-primary" aria-hidden />
        <h1 className="mt-4 text-center text-2xl font-heading font-bold">{isFirst ? text.title : text.changeTitle}</h1>
        {isFirst && <p className="mt-2 text-center text-sm text-muted-foreground">{text.why}</p>}
        <form onSubmit={form.save} className="mt-6 space-y-4">
          {form.asksCurrent && <PasswordInput label={text.current} value={form.typed.current} onChange={form.set('current')} />}
          <PasswordInput label={text.next} value={form.typed.next} onChange={form.set('next')} />
          <PasswordInput label={text.again} value={form.typed.again} onChange={form.set('again')} />
          {form.problem && <p role="alert" className="text-sm text-destructive">{text.problems[form.problem]}</p>}
          <button type="submit" disabled={form.saving || !session} className="w-full h-11 rounded-xl bg-primary text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50">
            {form.saving ? text.saving : text.save}
          </button>
        </form>
        <div className="mt-3 text-center">
          {canLeave && <button onClick={leave} disabled={form.saving} className={LINK}>{isFirst ? text.skip : text.back}</button>}
          {canLeave && isFirst && <p className="text-xs text-muted-foreground">{text.later}</p>}
          {isFirst && <button onClick={leaveAccount} disabled={form.saving} className={LINK}>{text.signOut}</button>}
        </div>
      </div>
    </div>
  );
}
