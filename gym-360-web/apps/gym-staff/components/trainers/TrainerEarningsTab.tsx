import { Edit } from 'lucide-react';
import { formatCurrency, formatDate } from '@gym360/ui';
import { useTrainerText } from '@/lib/trainers-text';
import type { TrainerEarnings, TrainerRate } from '@/lib/hooks/useTrainerEarnings';

interface RateCardProps {
  rate: TrainerRate | null | undefined;
  loading: boolean;
  onEditRate: () => void;
}

function RateValue({ rate, loading, onEditRate }: RateCardProps) {
  const t = useTrainerText();
  const currentRate = rate?.ratePerSession ?? null;
  if (loading) return <p className="text-sm text-muted-foreground">{t.loadingRate}</p>;
  if (currentRate !== null) {
    return (
      <div className="flex items-baseline gap-2">
        <span className="text-3xl font-heading font-bold text-primary">{currentRate}</span>
        <span className="text-lg font-medium text-muted-foreground">{t.perSession}</span>
      </div>
    );
  }
  return (
    <div className="flex items-center gap-3 text-sm text-muted-foreground">
      <span>{t.noRate}</span>
      <button
        onClick={onEditRate}
        className="text-primary hover:underline font-medium"
      >
        {t.setRate}
      </button>
    </div>
  );
}

function RateCard(props: RateCardProps) {
  const t = useTrainerText();
  return (
    <div className="rounded-xl border border-border bg-card p-6 shadow-sm">
      <div className="flex items-center justify-between mb-4">
        <h3 className="font-heading font-semibold">{t.sessionRate}</h3>
        <button
          onClick={props.onEditRate}
          className="inline-flex items-center gap-2 rounded-lg border border-border px-3 py-1.5 text-sm font-medium hover:bg-muted transition-colors"
        >
          <Edit className="h-4 w-4" /> {t.editRate}
        </button>
      </div>
      <RateValue {...props} />
      {props.rate?.effectiveFrom && (
        <p className="text-xs text-muted-foreground mt-2">
          {t.effective(formatDate(props.rate.effectiveFrom))}
        </p>
      )}
    </div>
  );
}

function SessionBreakdown({ records }: { records: TrainerEarnings['records'] }) {
  const t = useTrainerText();
  if (records.length === 0) {
    return <p className="text-sm text-muted-foreground">{t.noneThisMonth}</p>;
  }
  return (
    <div>
      <h4 className="text-sm font-medium text-muted-foreground mb-3">{t.breakdown}</h4>
      <div className="divide-y divide-border rounded-lg border border-border overflow-hidden">
        {records.map((record) => (
          <div
            key={record.sessionId}
            className="flex items-center justify-between px-4 py-3 text-sm hover:bg-muted/20 transition-colors"
          >
            <div>
              <p className="font-medium font-mono text-xs text-muted-foreground">
                {t.session} <bdi>{record.sessionId.slice(0, 8)}…</bdi>
              </p>
              <p className="text-xs text-muted-foreground">
                {formatDate(record.earnedAt)}
              </p>
            </div>
            <span className="font-semibold text-primary">{formatCurrency(record.rateApplied)}</span>
          </div>
        ))}
      </div>
    </div>
  );
}

function EarningsSummary({ earnings, loading }: { earnings: TrainerEarnings | undefined; loading: boolean }) {
  const t = useTrainerText();
  if (loading) return <p className="text-sm text-muted-foreground">{t.earningsLoading}</p>;
  if (!earnings) return <p className="text-sm text-muted-foreground">{t.earningsFailed}</p>;
  return (
    <>
      <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 mb-6">
        <div className="rounded-lg bg-muted/40 p-4">
          <p className="text-xs text-muted-foreground font-medium">{t.totalSessions}</p>
          <p className="text-2xl font-heading font-bold mt-1">{earnings.totalSessions}</p>
        </div>
        <div className="rounded-lg bg-muted/40 p-4">
          <p className="text-xs text-muted-foreground font-medium">{t.totalEarned}</p>
          <p className="text-2xl font-heading font-bold mt-1 text-primary">
            {formatCurrency(earnings.totalEarningsEgp)}
          </p>
        </div>
      </div>
      <SessionBreakdown records={earnings.records} />
    </>
  );
}

interface Props extends RateCardProps {
  earnings: TrainerEarnings | undefined;
  earningsLoading: boolean;
}

export function TrainerEarningsTab({ earnings, earningsLoading, ...rate }: Props) {
  const t = useTrainerText();
  return (
    <div className="space-y-4">
      {/* Rate configuration card */}
      <RateCard {...rate} />

      {/* Monthly earnings summary */}
      <div className="rounded-xl border border-border bg-card p-6 shadow-sm">
        <h3 className="font-heading font-semibold mb-4">{t.thisMonth}</h3>
        <EarningsSummary earnings={earnings} loading={earningsLoading} />
      </div>
    </div>
  );
}
