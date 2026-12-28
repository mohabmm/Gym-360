'use client';

import { useEffect, useState } from 'react';
import type { FormEvent } from 'react';
import { KeyRound } from 'lucide-react';
import {
  changePassword, forgetTypedPassword, formProblem, skippedCookie, typedPassword, type PasswordProblem, type PasswordStanding,
} from '../lib/new-password';
import { problemText, useNewPasswordText, type AccountJob, type NewPasswordText } from '../lib/new-password-text';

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

/** What each site does around the form: they keep the session, this card does not. */
export interface NewPasswordSite {
  /** Renews this browser's session when it is about to run out. */
  renewSession: () => Promise<unknown>;
  /** Saved: the site asks the server where the person stands now, and tells them `done`. */
  onSaved: (done: string) => Promise<unknown>;
  /** Into the site: they skipped it, or came to change it and thought better of it. */
  onLeave: () => void;
  onSignOut: () => Promise<unknown>;
}

/** The form: sends the change, and says why when it cannot. `known` is the password typed at sign-in. */
function usePasswordForm({ renewSession }: NewPasswordSite, onSaved: () => Promise<unknown>) {
  const [known, setKnown] = useState<string | null>(null);
  const [typed, setTyped] = useState({ current: '', next: '', again: '' });
  const [problem, setProblem] = useState<PasswordProblem | null>(null);
  const [saving, setSaving] = useState(false);
  // After the first paint: the server draws this page too, and knows nothing of what was typed.
  useEffect(() => setKnown(typedPassword()), []);

  const save = async (event: FormEvent) => {
    event.preventDefault();
    const change = { ...typed, current: known ?? typed.current };
    const wrong = formProblem(change);
    setProblem(wrong);
    if (wrong) return;
    setSaving(true);
    await renewSession();
    const refused = await changePassword(change);
    if (refused === null) await onSaved();
    if (refused === 'wrongCurrent') setKnown(null);
    setProblem(refused);
    setSaving(false);
  };
  const set = (field: keyof typeof typed) => (value: string) => setTyped((before) => ({ ...before, [field]: value }));
  return { asksCurrent: known === null, typed, set, problem, saving, save };
}

type PasswordForm = ReturnType<typeof usePasswordForm>;

function Fields({ form, text, job, ready }: { form: PasswordForm; text: NewPasswordText; job: AccountJob; ready: boolean }) {
  return (
    <form onSubmit={form.save} className="mt-6 space-y-4">
      {form.asksCurrent && <PasswordInput label={text.current} value={form.typed.current} onChange={form.set('current')} />}
      <PasswordInput label={text.next} value={form.typed.next} onChange={form.set('next')} />
      <PasswordInput label={text.again} value={form.typed.again} onChange={form.set('again')} />
      {form.problem && <p role="alert" className="text-sm text-destructive">{problemText(text, form.problem, job)}</p>}
      <button type="submit" disabled={form.saving || !ready} className="w-full h-11 rounded-xl bg-primary text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50">
        {form.saving ? text.saving : text.save}
      </button>
    </form>
  );
}

interface WaysOutProps { person: PasswordStanding; text: NewPasswordText; busy: boolean; onLeave: () => void; onSignOut: () => void }

/** At the first sign-in: skip, when the server lets them, or sign out. Later: back. */
function WaysOut({ person, text, busy, onLeave, onSignOut }: WaysOutProps) {
  if (!person.onFirstPassword) return <button onClick={onLeave} disabled={busy} className={LINK}>{text.back}</button>;
  return (
    <>
      {person.canSkipNewPassword && (
        <>
          <button onClick={onLeave} disabled={busy} className={LINK}>{text.skip}</button>
          <p className="text-xs text-muted-foreground">{text.later}</p>
        </>
      )}
      <button onClick={onSignOut} disabled={busy} className={LINK}>{text.signOut}</button>
    </>
  );
}

export interface NewPasswordCardProps {
  /** Who is signed in; undefined while the page finds out. */
  person: (PasswordStanding & { id: string }) | undefined;
  job: AccountJob;
  site: NewPasswordSite;
}

/**
 * "Choose a new password": the first page of somebody still on a first password, and where anybody
 * can change theirs. Without a skip, the only other way is to sign out.
 */
export function NewPasswordCard({ person = { id: '' }, job, site }: NewPasswordCardProps) {
  const text = useNewPasswordText();
  const isFirst = !!person.onFirstPassword;
  const form = usePasswordForm(site, async () => {
    forgetTypedPassword();
    await site.onSaved(text.done);
  });
  const leave = () => {
    if (isFirst) document.cookie = skippedCookie(document.cookie, person.id);
    forgetTypedPassword();
    site.onLeave();
  };
  const signOut = () => {
    forgetTypedPassword();
    void site.onSignOut();
  };

  return (
    <div className="min-h-screen flex items-center justify-center bg-background p-4">
      <div className="w-full max-w-md rounded-2xl border border-border bg-card p-8 shadow-sm">
        <KeyRound className="mx-auto h-10 w-10 text-primary" aria-hidden />
        <h1 className="mt-4 text-center text-2xl font-heading font-bold">{isFirst ? text.title : text.changeTitle}</h1>
        {isFirst && <p className="mt-2 text-center text-sm text-muted-foreground">{text.why}</p>}
        <Fields form={form} text={text} job={job} ready={!!person.id} />
        <div className="mt-3 text-center">
          <WaysOut person={person} text={text} busy={form.saving} onLeave={leave} onSignOut={signOut} />
        </div>
      </div>
    </div>
  );
}
