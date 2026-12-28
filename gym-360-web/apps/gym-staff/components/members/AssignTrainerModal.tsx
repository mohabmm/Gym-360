import { useState } from 'react';
import { toast } from 'sonner';
import { Modal, FEATURE_FLAG_KEYS as K } from '@gym360/ui';
import { howPaid, receivedOf, SALE_PAYMENT_METHODS } from '@/lib/assign-package';
import { usePackageText } from '@/lib/package-text';
import { useStaffFlags } from '@/lib/feature-flags';
import { usePtText, type PtText } from '@/lib/pt-text';
import type { TrainerListItem } from '@gym360/ui';
import { useQuickAssignTrainer } from '@/lib/hooks/useMembers';
import { Amount } from '@/components/billing/Fields';

const SESSION_COUNT_OPTIONS = [4, 8, 12, 16, 20, 24, 28, 32, 36, 40];
/** pt.trial_sessions: one free trial per trainee, 1–20 sessions. */
const TRIAL_SESSION_OPTIONS = Array.from({ length: 20 }, (_, i) => i + 1);

const INPUT_CLASS = 'w-full h-9 rounded-lg border border-input bg-background px-3 text-sm';

interface AssignForm {
  trainerId: string;
  sessionCount: number;
  totalPrice: string;
  paymentMethod: string;
  /** What was received now; empty: the whole price. */
  received: string;
  isTrial: boolean;
}

const EMPTY_FORM: AssignForm = { trainerId: '', sessionCount: 4, totalPrice: '', paymentMethod: 'Cash', received: '', isTrial: false };

function TrialToggle({ form, set, t }: { form: AssignForm; set: (p: Partial<AssignForm>) => void; t: PtText }) {
  return (
    <label className="flex items-start gap-3 rounded-lg border p-3 cursor-pointer">
      <input
        type="checkbox"
        className="mt-1"
        checked={form.isTrial}
        onChange={(e) => set({ isTrial: e.target.checked, sessionCount: e.target.checked ? 1 : 4, totalPrice: '' })}
      />
      <span>
        <span className="block text-sm font-medium">{t.freeTrial}</span>
        <span className="block text-xs text-muted-foreground">{t.trialHint}</span>
      </span>
    </label>
  );
}

// Blank price means a free assignment (undefined); otherwise the parsed number.
function parsePrice(raw: string): number | undefined {
  return raw.trim() === '' ? undefined : Number(raw);
}

const isInvalidPrice = (price: number | undefined) =>
  price !== undefined && (Number.isNaN(price) || price < 0);

/** Money only for something with a price. Null when what was received now is no part of it. */
function moneyOf(price: number | undefined, { paymentMethod, received }: AssignForm) {
  if (!price) return {};
  const part = paymentMethod ? receivedOf(received, price) : {};
  return part && howPaid({ paymentMethod, ...part });
}

const isAssignable = (t: TrainerListItem) => t.status === 'active';

function trainerOptionLabel(t: TrainerListItem) {
  return t.specializations?.length ? ` — ${t.specializations.join(', ')}` : '';
}

interface Props {
  open: boolean;
  onClose: () => void;
  memberId: string;
  trainers: TrainerListItem[];
}

