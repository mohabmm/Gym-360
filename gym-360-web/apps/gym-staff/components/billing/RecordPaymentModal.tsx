'use client';

import { useState, type ReactNode } from 'react';
import { toast } from 'sonner';
import { Modal, formatCurrency } from '@gym360/ui';
import { useCreatePayment } from '@/lib/hooks/useBilling';
import { apiErrorMessage } from '@/lib/api-error';
import type { MemberPackage } from '@/lib/hooks/useMembers';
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
}

interface Props {
  open: boolean;
  onClose: () => void;
  members: Member[];
}

const TYPES = { Membership: 'Membership', SessionPackage: 'Session Package', Product: 'Product' };
const METHODS = { Cash: 'Cash', Card: 'Card', Online: 'Online', BankTransfer: 'Bank Transfer' };

const INPUT = 'w-full h-9 rounded-lg border border-input bg-background px-3 text-sm';

const isForPackage = (form: PaymentForm) => form.type === 'SessionPackage';

/** What the desk still has to fill in, or null. */
function whatIsMissing(form: PaymentForm): string | null {
  if (!form.memberId) return 'Select a member.';
  if (!(parseFloat(form.amount) > 0)) return 'Enter a valid amount.';
  return isForPackage(form) && !form.forPackage ? 'Select the package this payment is for.' : null;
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
  return (
    <div className="space-y-4">
      <Labelled label="Member">
        <select value={form.memberId} onChange={(e) => change({ memberId: e.target.value, forPackage: undefined })} className={INPUT}>
          <option value="">Select member...</option>
          {members.map((m) => <option key={m.id} value={m.id}>{m.name}</option>)}
        </select>
      </Labelled>
      <Labelled label="Amount (EGP)">
        <input type="number" value={form.amount} onChange={(e) => change({ amount: e.target.value })} className={INPUT} />
      </Labelled>
      <Labelled label="Payment Type">
        <Choice value={form.type} options={TYPES} onPick={(type) => change({ type })} />
      </Labelled>
      {isForPackage(form) && <PaidPackagePicker memberId={form.memberId} value={form.forPackage?.id ?? ''} onPick={(forPackage) => change({ forPackage })} />}
      <Labelled label="Payment Method">
        <Choice value={form.method} options={METHODS} onPick={(method) => change({ method })} />
      </Labelled>
    </div>
  );
}

/** More money than the package has left to pay is asked about once; pressing again records it. */
const worthAsking = (form: PaymentForm) =>
  isForPackage(form) ? paymentWarning(form.forPackage, parseFloat(form.amount)) : null;

export function RecordPaymentModal({ open, onClose, members }: Props) {
  const createPayment = useCreatePayment();
  const [form, setForm] = useState(EMPTY_PAYMENT);
  const [question, setQuestion] = useState<string | null>(null);

  function change(part: Partial<PaymentForm>) {
    setQuestion(null);
    setForm((f) => ({ ...f, ...part }));
  }

  function submit() {
    const missing = whatIsMissing(form);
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
    const memberName = members.find((m) => m.id === form.memberId)?.name;
    createPayment.mutate(
      { memberId: form.memberId, amount, method: form.method, type: form.type, packageId: isForPackage(form) ? form.forPackage?.id : undefined },
      {
        onSuccess: () => {
          toast.success(`Payment of ${formatCurrency(amount)} recorded for ${memberName}.`);
          setForm(EMPTY_PAYMENT);
          setQuestion(null);
          onClose();
        },
        onError: (err) => toast.error(apiErrorMessage(err, 'Failed to record payment.')),
      },
    );
  }

  return (
    <Modal
      open={open}
      onClose={onClose}
      title="Record Payment"
      size="md"
      footer={
        <>
          <button onClick={onClose} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted">Cancel</button>
          <button onClick={submit} disabled={createPayment.isPending} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50">{question ? 'Record it anyway' : 'Record Payment'}</button>
        </>
      }
    >
      <PaymentFields form={form} members={members} change={change} />
      {question && <p role="alert" className="mt-4 rounded-lg bg-amber-100 p-3 text-sm text-amber-900 dark:bg-amber-950 dark:text-amber-200">{question} Record this payment as well?</p>}
    </Modal>
  );
}
