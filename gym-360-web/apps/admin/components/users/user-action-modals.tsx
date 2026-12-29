'use client';

import { useState } from 'react';
import { AlertCircle } from 'lucide-react';
import { Modal } from '@gym360/ui';
import type { AdminUser } from '@gym360/ui';
import { LoginToPassOn } from '@/components/login-to-pass-on';
import { useAdminText } from '@/lib/admin-text';
import { fullName } from '@/lib/person';
import type { UserActions } from './use-user-actions';
import { useUserText } from '@/lib/users-text';

const CANCEL_CLASS = 'rounded-lg border border-input bg-background px-3 py-2 text-sm font-medium hover:bg-muted disabled:opacity-50';
const SUSPEND_CLASS = 'rounded-lg bg-amber-600 px-4 py-2 text-sm font-medium text-white hover:bg-amber-700 disabled:opacity-50';
const DELETE_CLASS = 'rounded-lg bg-red-600 px-4 py-2 text-sm font-medium text-white hover:bg-red-700 disabled:opacity-50';
const PASSWORD_CLASS = 'rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50';
const INPUT_CLASS = 'h-9 w-full rounded-lg border border-input bg-background px-3 text-sm focus:outline-none focus:ring-2 focus:ring-red-300';

type FooterProps = { actions: UserActions; label: string; busyLabel: string; className: string; disabled?: boolean };

function Footer({ actions, label, busyLabel, className, disabled }: FooterProps) {
  const { cancel } = useAdminText();
  const busy = actions.busyUserId !== null;
  return (
    <>
      <button type="button" onClick={actions.cancel} disabled={busy} className={CANCEL_CLASS}>{cancel}</button>
      <button type="button" onClick={actions.confirm} disabled={busy || disabled} className={className}>
        {busy ? busyLabel : label}
      </button>
    </>
  );
}

function ErrorBanner({ message }: { message: string | null }) {
  if (!message) return null;
  return (
    <div className="flex items-center gap-2 rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-700">
      <AlertCircle className="h-4 w-4 shrink-0" />
      {message}
    </div>
  );
}

function SuspendUserModal({ user, actions }: { user: AdminUser; actions: UserActions }) {
  const t = useUserText();
  return (
    <Modal
      open
      onClose={actions.cancel}
      title={t.suspendTitle(fullName(user))}
      description={t.suspendHint}
      footer={<Footer actions={actions} label={t.suspend} busyLabel={t.suspending} className={SUSPEND_CLASS} />}
    >
      <ErrorBanner message={actions.error} />
    </Modal>
  );
}

function DeleteUserModal({ user, actions }: { user: AdminUser; actions: UserActions }) {
  const t = useUserText();
  const [typed, setTyped] = useState('');
  const matches = typed.trim().toLowerCase() === user.email.toLowerCase();
  return (
    <Modal
      open
      onClose={actions.cancel}
      title={t.deleteTitle(fullName(user))}
      description={t.deleteHint}
      footer={<Footer actions={actions} label={t.deleteForever} busyLabel={t.deleting} className={DELETE_CLASS} disabled={!matches} />}
    >
      <div className="space-y-3">
        <ErrorBanner message={actions.error} />
        <label className="block">
          <span className="mb-1 block text-xs font-medium text-foreground">
            {t.typeToConfirm(user.email)}
          </span>
          <input value={typed} onChange={(e) => setTyped(e.target.value)} autoComplete="off" className={INPUT_CLASS} />
        </label>
      </div>
    </Modal>
  );
}

function NewPasswordModal({ user, actions }: { user: AdminUser; actions: UserActions }) {
  const t = useUserText();
  return (
    <Modal
      open
      onClose={actions.cancel}
      title={t.passwordTitle(fullName(user))}
      description={t.passwordHint}
      footer={<Footer actions={actions} label={t.makePassword} busyLabel={t.making} className={PASSWORD_CLASS} />}
    >
      <ErrorBanner message={actions.error} />
    </Modal>
  );
}

const CONFIRMS = { suspend: SuspendUserModal, delete: DeleteUserModal, password: NewPasswordModal };

/** The question about the pending action, if any, and the new password it made. */
export function UserActionModals({ actions }: { actions: UserActions }) {
  const t = useUserText();
  const { pending, newLogin } = actions;
  if (newLogin) return <LoginToPassOn title={t.passwordFor(newLogin.name)} login={newLogin} onClose={actions.closeNewLogin} />;
  if (!pending) return null;
  const Confirm = CONFIRMS[pending.kind];
  return <Confirm key={pending.user.id} user={pending.user} actions={actions} />;
}
