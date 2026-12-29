'use client';

import { toast } from 'sonner';
import { Trash2 } from 'lucide-react';
import { StatusBadge, formatCurrency, formatDate } from '@gym360/ui';
import { PtActions, PtCell, PtRow, PtState, PtTable } from '@/components/pt/PtTable';
import { apiErrorMessage } from '@/lib/api-error';
import { useBillingText } from '@/lib/billing-text';
import { usePayments, useVoidPayment } from '@/lib/hooks/useBilling';
import { payChoiceName, usePackageText } from '@/lib/package-text';

type Payment = NonNullable<ReturnType<typeof usePayments>['data']>[number];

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
    <PtRow>
      <PtCell className="font-medium"><bdi>{payment.memberName}</bdi></PtCell>
      <PtCell className="capitalize">{p.purposes[payment.type] ?? payment.type?.replace(/_/g, ' ')}</PtCell>
      <PtCell className="capitalize">{payChoiceName(payment.method, p)}</PtCell>
      <PtCell className="font-medium">{formatCurrency(payment.amount)}</PtCell>
      <PtCell><StatusBadge variant={payment.status} /></PtCell>
      <PtCell>{formatDate(payment.createdAt)}</PtCell>
      <PtActions>
        {payment.status === 'completed' && (
          <button
            onClick={() => voiding.ask(payment)}
            disabled={voiding.busy}
            className="inline-flex items-center gap-1 rounded-md border border-red-200 bg-red-50 px-2 py-1 text-xs text-red-700 hover:bg-red-100 disabled:opacity-50"
          >
            <Trash2 className="h-3 w-3" /> {t.void}
          </button>
        )}
      </PtActions>
    </PtRow>
  );
}

/** The latest payments; one written by mistake can be taken back, with the reason. */
export function PaymentsTable({ payments }: { payments: Payment[] }) {
  const t = useBillingText();
  const voiding = useVoiding();
  if (payments.length === 0) return <PtState text={t.noPayments} />;
  return (
    <PtTable head={[t.member, t.type, t.method, t.amount, t.status, t.date, '']}>
      {payments.map((payment) => <PaymentRow key={payment.id} payment={payment} voiding={voiding} />)}
    </PtTable>
  );
}
