'use client';

import { useState } from 'react';
import { toast } from 'sonner';
import { Modal } from '@gym360/ui';
import { useCancelPackage } from '@/lib/hooks/usePackageCorrections';
import { apiErrorMessage } from '@/lib/api-error';
import { useCorrectionText } from '@/lib/corrections-text';
import { afterGivingBack, sessionsTaken, suggestedGiveBack, type CorrectablePackage } from '@/lib/package-corrections';
import { priceText } from '@/lib/package-money';
import { payChoices, usePackageText } from '@/lib/package-text';
import { Amount, Field, INPUT, Pick, PLAIN, Problem } from './Fields';

const DANGER = 'rounded-lg bg-red-600 px-4 py-2 text-sm font-medium text-white hover:bg-red-700 disabled:opacity-50';

/** The whole of what will happen, with its numbers. */
function Question({ pkg }: { pkg: CorrectablePackage }) {
  const t = useCorrectionText();
  const numbers = pkg.moneyState === 'NotRecorded' ? t.notRecorded : t.numbers(priceText(pkg.paidAmount ?? 0), priceText(pkg.takenValue ?? 0));
  return (
    <div className="space-y-1 text-sm">
      <p className="font-semibold">{t.question(pkg.remainingSessions, sessionsTaken(pkg))}</p>
      {pkg.totalPrice > 0 && <p>{numbers}</p>}
      <p className="text-xs text-muted-foreground">{t.told}</p>
    </div>
  );
}

/** Cancels what is left of a package sold by mistake; the sessions taken stay counted. */
export function CancelPackageModal({ pkg, onClose }: { pkg: CorrectablePackage; onClose: () => void }) {
  const t = useCorrectionText();
  const p = usePackageText();
  const cancel = useCancelPackage(pkg.id);
  const paid = pkg.paidAmount ?? 0;
  const [amount, setAmount] = useState(String(suggestedGiveBack(pkg)));
  const [paymentMethod, setMethod] = useState('Cash');
  const [reason, setReason] = useState('');
  const [problem, setProblem] = useState<string | null>(null);
  const back = paid > 0 ? Number(amount) : 0;

  function send() {
    if (!(back >= 0) || back > paid) return setProblem(t.badGiveBack(priceText(paid)));
    if (!reason.trim()) return setProblem(t.reasonNeeded);
    setProblem(null);
    cancel.mutate(
      { reason: reason.trim(), sessionsLeft: pkg.remainingSessions, givenBack: back > 0 ? { amount: back, paymentMethod } : undefined },
      { onSuccess: () => { toast.success(t.cancelled); onClose(); }, onError: (err) => setProblem(apiErrorMessage(err, t.failed)) },
    );
  }

  const footer = (
    <>
      <button onClick={onClose} disabled={cancel.isPending} className={PLAIN}>{t.back}</button>
      <button onClick={send} disabled={cancel.isPending} className={DANGER}>{t.cancelRest}</button>
    </>
  );
  return (
    <Modal open onClose={() => !cancel.isPending && onClose()} title={t.cancelTitle} size="md" footer={footer}>
      <div className="space-y-4">
        <Question pkg={pkg} />
        {paid > 0 && (
          <div className="grid grid-cols-2 gap-3">
            <Amount label={t.giveBack} value={amount} onChange={setAmount} />
            {back > 0 && <Pick label={t.howGiven} value={paymentMethod} options={payChoices(p)} onPick={setMethod} />}
            {back >= 0 && <p className="col-span-2 text-sm">{afterGivingBack(pkg, back, t)}</p>}
          </div>
        )}
        <Field label={t.reason}>
          <input value={reason} maxLength={300} onChange={(e) => setReason(e.target.value)} className={INPUT} />
        </Field>
        <Problem text={problem} />
      </div>
    </Modal>
  );
}
