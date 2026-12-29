'use client';

import { Modal } from '@gym360/ui';
import { useAdminText } from '@/lib/admin-text';

/** `password`: null when they had an account already and keep their own. */
export interface PersonLogin { name: string; email: string; password: string | null }

const Copyable = ({ text }: { text: string }) => <span className="select-all font-mono font-semibold" dir="ltr">{text}</span>;

/** What to pass on to somebody. A click beside it does not close it: the password would be gone. */
export function LoginToPassOn({ title, login, onClose }: { title: string; login: PersonLogin; onClose: () => void }) {
  const t = useAdminText();
  return (
    <Modal
      open
      onClose={onClose}
      closeOnBackdrop={false}
      title={title}
      size="sm"
      footer={<button type="button" onClick={onClose} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90">{t.done}</button>}
    >
      <div className="space-y-2 text-sm">
        <p>{t.theySignIn} <Copyable text={login.email} /></p>
        {login.password ? (
          <>
            <p>{t.theirPassword} <Copyable text={login.password} /></p>
            <p className="font-medium text-amber-800">{t.sendItNow}</p>
          </>
        ) : (
          <p>{t.keepTheirs}</p>
        )}
      </div>
    </Modal>
  );
}
