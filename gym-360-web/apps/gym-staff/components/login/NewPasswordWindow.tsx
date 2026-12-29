import { useState } from 'react';
import { Modal } from '@gym360/ui';
import { apiErrorMessage } from '@/lib/api-error';
import { useGiveFirstPassword } from '@/lib/hooks/useFirstPassword';
import { hasNoEmail, isEmail, type LoginApp, type LoginDetails } from '@/lib/login-details';
import { useLoginText } from '@/lib/login-text';
import { useSiteText } from '@/lib/site-text';
import { LoginDetailsModal } from './LoginDetailsModal';

export interface Person { id: string; name: string; email?: string; phone?: string }

interface Props {
  person: Person;
  app: LoginApp;
  onClose: () => void;
}

/** Makes a new password for this person; `details` once it is made. */
function useNewPassword(person: Person, app: LoginApp) {
  const t = useLoginText();
  const give = useGiveFirstPassword();
  const [email, setEmail] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [details, setDetails] = useState<LoginDetails | null>(null);
  const needsEmail = hasNoEmail(person.email);

  const make = async () => {
    if (needsEmail && !isEmail(email)) return setError(t.needsEmail);
    try {
      const given = await give.mutateAsync({ userId: person.id, email: needsEmail ? email : undefined });
      setDetails({ name: person.name, phone: person.phone, email: given.email, password: given.initialPassword, app });
    } catch (e) {
      setError(apiErrorMessage(e, t.makeFailed));
    }
  };
  return { make, making: give.isPending, details, error, needsEmail, email, setEmail };
}

/** Warns that the old password stops working, makes the new one, and shows it to be passed on. */
export function NewPasswordWindow({ person, app, onClose }: Props) {
  const t = useLoginText();
  const site = useSiteText();
  const { make, making, details, error, needsEmail, email, setEmail } = useNewPassword(person, app);
  if (details) return <LoginDetailsModal title={t.newPassword} details={details} onClose={onClose} />;
  return (
    <Modal
      open
      onClose={() => !making && onClose()}
      title={t.newPasswordFor(person.name)}
      size="sm"
      footer={
        <>
          <button onClick={onClose} disabled={making} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted disabled:opacity-50">{site.cancel}</button>
          <button onClick={make} disabled={making} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50">
            {making ? t.making : t.make}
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
  );
}
