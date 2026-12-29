'use client';

import { KeyRound, Pause, Play, Trash2 } from 'lucide-react';
import { useSession } from 'next-auth/react';
import type { AdminUser } from '@gym360/ui';
import { mayGetNewPassword } from '@/lib/owner-password';
import { fullName } from '@/lib/person';
import type { UserActions } from './use-user-actions';
import { useUserText } from '@/lib/users-text';

const BUTTON = 'inline-flex items-center gap-1 whitespace-nowrap rounded-lg border px-2 py-1 text-xs font-medium disabled:opacity-50';
const SUSPEND_CLASS = `${BUTTON} border-amber-200 bg-amber-50 text-amber-700 hover:bg-amber-100`;
const ACTIVATE_CLASS = `${BUTTON} border-emerald-200 bg-emerald-50 text-emerald-700 hover:bg-emerald-100`;
const DELETE_CLASS = `${BUTTON} border-red-200 bg-red-50 text-red-700 hover:bg-red-100`;

function StatusButton({ user, actions, busy }: { user: AdminUser; actions: UserActions; busy: boolean }) {
  const t = useUserText();
  const name = fullName(user);
  if (user.status === 'suspended') {
    return (
      <button onClick={() => actions.activate(user)} disabled={busy} aria-label={t.activateWho(name)} className={ACTIVATE_CLASS}>
        <Play className="h-3 w-3" />
        {busy ? '...' : t.activate}
      </button>
    );
  }
  if (user.status === 'active') {
    return (
      <button onClick={() => actions.requestSuspend(user)} disabled={busy} aria-label={t.suspendWho(name)} className={SUSPEND_CLASS}>
        <Pause className="h-3 w-3" />
        {t.suspend}
      </button>
    );
  }
  return null;
}

function PasswordButton({ user, actions, busy }: { user: AdminUser; actions: UserActions; busy: boolean }) {
  const t = useUserText();
  const { data: session } = useSession();
  if (!mayGetNewPassword(user, session?.user?.adminRole)) return null;
  return (
    <button onClick={() => actions.requestPassword(user)} disabled={busy} aria-label={t.passwordFor(fullName(user))} className={`${BUTTON} hover:bg-muted`}>
      <KeyRound className="h-3 w-3" />
      {t.newPassword}
    </button>
  );
}

/** Row actions for the Users table. Hidden on the signed-in admin's own row. */
export function UserRowActions({ user, actions }: { user: AdminUser; actions: UserActions }) {
  const t = useUserText();
  if (user.isYou) return null;
  const busy = actions.busyUserId === user.id;
  return (
    <div className="flex flex-wrap items-center justify-end gap-2">
      <PasswordButton user={user} actions={actions} busy={busy} />
      <StatusButton user={user} actions={actions} busy={busy} />
      <button
        onClick={() => actions.requestDelete(user)}
        disabled={busy}
        aria-label={t.deleteWho(fullName(user))}
        className={DELETE_CLASS}
      >
        <Trash2 className="h-3 w-3" />
        {t.delete}
      </button>
    </div>
  );
}
