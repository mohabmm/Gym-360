'use client';

import { useState } from 'react';
import { KpiCard, PageHeader, FEATURE_FLAG_KEYS as K } from '@gym360/ui';
import { Banknote, Gift, CheckCircle2, Percent, Tag } from 'lucide-react';
import { emptyRow, usePtDashboard, type PtCoachRow, type PtTotals } from '@/lib/hooks/usePt';
import { priceText } from '@/lib/package-money';
import { usePtText, type PtText } from '@/lib/pt-text';
import { PtCell, PtRow, PtState, PtTable } from '@/components/pt/PtTable';
import { PlanSummarySection } from '@/components/pt/plans/PlanSummarySection';
import { useStaffFlags } from '@/lib/feature-flags';

const PERIODS = [7, 30, 90] as const;

const percent = (rate: number) => `${Math.round(rate ?? 0)}%`;  // API sends 0–100

/** Paid packages sold under a coach in the period: first-time ones plus renewals. */
const sold = (row: PtCoachRow) => (row.newPaidPackages ?? 0) + (row.renewals ?? 0);

function PeriodPicker({ days, onChange, t }: { days: number; onChange: (d: number) => void; t: PtText }) {
  return (
    <div className="inline-flex rounded-lg border bg-card p-1">
      {PERIODS.map((d) => (
        <button
          key={d}
          onClick={() => onChange(d)}
          className={`rounded-md px-3 py-1.5 text-sm ${d === days ? 'bg-primary text-primary-foreground' : 'hover:bg-muted'}`}
        >
          {t.period(d)}
        </button>
      ))}
    </div>
  );
}

/** What stays in the till of the packages' money; nothing where an older server does not say. */
function MoneyCard({ totals: { moneyReceived: received, moneyGivenBack }, t }: { totals: PtTotals; t: PtText }) {
  if (received == null) return null;
  const back = moneyGivenBack ?? 0;
  const label = back > 0 ? t.moneyKept(priceText(received), priceText(back)) : t.moneyIn;
  return <KpiCard value={priceText(received - back)} label={label} icon={<Banknote className="h-5 w-5" />} variant="success" />;
}

function Totals({ totals, t }: { totals: PtTotals; t: PtText }) {
  return (
    <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-[repeat(auto-fit,minmax(11rem,1fr))]">
      <MoneyCard totals={totals} t={t} />
      <KpiCard value={String(sold(totals))} label={`${t.packagesSold} (${t.renewals}: ${totals.renewals})`} icon={<Tag className="h-5 w-5" />} variant="info" />
      <KpiCard value={percent(totals.conversionRate)} label={t.conversion} icon={<Percent className="h-5 w-5" />} variant="success" />
      <KpiCard value={`${totals.trialsConverted} / ${totals.trialsFinished}`} label={`${t.trialsConverted} / ${t.trialsFinished}`} icon={<Gift className="h-5 w-5" />} variant="default" />
      <KpiCard value={String(totals.sessionsLogged)} label={t.sessionsLogged} icon={<CheckCircle2 className="h-5 w-5" />} variant="default" />
    </div>
  );
}

/** pt.owner_dashboard — packages sold per coach (best seller first), trial-to-paid conversion, renewals, sessions logged. */
export default function PtDashboardPage() {
  const t = usePtText();
  const [days, setDays] = useState<number>(30);
  const { data, isLoading, isLoadingError: isError } = usePtDashboard(days);
  const totals = data?.totals ?? emptyRow();
  const coaches = data?.coaches ?? [];
  const { isEnabled } = useStaffFlags();

  return (
    <div className="space-y-6">
      <PageHeader title={t.dashTitle} description={t.dashDescription} actions={<PeriodPicker days={days} onChange={setDays} t={t} />} />
      {isError ? <PtState text={t.loadError} /> : <Totals totals={totals} t={t} />}
      <h2 className="text-lg font-semibold">{t.perCoach}</h2>
      {!isLoading && !isError && coaches.length === 0 && <PtState text={t.noCoaches} />}
      {coaches.length > 0 && (
        <PtTable head={[t.coach, t.packagesSold, t.newPackages, t.renewals, t.trialsFinished, t.trialsConverted, t.conversion, t.sessionsLogged]}>
          {coaches.map((c) => (
            <PtRow key={c.trainerId}>
              <PtCell className="font-medium">{c.trainerName}</PtCell>
              <PtCell className="font-semibold">{sold(c)}</PtCell>
              <PtCell>{c.newPaidPackages}</PtCell>
              <PtCell>{c.renewals}</PtCell>
              <PtCell>{c.trialsFinished}</PtCell>
              <PtCell>{c.trialsConverted}</PtCell>
              <PtCell>{percent(c.conversionRate)}</PtCell>
              <PtCell>{c.sessionsLogged}</PtCell>
            </PtRow>
          ))}
        </PtTable>
      )}
      <p className="text-xs text-muted-foreground">{t.soldNote}</p>
      <p className="text-xs text-muted-foreground">{t.conversionNote}</p>
      <PlanSummarySection enabled={isEnabled(K.PT_TRAINING_PLAN)} />
    </div>
  );
}
