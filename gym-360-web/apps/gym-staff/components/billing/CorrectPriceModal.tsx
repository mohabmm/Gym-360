'use client';

import { useState } from 'react';
import { toast } from 'sonner';
import { Modal } from '@gym360/ui';
import { useCorrectPackagePrice } from '@/lib/hooks/usePackageCorrections';
import { apiErrorMessage } from '@/lib/api-error';
import { useCorrectionText } from '@/lib/corrections-text';
import type { CorrectablePackage } from '@/lib/package-corrections';
import { priceText } from '@/lib/package-money';
import { Amount, Field, INPUT, PLAIN, PRIMARY, Problem } from './Fields';

/** Puts right only the price of a package. The first price, who changed it and why stay on it. */
export function CorrectPriceModal({ pkg, onClose }: { pkg: CorrectablePackage; onClose: () => void }) {
  const t = useCorrectionText();
  const correct = useCorrectPackagePrice(pkg.id);
  const paid = pkg.paidAmount ?? 0;
  const [price, setPrice] = useState(String(pkg.totalPrice));
  const [reason, setReason] = useState('');
  const [problem, setProblem] = useState<string | null>(null);

  function save() {
    const totalPrice = Number(price);
    if (!(totalPrice > 0) || totalPrice < paid) return setProblem(t.badPrice(priceText(paid)));
    if (!reason.trim()) return setProblem(t.reasonNeeded);
    setProblem(null);
    correct.mutate(
      { totalPrice, reason: reason.trim() },
      { onSuccess: () => { toast.success(t.priceSaved); onClose(); }, onError: (err) => setProblem(apiErrorMessage(err, t.failed)) },
    );
  }

  const footer = (
    <>
      <button onClick={onClose} disabled={correct.isPending} className={PLAIN}>{t.back}</button>
      <button onClick={save} disabled={correct.isPending} className={PRIMARY}>{t.savePrice}</button>
    </>
  );
  return (
    <Modal open onClose={() => !correct.isPending && onClose()} title={t.priceTitle} size="sm" footer={footer}>
      <div className="space-y-4">
        <p className="text-sm text-muted-foreground">{t.priceHint}</p>
        <Amount label={t.rightPrice} value={price} onChange={setPrice} />
        <Field label={t.reason}>
          <input value={reason} maxLength={300} onChange={(e) => setReason(e.target.value)} className={INPUT} />
        </Field>
        <Problem text={problem} />
      </div>
    </Modal>
  );
}
