import { useState } from 'react';
import { AlertTriangle, Lock, Trash2 } from 'lucide-react';
import { toast } from 'sonner';
import { ConfirmModal } from '@gym360/ui';
import { apiErrorMessage } from '@/lib/api-error';
import { useKioskText } from '@/lib/check-in-text';
import type { useKioskPin } from '@/lib/hooks/useKioskPin';
import { NOTHING_TYPED, digitsOf, isPin, isTypedTwice, pinProblem, type TypedPins } from '@/lib/kiosk-pin';
import { Field, INPUT_CLASS, SettingsCard } from './SettingsCard';

type KioskPin = ReturnType<typeof useKioskPin>;

const BUTTON = 'inline-flex items-center gap-2 h-10 px-5 rounded-xl font-medium text-sm transition-colors disabled:opacity-50';

/** Whether leaving the visits screen asks for a PIN. */
export function KioskPinState({ isSet: { data: isSet, isError } }: Pick<KioskPin, 'isSet'>) {
  const t = useKioskText();
  const known = isSet ? t.isSet : t.notSet;
  const text = isSet === undefined ? t.loading : known;
  const Icon = isSet === false ? AlertTriangle : Lock;
  return (
    <SettingsCard>
      <p className="flex items-start gap-3 text-sm">
        <Icon size={18} className={`mt-0.5 shrink-0 ${isSet === false ? 'text-amber-500' : 'text-primary'}`} />
        <span>{isError ? t.loadFailed : text}</span>
      </p>
    </SettingsCard>
  );
}

function PinBox({ label, value, onChange }: { label: string; value: string; onChange: (digits: string) => void }) {
  return (
    <Field label={label}>
      <input type="password" inputMode="numeric" maxLength={8} aria-label={label} value={value} onChange={(e) => onChange(digitsOf(e.target.value))} className={INPUT_CLASS} />
    </Field>
  );
}

/** What is typed and what is wrong with it; the boxes are emptied once the server took it. */
function usePinForm(pin: KioskPin, isSet: boolean) {
  const t = useKioskText();
  const [typed, setTyped] = useState<TypedPins>(NOTHING_TYPED);
  const [problem, setProblem] = useState<string | null>(null);

  const told = (done: string, failed: string) => ({
    onSuccess: () => { setTyped(NOTHING_TYPED); setProblem(null); toast.success(done); },
    onError: (err: unknown) => setProblem(apiErrorMessage(err, failed)),
  });
  const save = () => {
    const wrong = pinProblem(typed, isSet, t);
    setProblem(wrong);
    if (!wrong) pin.save.mutate({ newPin: typed.next, currentPin: isSet ? typed.current : undefined }, told(t.saved, t.saveFailed));
  };
  const remove = () => pin.remove.mutate(typed.current, told(t.removed, t.removeFailed));
  /** Removing asks once more, but only with a whole PIN to remove. */
  const mayAskToRemove = () => {
    const whole = isPin(typed.current);
    setProblem(whole ? null : t.enterToRemove);
    return whole;
  };
  return { typed, type: (part: Partial<TypedPins>) => setTyped({ ...typed, ...part }), problem, save, remove, mayAskToRemove };
}

type PinForm = ReturnType<typeof usePinForm>;

function ChangePin({ form, isSet, saving }: { form: PinForm; isSet: boolean; saving: boolean }) {
  const t = useKioskText();
  const { typed, type } = form;
  return (
    <SettingsCard title={isSet ? t.change : t.set}>
      <div className="max-w-md space-y-4">
        {isSet && <PinBox label={t.current} value={typed.current} onChange={(current) => type({ current })} />}
        <PinBox label={t.next} value={typed.next} onChange={(next) => type({ next })} />
        <PinBox label={t.confirm} value={typed.again} onChange={(again) => type({ again })} />
        {form.problem && <p role="alert" className="text-sm text-destructive">{form.problem}</p>}
        <button type="button" disabled={saving || !isTypedTwice(typed)} onClick={form.save} className={`${BUTTON} bg-primary text-primary-foreground hover:bg-primary/90`}>
          {saving ? t.saving : t.save}
        </button>
      </div>
    </SettingsCard>
  );
}

function RemovePin({ form, removing }: { form: PinForm; removing: boolean }) {
  const t = useKioskText();
  const [asking, setAsking] = useState(false);
  return (
    <div className="rounded-xl border border-destructive/30 bg-destructive/5 p-4 shadow-sm sm:p-6">
      <h3 className="mb-2 flex items-center gap-2 font-heading text-base font-semibold text-destructive"><Trash2 size={16} /> {t.remove}</h3>
      <p className="mb-4 text-sm text-muted-foreground">{t.removeHint}</p>
      <button
        type="button"
        disabled={removing || !form.typed.current}
        onClick={() => setAsking(form.mayAskToRemove())}
        className={`${BUTTON} border border-destructive text-destructive hover:bg-destructive/10`}
      >
        {removing ? t.removing : t.remove}
      </button>
      <ConfirmModal
        open={asking}
        onClose={() => setAsking(false)}
        onConfirm={() => { setAsking(false); form.remove(); }}
        title={t.removeTitle}
        description={t.removeQuestion}
        confirmLabel={t.yesRemove}
        variant="danger"
      />
    </div>
  );
}

/** Changing the PIN, and removing the one there is. */
export function KioskPinForms({ pin, isSet }: { pin: KioskPin; isSet: boolean }) {
  const form = usePinForm(pin, isSet);
  return (
    <>
      <ChangePin form={form} isSet={isSet} saving={pin.save.isPending} />
      {isSet && <RemovePin form={form} removing={pin.remove.isPending} />}
    </>
  );
}
