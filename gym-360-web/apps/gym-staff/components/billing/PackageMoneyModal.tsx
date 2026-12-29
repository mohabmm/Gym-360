'use client';

import { useState } from 'react';
import { toast } from 'sonner';
import { Modal, formatDate } from '@gym360/ui';
import { apiErrorMessage, apiErrorStatus } from '@/lib/api-error';
import { type PackagePayment, usePackagePayments, useReceivePackageMoney } from '@/lib/hooks/usePackageMoney';
import { payChoices, usePackageText, type PackageText } from '@/lib/package-text';
import { leftToPay, priceText, type PackagePrice } from '@/lib/package-money';
import { useCorrectionText } from '@/lib/corrections-text';
import { leftToGiveBack } from '@/lib/package-corrections';
import { GiveBackForm } from './GiveBackForm';
import { CorrectPayment } from './CorrectPayment';
import { Amount, Pick, PLAIN, PRIMARY, Problem } from './Fields';

export interface PackageWithMoney extends PackagePrice {
  id: string;
  memberName: string;
  status?: string;
  takenValue?: number | null;
  forgivenAmount?: number | null;
}

/** What the page showed was no longer so: somebody else at the desk wrote money down meanwhile. */
const CHANGED = 409;

/** `onRefusal`: said above the numbers, because these are read again and this form starts anew with them. */
function ReceiveForm({ pkg, onRefusal }: { pkg: PackageWithMoney; onRefusal: (why: string | null) => void }) {
  const t = usePackageText();
  const left = leftToPay(pkg);
  const receive = useReceivePackageMoney(pkg.id);
  const [amount, setAmount] = useState(String(left));
  const [paymentMethod, setMethod] = useState('Cash');

  function save() {
    const sum = Number(amount);
    if (!(sum > 0) || sum > left) return onRefusal(t.badAmount);
    onRefusal(null);
    receive.mutate(
      { amount: sum, paymentMethod, paidBefore: pkg.paidAmount ?? 0 },
      {
        onSuccess: () => toast.success(t.saved),
        onError: (err) => onRefusal(apiErrorStatus(err) === CHANGED ? t.changedMeanwhile : apiErrorMessage(err, t.saveFailed)),
      },
    );
  }

  return (
    <div className="space-y-3">
      <div className="grid grid-cols-2 gap-3">
        <Amount label={t.amount} value={amount} onChange={setAmount} />
        <Pick label={t.howPaid} value={paymentMethod} options={payChoices(t)} onPick={setMethod} />
      </div>
      <button type="button" onClick={save} disabled={receive.isPending} className={PRIMARY}>{t.save}</button>
    </div>
  );
}

/** The day, the way and the person of a payment, on one line. */
function detailsOf(payment: PackagePayment, t: PackageText): string {
  const method = payChoices(t).find((m) => m.id === payment.paymentMethod)?.name ?? payment.paymentMethod;
  return [payment.paidAt && formatDate(payment.paidAt), method, payment.recordedByName && t.by(payment.recordedByName)].filter(Boolean).join(' · ');
}

function Sum({ amount, cancelled }: { amount: number; cancelled: boolean }) {
  const c = useCorrectionText();
  return (
    <p className={`text-sm font-medium ${cancelled ? 'line-through text-muted-foreground' : ''}`}>
      {amount < 0 ? c.givenBack(priceText(-amount)) : priceText(amount)}
    </p>
  );
}

function PaymentLine({ payment, onCorrect }: { payment: PackagePayment; onCorrect: () => void }) {
  const t = usePackageText();
  const cancelled = payment.status === 'Voided';
  return (
    <li className="flex items-start justify-between gap-3 border-b py-2 last:border-0">
      <div>
        <Sum amount={payment.amount} cancelled={cancelled} />
        <p className="text-xs text-muted-foreground">{detailsOf(payment, t)}</p>
        {cancelled && <p className="text-xs text-muted-foreground">{t.cancelled}: {payment.voidReason}</p>}
      </div>
      {!cancelled && <button type="button" onClick={onCorrect} className="text-sm font-medium text-primary hover:underline">{t.correct}</button>}
    </li>
  );
}

function History({ packageId }: { packageId: string }) {
  const t = usePackageText();
  const { data: payments = [], isLoading, isLoadingError: isError } = usePackagePayments(packageId);
  const [wrong, setWrong] = useState<PackagePayment | null>(null);
  if (isLoading) return <p className="text-sm text-muted-foreground">…</p>;
  if (isError) return <Problem text={t.loadError} />;
  if (wrong) return <CorrectPayment packageId={packageId} payment={wrong} onDone={() => setWrong(null)} />;
  return (
    <div>
      <h3 className="text-sm font-semibold">{t.history}</h3>
      {payments.length === 0 && <p className="text-sm text-muted-foreground">{t.noHistory}</p>}
      <ul>{payments.map((p) => <PaymentLine key={p.id} payment={p} onCorrect={() => setWrong(p)} />)}</ul>
    </div>
  );
}

/** What the package comes to, what was paid and who still has money with whom. */
function useSums(pkg: PackageWithMoney): [string, number][] {
  const [t, c] = [usePackageText(), useCorrectionText()];
  const goesBack = leftToGiveBack(pkg);
  const due = pkg.amountDue ?? pkg.totalPrice;
  return [
    pkg.status === 'Cancelled' ? [c.takenWorth, pkg.takenValue ?? due] : [t.price, due],
    [t.paidSoFar, pkg.paidAmount ?? 0],
    ...(pkg.forgivenAmount ? [[c.letGo, pkg.forgivenAmount] as [string, number]] : []),
    // Of a cancelled package the member may still be owed: "0 left" would hide it.
    goesBack > 0 ? [c.forMember, goesBack] : [t.left, leftToPay(pkg)],
  ];
}

function Sums({ pkg }: { pkg: PackageWithMoney }) {
  return (
    <dl className="flex flex-wrap justify-around gap-3 rounded-lg bg-muted p-3 text-center">
      {useSums(pkg).map(([label, amount]) => (
        <div key={label}>
          <dt className="text-xs text-muted-foreground">{label}</dt>
          <dd className="text-sm font-semibold">{priceText(amount)}</dd>
        </div>
      ))}
    </dl>
  );
}

/** The money of one package: price, paid, still to pay; receive more; put a wrong line right. */
export function PackageMoneyModal({ pkg, onClose }: { pkg: PackageWithMoney; onClose: () => void }) {
  const t = usePackageText();
  const [refusal, setRefusal] = useState<string | null>(null);
  const goesBack = leftToGiveBack(pkg);
  return (
    <Modal open onClose={onClose} title={t.moneyTitle(pkg.memberName)} size="md" footer={<button onClick={onClose} className={PLAIN}>{t.close}</button>}>
      <div className="space-y-5">
        <Sums pkg={pkg} />
        <Problem text={refusal} />
        {leftToPay(pkg) > 0 && <ReceiveForm key={pkg.paidAmount ?? 0} pkg={pkg} onRefusal={setRefusal} />}
        {goesBack > 0 && <GiveBackForm key={`back-${pkg.paidAmount}`} packageId={pkg.id} left={goesBack} onRefusal={setRefusal} />}
        <History packageId={pkg.id} />
      </div>
    </Modal>
  );
}
