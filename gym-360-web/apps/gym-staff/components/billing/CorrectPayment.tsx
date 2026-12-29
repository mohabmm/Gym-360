'use client';

import { useState } from 'react';
import { toast } from 'sonner';
import { type PackagePayment, useCorrectPackagePayment } from '@/lib/hooks/usePackageMoney';
import { payChoices, usePackageText } from '@/lib/package-text';
import { apiErrorMessage } from '@/lib/api-error';
import { Amount, Field, INPUT, Pick, PLAIN, PRIMARY, Problem } from './Fields';

interface Props {
  packageId: string;
  payment: PackagePayment;
  onDone: () => void;
}

/** Puts a payment right that was written down wrongly. The old line stays, with the reason. */
export function CorrectPayment({ packageId, payment, onDone }: Props) {
  const t = usePackageText();
  const correct = useCorrectPackagePayment(packageId);
  const [amount, setAmount] = useState(String(Math.abs(payment.amount)));
  const [paymentMethod, setMethod] = useState(payment.paymentMethod);
  const [reason, setReason] = useState('');
  const [problem, setProblem] = useState<string | null>(null);

  function save() {
    if (!reason.trim()) {
      setProblem(t.reasonNeeded);
      return;
    }
    const sum = Number(amount);
    correct.mutate(
      { paymentId: payment.id, reason: reason.trim(), instead: sum > 0 ? { amount: sum, paymentMethod } : undefined },
      {
        onSuccess: () => {
          toast.success(t.corrected);
          onDone();
        },
        onError: (err) => setProblem(apiErrorMessage(err, t.saveFailed)),
      },
    );
  }

  return (
    <div className="space-y-3 rounded-lg border p-3">
      <p className="text-sm font-semibold">{t.correctTitle}</p>
      <p className="text-xs text-muted-foreground">{t.correctHint}</p>
      <div className="grid grid-cols-2 gap-3">
        <Amount label={t.amount} value={amount} onChange={setAmount} />
        <Pick label={t.howPaid} value={paymentMethod} options={payChoices(t)} onPick={setMethod} />
      </div>
      <Field label={t.reason}>
        <input value={reason} onChange={(e) => setReason(e.target.value)} className={INPUT} />
      </Field>
      <Problem text={problem} />
      <div className="flex justify-end gap-2">
        <button type="button" onClick={onDone} disabled={correct.isPending} className={PLAIN}>{t.cancel}</button>
        <button type="button" onClick={save} disabled={correct.isPending} className={PRIMARY}>{t.correct}</button>
      </div>
    </div>
  );
}
