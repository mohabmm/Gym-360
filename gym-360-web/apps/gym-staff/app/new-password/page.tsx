'use client';

import { useRouter } from 'next/navigation';
import { getSession, signOut, useSession } from 'next-auth/react';
import { toast } from 'sonner';
import { NewPasswordCard } from '@gym360/ui';
import { changeSession } from '@gym360/ui/lib/session-now';
import { signOutFully } from '@gym360/ui/lib/sign-out';

/** The desk's own password: asked for at the first sign-in, and changed here later. */
export default function NewPasswordPage() {
  const router = useRouter();
  const { data: session, update } = useSession();
  const user = session?.user;

  const enter = () => {
    router.replace('/');
    router.refresh();
  };

  return (
    <NewPasswordCard
      person={user}
      job={user?.staffSubRole ?? 'receptionist'}
      site={{
        renewSession: () => getSession(),
        onSaved: async (done) => {
          await changeSession(() => update({ readAgain: true }));
          toast.success(done);
          enter();
        },
        onLeave: enter,
        onSignOut: async () => {
          await signOutFully(() => signOut({ redirect: false }), () => getSession());
          router.push('/login');
        },
      }}
    />
  );
}
