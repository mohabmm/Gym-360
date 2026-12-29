import { useState } from 'react';
import { toast } from 'sonner';
import { Modal } from '@gym360/ui';
import { LoginDetailsModal } from '@/components/login/LoginDetailsModal';
import { apiErrorMessage } from '@/lib/api-error';
import { useCreateTrainer } from '@/lib/hooks/useTrainers';
import { isEmail, type LoginDetails } from '@/lib/login-details';
import { useLoginText } from '@/lib/login-text';
import { fullName, type TypedName } from '@/lib/person-name';
import { useSiteText } from '@/lib/site-text';
import { useTrainerText, type TrainerText } from '@/lib/trainers-text';

const EMPTY_TRAINER: NewTrainer = { firstName: '', lastName: '', email: '', phone: '' };

interface NewTrainer extends TypedName { phone: string; email: string }

function whatIsMissing({ firstName, phone, email }: NewTrainer, t: TrainerText): string | null {
  if (!firstName.trim()) return t.needsName;
  if (!phone.trim()) return t.needsPhone;
  return isEmail(email) ? null : t.needsEmail;
}

/** Who the coach is and how to reach them. */
function TrainerFields({ trainer, onChange }: { trainer: NewTrainer; onChange: (trainer: NewTrainer) => void }) {
  const t = useTrainerText();
  return (
    <>
      <div className="grid grid-cols-2 gap-3">
        {(['firstName', 'lastName'] as const).map((part) => (
          <label key={part} className="block">
            <span className="text-sm font-medium">{t[part]}</span>
            <input dir="auto" value={trainer[part]} onChange={(e) => onChange({ ...trainer, [part]: e.target.value })} className="mt-1 w-full h-9 rounded-lg border border-input bg-background px-3 text-sm" />
          </label>
        ))}
      </div>
      <label className="block">
        <span className="text-sm font-medium">{t.emailToSignIn}</span>
        <input type="email" dir="ltr" value={trainer.email} onChange={(e) => onChange({ ...trainer, email: e.target.value })} className="mt-1 w-full h-9 rounded-lg border border-input bg-background px-3 text-sm" />
      </label>
      <label className="block">
        <span className="text-sm font-medium">{t.phone}</span>
        <input type="tel" dir="ltr" value={trainer.phone} onChange={(e) => onChange({ ...trainer, phone: e.target.value })} className="mt-1 w-full h-9 rounded-lg border border-input bg-background px-3 text-sm" />
      </label>
    </>
  );
}

/** Adds a coach, then shows how they sign in. */
export function AddTrainerModal({ open, onClose }: { open: boolean; onClose: () => void }) {
  const t = useTrainerText();
  const site = useSiteText();
  const loginText = useLoginText();
  const createTrainer = useCreateTrainer();
  const [newTrainer, setNewTrainer] = useState(EMPTY_TRAINER);
  const [formError, setFormError] = useState<string | null>(null);
  const [login, setLogin] = useState<LoginDetails | null>(null);

  const close = () => {
    onClose();
    setFormError(null);
  };

  const save = () => {
    const missing = whatIsMissing(newTrainer, t);
    setFormError(missing);
    if (missing) return;
    const name = fullName(newTrainer);
    createTrainer.mutate(
      { ...newTrainer, email: newTrainer.email.trim() },
      {
        onSuccess: ({ initialPassword, listError }) => {
          toast.success(t.added(name));
          if (listError) toast.error(listError);
          setLogin({ name, firstName: newTrainer.firstName, email: newTrainer.email.trim(), phone: newTrainer.phone, password: initialPassword, app: 'coach' });
          setNewTrainer(EMPTY_TRAINER);
          onClose();
        },
        onError: (err: unknown) => setFormError(apiErrorMessage(err, t.addFailed)),
      }
    );
  };

  if (login) return <LoginDetailsModal title={t.trainerAdded} details={login} onClose={() => setLogin(null)} />;

  return (
    <Modal
      open={open}
      onClose={close}
      title={t.add}
      size="md"
      footer={
        <>
          <button onClick={close} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted" disabled={createTrainer.isPending}>{site.cancel}</button>
          <button onClick={save} disabled={createTrainer.isPending} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50">{createTrainer.isPending ? site.adding : t.add}</button>
        </>
      }
    >
      <div className="space-y-3">
        {formError && <p className="text-sm text-destructive">{formError}</p>}
        <TrainerFields trainer={newTrainer} onChange={setNewTrainer} />
        <div className="rounded-lg border border-amber-200 bg-amber-50 p-3 text-xs text-amber-900">
          <p>{loginText.firstPasswordHint} {loginText.keepsOwn}</p>
        </div>
      </div>
    </Modal>
  );
}
