'use client';

import { toast } from 'sonner';
import { Trash2 } from 'lucide-react';
import { StatusBadge, formatCurrency, formatDate } from '@gym360/ui';
import { apiErrorMessage } from '@/lib/api-error';
import { useBillingText } from '@/lib/billing-text';
import { usePayments, useVoidPayment } from '@/lib/hooks/useBilling';
import { payChoiceName, usePackageText } from '@/lib/package-text';

type Payment = NonNullable<ReturnType<typeof usePayments>['data']>[number];

const CELL = 'py-2.5 px-4';

/** Takes a payment back after asking why. */
function useVoiding() {
  const t = useBillingText();
  const voidPayment = useVoidPayment();
  const ask = ({ id, amount, memberName }: Payment) => {
    const reason = prompt(t.voidQuestion(formatCurrency(amount), memberName))?.trim();
    if (!reason) return;
    voidPayment.mutate({ id, reason }, {
      onSuccess: () => toast.success(t.paymentVoided),
      onError: (err) => toast.error(apiErrorMessage(err, t.voidFailed)),
    });
  };
  return { ask, busy: voidPayment.isPending };
}

function PaymentRow({ payment, voiding }: { payment: Payment; voiding: ReturnType<typeof useVoiding> }) {
  const t = useBillingText();
  const p = usePackageText();
  return (
    <tr className="border-b last:border-0 hover:bg-muted/50">
      <td className={`${CELL} font-medium`} dir="auto">{payment.memberName}</td>
      <td className={`${CELL} capitalize`}>{p.purposes[payment.type] ?? payment.type?.replace(/_/g, ' ')}</td>
      <td className={`${CELL} capitalize`}>{payChoiceName(payment.method, p)}</td>
      <td className={`${CELL} text-end font-medium`}>{formatCurrency(payment.amount)}</td>
      <td className={CELL}><StatusBadge variant={payment.status} /></td>
      <td className={CELL}>{formatDate(payment.createdAt)}</td>
      <td className={`${CELL} text-end`}>
        {payment.status === 'completed' && (
          <button
            onClick={() => voiding.ask(payment)}
            disabled={voiding.busy}
            className="inline-flex items-center gap-1 rounded-md border border-red-200 bg-red-50 px-2 py-1 text-xs text-red-700 hover:bg-red-100 disabled:opacity-50"
          >
            <Trash2 className="h-3 w-3" /> {t.void}
          </button>
        )}
      </td>
    </tr>
  );
}

/** The latest payments; one written by mistake can be taken back, with the reason. */
export function PaymentsTable({ payments }: { payments: Payment[] }) {
  const t = useBillingText();
  const voiding = useVoiding();
  const head = [t.member, t.type, t.method, t.amount, t.status, t.date, t.actions];
  return (
    <div className="rounded-xl border bg-card shadow-sm overflow-x-auto">
      <table className="w-full text-sm">
        <thead>
          <tr className="border-b bg-muted/50">
            {head.map((name) => (
              <th key={name} className={`${name === t.amount || name === t.actions ? 'text-end' : 'text-start'} ${CELL} font-semibold text-muted-foreground`}>{name}</th>
            ))}
          </tr>
        </thead>
        <tbody>
          {payments.length === 0 && <tr><td colSpan={head.length} className="py-8 text-center text-muted-foreground">{t.noPayments}</td></tr>}
          {payments.map((payment) => <PaymentRow key={payment.id} payment={payment} voiding={voiding} />)}
        </tbody>
      </table>
    </div>
  );
}
