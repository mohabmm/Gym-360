'use client';

import { useState } from 'react';
import { useRouter } from 'next/navigation';
import { getSession, signOut, useSession } from 'next-auth/react';
import { NewPasswordCard } from '@gym360/ui';
import { useNewPasswordText } from '@gym360/ui/lib/new-password-text';
import { changeSession } from '@gym360/ui/lib/session-now';

function Changed({ words, onContinue }: { words: string; onContinue: () => void }) {
  const { ok } = useNewPasswordText();
  return (
    <div className="flex min-h-screen flex-col items-center justify-center gap-4 bg-background p-4 text-center">
      <p role="status" className="max-w-md text-sm">{words}</p>
      <button onClick={onContinue} className="rounded-xl bg-primary px-6 py-2.5 text-sm font-medium text-white hover:bg-primary/90">{ok}</button>
    </div>
  );
}

/** An admin's own password: asked for at the first sign-in, and changed here later. */
export default function NewPasswordPage() {
  const router = useRouter();
  const { data: session, update } = useSession();
  const [done, setDone] = useState<string | null>(null);

  const enter = () => {
    router.replace('/');
    router.refresh();
  };

  if (done) return <Changed words={done} onContinue={enter} />;
  return (
    <NewPasswordCard
      person={session?.user}
      job="platform_admin"
      site={{
        renewSession: () => getSession(),
        onSaved: async (words) => {
          await changeSession(() => update({ readAgain: true }));
          setDone(words);
        },
        onLeave: enter,
        onSignOut: () => signOut({ callbackUrl: '/login' }),
      }}
    />
  );
}
