'use client';

import { useState, type ReactNode } from 'react';
import { toast } from 'sonner';
import { Modal, formatCurrency } from '@gym360/ui';
import { useCreatePayment } from '@/lib/hooks/useBilling';
import { apiErrorMessage } from '@/lib/api-error';
import type { MemberPackage } from '@/lib/hooks/useMembers';
import { type BillingText, useBillingText } from '@/lib/billing-text';
import { usePackageText } from '@/lib/package-text';
import { useSiteText } from '@/lib/site-text';
import { paymentWarning } from '@/lib/package-money';
import { PaidPackagePicker } from './PaidPackagePicker';

interface PaymentForm {
  memberId: string;
  amount: string;
  type: string;
  method: string;
  /** The package the money is for, when it is for one. */
  forPackage?: MemberPackage;
}

const EMPTY_PAYMENT: PaymentForm = { memberId: '', amount: '', type: 'Membership', method: 'Cash' };

interface Member {
  id: string;
  name: string;
  phone?: string;
}

/** Two people may have one name: the phone says which of them it is. */
const nameAndPhone = ({ name, phone }: Member) => [name, phone].filter(Boolean).join(' — ');

interface Props {
  open: boolean;
  onClose: () => void;
  members: Member[];
}

const INPUT = 'w-full h-9 rounded-lg border border-input bg-background px-3 text-sm';

const isForPackage = (form: PaymentForm) => form.type === 'SessionPackage';

/** What the desk still has to fill in, or null. */
function whatIsMissing(form: PaymentForm, t: BillingText): string | null {
  if (!form.memberId) return t.selectMember;
  if (!(parseFloat(form.amount) > 0)) return t.validAmount;
  return isForPackage(form) && !form.forPackage ? t.selectPackage : null;
}

function Labelled({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div>
      <label className="block text-sm font-medium mb-1.5">{label}</label>
      {children}
    </div>
  );
}

function Choice({ value, options, onPick }: { value: string; options: Record<string, string>; onPick: (value: string) => void }) {
  return (
    <select value={value} onChange={(e) => onPick(e.target.value)} className={INPUT}>
      {Object.entries(options).map(([id, name]) => <option key={id} value={id}>{name}</option>)}
    </select>
  );
}

function PaymentFields({ form, members, change }: { form: PaymentForm; members: Member[]; change: (part: Partial<PaymentForm>) => void }) {
  const t = useBillingText();
  const { methods } = usePackageText();
  return (
    <div className="space-y-4">
      <Labelled label={t.member}>
        <select value={form.memberId} onChange={(e) => change({ memberId: e.target.value, forPackage: undefined })} className={INPUT}>
          <option value="">{t.pickMember}</option>
          {members.map((m) => <option key={m.id} value={m.id}>{nameAndPhone(m)}</option>)}
        </select>
      </Labelled>
      <Labelled label={t.amountEgp}>
        <input type="number" value={form.amount} onChange={(e) => change({ amount: e.target.value })} className={INPUT} />
      </Labelled>
      <Labelled label={t.paymentType}>
        <Choice value={form.type} options={t.types} onPick={(type) => change({ type })} />
      </Labelled>
      {isForPackage(form) && <PaidPackagePicker memberId={form.memberId} value={form.forPackage?.id ?? ''} onPick={(forPackage) => change({ forPackage })} />}
      <Labelled label={t.paymentMethod}>
        <Choice value={form.method} options={methods} onPick={(method) => change({ method })} />
      </Labelled>
    </div>
  );
}

/** More money than the package has left to pay is asked about once; pressing again records it. */
const worthAsking = (form: PaymentForm) =>
  isForPackage(form) ? paymentWarning(form.forPackage, parseFloat(form.amount)) : null;

export function RecordPaymentModal({ open, onClose, members }: Props) {
  const t = useBillingText();
  const site = useSiteText();
  const createPayment = useCreatePayment();
  const [form, setForm] = useState(EMPTY_PAYMENT);
  const [question, setQuestion] = useState<string | null>(null);

  function change(part: Partial<PaymentForm>) {
    setQuestion(null);
    setForm((f) => ({ ...f, ...part }));
  }

  function submit() {
    const missing = whatIsMissing(form, t);
    if (missing) {
      toast.error(missing);
      return;
    }
    const warning = worthAsking(form);
    if (warning && !question) {
      setQuestion(warning);
      return;
    }
    const amount = parseFloat(form.amount);
    const memberName = members.find((m) => m.id === form.memberId)?.name ?? '';
    createPayment.mutate(
      { memberId: form.memberId, amount, method: form.method, type: form.type, packageId: isForPackage(form) ? form.forPackage?.id : undefined },
      {
        onSuccess: () => {
          toast.success(t.recorded(formatCurrency(amount), memberName));
          setForm(EMPTY_PAYMENT);
          setQuestion(null);
          onClose();
        },
        onError: (err) => toast.error(apiErrorMessage(err, t.recordFailed)),
      },
    );
  }

  return (
    <Modal
      open={open}
      onClose={onClose}
      title={t.record}
      size="md"
      footer={
        <>
          <button onClick={onClose} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted">{site.cancel}</button>
          <button onClick={submit} disabled={createPayment.isPending} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50">{question ? t.recordAnyway : t.record}</button>
        </>
      }
    >
      <PaymentFields form={form} members={members} change={change} />
      {question && <p role="alert" className="mt-4 rounded-lg bg-amber-100 p-3 text-sm text-amber-900 dark:bg-amber-950 dark:text-amber-200">{t.recordAsWell(question)}</p>}
    </Modal>
  );
}
