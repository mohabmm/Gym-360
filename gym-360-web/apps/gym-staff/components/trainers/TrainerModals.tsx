import { useState } from 'react';
import { Modal } from '@gym360/ui';
import { Field, INPUT, PLAIN, PRIMARY, Problem } from '@/components/billing/Fields';
import { useSiteText } from '@/lib/site-text';
import { useTrainerText } from '@/lib/trainers-text';

interface ProfileProps {
  onClose: () => void;
  initialBio: string;
  initialSpecializations: string[];
  onSave: (payload: { bio: string; specializations: string[] }) => void;
  isSaving: boolean;
}

/** Splits on the comma of an Arabic keyboard too. */
const specsIn = (typed: string) => typed.split(/[,،]/).map((s) => s.trim()).filter(Boolean);

function ProfileWindow({ onClose, initialBio, initialSpecializations, onSave, isSaving }: ProfileProps) {
  const t = useTrainerText();
  const site = useSiteText();
  const [bio, setBio] = useState(initialBio);
  const [specs, setSpecs] = useState(initialSpecializations.join(', '));
  return (
    <Modal
      open
      onClose={onClose}
      title={t.editTitle}
      size="sm"
      footer={
        <>
          <button onClick={onClose} className={PLAIN}>{site.cancel}</button>
          <button onClick={() => onSave({ bio, specializations: specsIn(specs) })} disabled={isSaving} className={PRIMARY}>
            {isSaving ? site.saving : site.saveChanges}
          </button>
        </>
      }
    >
      <div className="space-y-3">
        <Field label={t.specializations}>
          <input value={specs} onChange={(e) => setSpecs(e.target.value)} placeholder={t.specHint} className={INPUT} />
          <span className="text-xs text-muted-foreground mt-1 block">{t.specCommas}</span>
        </Field>
        <Field label={t.bio}>
          <textarea value={bio} onChange={(e) => setBio(e.target.value)} rows={4} placeholder={t.bioHint} className="mt-1 w-full rounded-lg border bg-background px-3 py-2 text-sm" />
        </Field>
      </div>
    </Modal>
  );
}

export function EditProfileModalForm({ open, ...profile }: ProfileProps & { open: boolean }) {
  return open ? <ProfileWindow {...profile} /> : null;
}

interface RateProps {
  currentRate: number | null;
  onClose: () => void;
  onSave: (rate: number) => void;
  isSaving: boolean;
}

const HIGHEST_RATE = 10_000;

export function EditRateModal({ currentRate, onClose, onSave, isSaving }: RateProps) {
  const t = useTrainerText();
  const site = useSiteText();
  const [value, setValue] = useState(currentRate?.toString() ?? '');
  const rate = parseFloat(value);
  const isValid = rate >= 0 && rate <= HIGHEST_RATE;
  return (
    <Modal
      open
      onClose={onClose}
      title={t.rateTitle}
      size="sm"
      footer={
        <>
          <button onClick={onClose} className={PLAIN}>{site.cancel}</button>
          <button onClick={() => onSave(rate)} disabled={!isValid || isSaving} className={PRIMARY}>{isSaving ? site.saving : t.saveRate}</button>
        </>
      }
    >
      <div className="space-y-3">
        <p className="text-sm text-muted-foreground">{t.rateHint}</p>
        <Field label={`${t.sessionRate} (${t.egp})`}>
          <input type="number" min={0} max={HIGHEST_RATE} step={1} value={value} onChange={(e) => setValue(e.target.value)} placeholder={t.rateExample} className={INPUT} />
        </Field>
        <Problem text={value !== '' && !isValid ? t.badRate : null} />
      </div>
    </Modal>
  );
}
