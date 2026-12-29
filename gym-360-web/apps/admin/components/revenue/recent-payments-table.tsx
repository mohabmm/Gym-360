import { StatusBadge, formatCurrency, formatDate } from '@gym360/ui';
import { wordFor, paymentDate, type PaymentRow } from '@/lib/gym-revenue';
import { useGymText, type GymText } from '@/lib/gyms-text';

type Props = {
  recent: PaymentRow[];
  totalCount: number;
};

const headers = (t: GymText) =>
  [t.receipt, t.member, t.purpose, t.method, t.amount, t.status, t.date].map((label) => ({ label, align: label === t.amount ? 'text-end' : 'text-start' }));

function PaymentRowView({ p }: { p: PaymentRow }) {
  const t = useGymText();
  return (
    <tr className="border-b last:border-0 hover:bg-muted/40">
      <td className="py-2.5 px-4 font-mono text-xs">{p.receiptNumber}</td>
      <td className="py-2.5 px-4 font-medium">{p.memberName ?? '—'}</td>
      <td className="py-2.5 px-4 capitalize">{wordFor(t.purposes, p.purpose)}</td>
      <td className="py-2.5 px-4 capitalize">{wordFor(t.methods, p.paymentMethod)}</td>
      <td className="py-2.5 px-4 text-end font-medium">{formatCurrency(p.amount)}</td>
      <td className="py-2.5 px-4">
        <StatusBadge variant={p.status.toLowerCase()} />
      </td>
      <td className="py-2.5 px-4 text-muted-foreground">{formatDate(paymentDate(p))}</td>
    </tr>
  );
}

function PaymentsBody({ recent }: Omit<Props, 'totalCount'>) {
  const t = useGymText();
  if (recent.length === 0) {
    return (
      <div className="p-10 text-center text-sm text-muted-foreground">
        {t.noPayments}
      </div>
    );
  }
  return (
    <div className="overflow-x-auto">
      <table className="w-full text-sm">
        <thead>
          <tr className="border-b bg-muted/50 text-xs uppercase tracking-wide text-muted-foreground">
            {headers(t).map((h) => (
              <th key={h.label} className={`${h.align} py-2.5 px-4 font-semibold`}>
                {h.label}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {recent.map((p) => (
            <PaymentRowView key={p.id} p={p} />
          ))}
        </tbody>
      </table>
    </div>
  );
}

export function RecentPaymentsTable({ recent, totalCount }: Props) {
  const t = useGymText();
  return (
    <div className="rounded-xl border bg-card shadow-sm overflow-hidden">
      <div className="flex items-center justify-between px-6 py-4 border-b">
        <div>
          <h4 className="text-sm font-semibold">{t.recentPayments}</h4>
          <p className="text-xs text-muted-foreground mt-0.5">
            {t.lastPayments(totalCount)}
          </p>
        </div>
      </div>
      <PaymentsBody recent={recent} />
    </div>
  );
}