export function AssignTrainerModal({ open, onClose, memberId, trainers }: Props) {
  const quickAssign = useQuickAssignTrainer();
  const [form, setForm] = useState<AssignForm>(EMPTY_FORM);
  const set = (patch: Partial<AssignForm>) => setForm({ ...form, ...patch });
  const t = usePtText();
  const p = usePackageText();
  const { isEnabled } = useStaffFlags();
  const trialsEnabled = isEnabled(K.PT_TRIAL_SESSIONS);
  // Paid packages need pt.packages; with only trials ON the desk can still start a free trial.
  const packagesEnabled = isEnabled(K.PT_PACKAGES);
  const showTrial = trialsEnabled && (form.isTrial || !packagesEnabled);
  const sessionCount = showTrial && !TRIAL_SESSION_OPTIONS.includes(form.sessionCount) ? 1 : form.sessionCount;

  const handleConfirm = () => {
    if (!form.trainerId) {
      toast.error('Pick a trainer first.');
      return;
    }
    const isTrial = showTrial;
    const priceNum = isTrial ? undefined : parsePrice(form.totalPrice);
    if (isInvalidPrice(priceNum)) {
      toast.error('Price must be a non-negative number.');
      return;
    }
    const money = moneyOf(priceNum, form);
    if (!money) {
      toast.error(p.badReceived);
      return;
    }
    // An empty price gave the sessions away without a word.
    if (!isTrial && !priceNum && !confirm(p.freeQuestion(sessionCount))) return;
    quickAssign.mutate(
      {
        memberId,
        trainerId: form.trainerId,
        sessionCount,
        totalPrice: priceNum,
        ...money,
        isTrial,
      },
      {
        onSuccess: () => {
          toast.success(isTrial ? t.freeTrial : `Assigned ${sessionCount} sessions.`);
          onClose();
          setForm(EMPTY_FORM);
        },
        onError: (e: unknown) => {
          const msg = e instanceof Error ? e.message : 'Failed to assign trainer.';
          toast.error(msg);
        },
      },
    );
  };

  return (
    <Modal
      open={open}
      onClose={() => !quickAssign.isPending && onClose()}
      title="Assign Trainer"
      size="md"
      footer={
        <>
          <button
            onClick={onClose}
            disabled={quickAssign.isPending}
            className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted disabled:opacity-50"
          >
            Cancel
          </button>
          <button
            onClick={handleConfirm}
            disabled={quickAssign.isPending || !form.trainerId}
            className="rounded-lg bg-emerald-600 px-4 py-2 text-sm font-medium text-white hover:bg-emerald-700 disabled:opacity-50"
          >
            {quickAssign.isPending ? 'Assigning…' : 'Assign'}
          </button>
        </>
      }
    >
      <div className="space-y-4">
        <div>
          <label className="block text-sm font-medium mb-1.5">Trainer</label>
          <select
            value={form.trainerId}
            onChange={(e) => set({ trainerId: e.target.value })}
            className={INPUT_CLASS}
          >
            <option value="">Select a trainer…</option>
            {trainers.filter(isAssignable).map((t) => (
              <option key={t.id} value={t.id}>
                {t.name}
                {trainerOptionLabel(t)}
              </option>
            ))}
          </select>
          {trainers.length === 0 && (
            <p className="text-xs text-muted-foreground mt-1">No trainers approved at this gym yet.</p>
          )}
        </div>
        {trialsEnabled && packagesEnabled && <TrialToggle form={form} set={set} t={t} />}
        <div>
          <label className="block text-sm font-medium mb-1.5">{showTrial ? t.trialSessions : 'Sessions'}</label>
          <select
            value={sessionCount}
            onChange={(e) => set({ sessionCount: Number(e.target.value) })}
            className={INPUT_CLASS}
          >
            {(showTrial ? TRIAL_SESSION_OPTIONS : SESSION_COUNT_OPTIONS).map((n) => (
              <option key={n} value={n}>{n} sessions</option>
            ))}
          </select>
          {!showTrial && <p className="text-xs text-muted-foreground mt-1">Multiples of 4.</p>}
        </div>
        {!showTrial && (
        <>
        <div className="grid grid-cols-2 gap-4">
          <div>
            <label className="block text-sm font-medium mb-1.5">Total price (EGP)</label>
            <input
              type="number"
              min="0"
              step="0.01"
              placeholder="0 (no payment)"
              value={form.totalPrice}
              onChange={(e) => set({ totalPrice: e.target.value })}
              className={INPUT_CLASS}
            />
          </div>
          <div>
            <label className="block text-sm font-medium mb-1.5">Payment method</label>
            <select
              value={form.paymentMethod}
              onChange={(e) => set({ paymentMethod: e.target.value })}
              disabled={!form.totalPrice || Number(form.totalPrice) === 0}
              className={`${INPUT_CLASS} disabled:opacity-50`}
            >
              <option value="">Not paid yet</option>
              {SALE_PAYMENT_METHODS.map((m) => <option key={m.value} value={m.value}>{m.label}</option>)}
            </select>
          </div>
        </div>
        {Number(form.totalPrice) > 0 && form.paymentMethod && (
          <Amount label={p.receivedNow} value={form.received} placeholder={p.allOfIt} onChange={(received) => set({ received })} />
        )}
        <p className="text-xs text-muted-foreground">
          Total package price for all sessions. Leave blank for a free assignment. With a payment method, the money is recorded with it; "Not paid yet" lists the package as owed.
        </p>
        </>
        )}
      </div>
    </Modal>
  );
}
