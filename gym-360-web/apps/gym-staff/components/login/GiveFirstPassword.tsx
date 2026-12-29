import { useState } from 'react';
import { KeyRound } from 'lucide-react';
import { Modal } from '@gym360/ui';
import { apiErrorMessage } from '@/lib/api-error';
import { useGiveFirstPassword } from '@/lib/hooks/useFirstPassword';
import { hasNoEmail, isEmail, type LoginApp, type LoginDetails } from '@/lib/login-details';
import { useLoginText } from '@/lib/login-text';
import { useSiteText } from '@/lib/site-text';
import { LoginDetailsModal } from './LoginDetailsModal';

interface Person { id: string; name: string; email?: string; phone?: string }

/** "New password" for a member, a coach or a colleague: the way out when they lost theirs. */
export function GiveFirstPassword({ person, app }: { person: Person; app: LoginApp }) {
  const t = useLoginText();
  const site = useSiteText();
  const give = useGiveFirstPassword();
  const [asking, setAsking] = useState(false);
  const [email, setEmail] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [details, setDetails] = useState<LoginDetails | null>(null);
  const needsEmail = hasNoEmail(person.email);

  const close = () => {
    setAsking(false);
    setEmail('');
    setError(null);
  };

  const confirm = async () => {
    if (needsEmail && !isEmail(email)) {
      setError(t.needsEmail);
      return;
    }
    try {
      const given = await give.mutateAsync({ userId: person.id, email: needsEmail ? email : undefined });
      setDetails({ name: person.name, phone: person.phone, email: given.email, password: given.initialPassword, app });
      close();
    } catch (e) {
      setError(apiErrorMessage(e, t.makeFailed));
    }
  };

  return (
    <>
      <button onClick={() => setAsking(true)} className="inline-flex items-center gap-2 rounded-lg border px-3 py-2 text-sm font-medium hover:bg-accent">
        <KeyRound className="h-4 w-4" /> {t.newPassword}
      </button>
      <Modal
        open={asking}
        onClose={() => !give.isPending && close()}
        title={t.newPasswordFor(person.name)}
        size="sm"
        footer={
          <>
            <button onClick={close} disabled={give.isPending} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted disabled:opacity-50">{site.cancel}</button>
            <button onClick={confirm} disabled={give.isPending} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50">
              {give.isPending ? t.making : t.make}
            </button>
          </>
        }
      >
        <div className="space-y-3 text-sm">
          {error && <p className="text-destructive">{error}</p>}
          <p>{t.makeHint}</p>
          {needsEmail && (
            <label className="block">
              <span className="font-medium">{t.emailToSignIn}</span>
              <input type="email" value={email} onChange={(e) => setEmail(e.target.value)} className="mt-1 w-full h-9 rounded-lg border border-input bg-background px-3 text-sm" />
            </label>
          )}
        </div>
      </Modal>
      <LoginDetailsModal title={t.newPassword} details={details} onClose={() => setDetails(null)} />
    </>
  );
}
