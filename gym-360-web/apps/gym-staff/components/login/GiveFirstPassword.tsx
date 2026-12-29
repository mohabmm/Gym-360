import { useState } from 'react';
import { KeyRound } from 'lucide-react';
import type { LoginApp } from '@/lib/login-details';
import { useLoginText } from '@/lib/login-text';
import { NewPasswordWindow, type Person } from './NewPasswordWindow';

/** "New password" for a member, a coach or a colleague: the way out when they lost theirs. */
export function GiveFirstPassword({ person, app }: { person: Person; app: LoginApp }) {
  const t = useLoginText();
  const [open, setOpen] = useState(false);
  return (
    <>
      <button onClick={() => setOpen(true)} className="inline-flex items-center gap-2 rounded-lg border px-3 py-2 text-sm font-medium hover:bg-accent">
        <KeyRound className="h-4 w-4" /> {t.newPassword}
      </button>
      {open && <NewPasswordWindow person={person} app={app} onClose={() => setOpen(false)} />}
    </>
  );
}
