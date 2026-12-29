'use client';

import { useState } from 'react';
import { toast } from 'sonner';
import { useGivePackageMoneyBack } from '@/lib/hooks/usePackageCorrections';
import { apiErrorMessage } from '@/lib/api-error';
import { useCorrectionText } from '@/lib/corrections-text';
import { priceText } from '@/lib/package-money';
import { payChoices, usePackageText } from '@/lib/package-text';
import { Amount, Pick, PRIMARY, Problem } from './Fields';

/** Money of a cancelled package that the gym still keeps, handed back later. */
export function GiveBackForm({ packageId, left }: { packageId: string; left: number }) {
  const t = useCorrectionText();
  const p = usePackageText();
  const giveBack = useGivePackageMoneyBack(packageId);
  const [amount, setAmount] = useState(String(left));
  const [paymentMethod, setMethod] = useState('Cash');
  const [problem, setProblem] = useState<string | null>(null);

  function save() {
    const sum = Number(amount);
    if (!(sum > 0) || sum > left) return setProblem(t.badGiveBack(priceText(left)));
    setProblem(null);
    giveBack.mutate({ amount: sum, paymentMethod }, { onSuccess: () => toast.success(p.saved), onError: (err) => setProblem(apiErrorMessage(err, t.failed)) });
  }

  return (
    <div className="space-y-3">
      <p className="text-sm font-semibold">{t.owedToMember(priceText(left))}</p>
      <div className="grid grid-cols-2 gap-3">
        <Amount label={t.giveBackNow} value={amount} onChange={setAmount} />
        <Pick label={t.howGiven} value={paymentMethod} options={payChoices(p)} onPick={setMethod} />
      </div>
      <Problem text={problem} />
      <button type="button" onClick={save} disabled={giveBack.isPending} className={PRIMARY}>{t.gaveBack}</button>
    </div>
  );
}
