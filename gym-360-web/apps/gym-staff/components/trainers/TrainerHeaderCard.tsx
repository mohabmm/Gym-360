import { StatusBadge, KpiCard, formatCurrency, FEATURE_FLAG_KEYS as K } from '@gym360/ui';
import type { TrainerListItem } from '@gym360/ui';
import { trainerStanding } from '@/lib/trainer-standing';
import { useTrainerText, type TrainerText } from '@/lib/trainers-text';
import { Star, Users, DollarSign, Mail, Phone } from 'lucide-react';

function initialsOf(name: string | undefined) {
  return (name ?? '').split(' ').map((n) => n[0]).join('').toUpperCase().slice(0, 2);
}

function rateLabel(loading: boolean, rate: number | null, t: TrainerText) {
  if (loading) return '…';
  return rate !== null ? formatCurrency(rate) : t.notSet;
}

function ContactLine({ trainer }: { trainer: TrainerListItem }) {
  const t = useTrainerText();
  return (
    <div className="flex flex-wrap items-center gap-x-4 gap-y-1 mt-2 text-sm">
      <span className="inline-flex items-center gap-1.5 text-muted-foreground">
        <Mail className="h-3.5 w-3.5" />
        {trainer.email ? (
          <a href={`mailto:${trainer.email}`} className="hover:text-primary hover:underline">
            {trainer.email}
          </a>
        ) : (
          <span className="italic">{t.noEmail}</span>
        )}
      </span>
      {trainer.phone && (
        <span className="inline-flex items-center gap-1.5 text-muted-foreground">
          <Phone className="h-3.5 w-3.5" />
          <a href={`tel:${trainer.phone}`} dir="ltr" className="hover:text-primary hover:underline">
            {trainer.phone}
          </a>
        </span>
      )}
    </div>
  );
}

export function TrainerHeaderCard({ trainer }: { trainer: TrainerListItem }) {
  return (
    <div className="rounded-xl border border-border bg-card p-6 shadow-sm">
      <div className="flex items-start gap-5">
        <div className="flex h-16 w-16 shrink-0 items-center justify-center rounded-full bg-primary/10 text-primary font-heading font-bold text-xl">
          {initialsOf(trainer.name)}
        </div>
        <div className="flex-1">
          <div className="flex items-center gap-3 flex-wrap">
            <h2 className="text-xl font-heading font-bold">{trainer.name}</h2>
            <StatusBadge variant={trainer.status} />
          </div>
          <ContactLine trainer={trainer} />
          <div className="flex flex-wrap gap-2 mt-3">
            {trainer.specializations.map((spec) => (
              <span
                key={spec}
                className="px-2.5 py-0.5 rounded-full bg-primary/10 text-primary text-xs font-medium"
              >
                {spec}
              </span>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}

interface TrainerKpisProps {
  trainer: TrainerListItem;
  rateLoading: boolean;
  currentRate: number | null;
  isEnabled: (key: string) => boolean;
}

const KPI_COLS: Record<number, string> = { 2: 'sm:grid-cols-2', 3: 'sm:grid-cols-3', 4: 'sm:grid-cols-4' };

/** KPI cards; score, rating and rate belong to coach.leaderboard, pt.coach_ratings and gym.finance. */
export function TrainerKpis({ trainer, rateLoading, currentRate, isEnabled }: TrainerKpisProps) {
  const t = useTrainerText();
  const { rating, score } = trainerStanding(trainer, isEnabled, t);
  const cards = [
    <KpiCard key="clients" value={trainer.activeMemberCount.toString()} label={t.activeClients} icon={<Users className="h-5 w-5" />} variant="default" />,
    score && (
      <KpiCard key="score" value={score} label={t.monthlyScore} icon={<Star className="h-5 w-5" />} variant="info" />
    ),
    rating && (
      <KpiCard key="rating" value={rating} label={t.averageRating} icon={<Star className="h-5 w-5" />} variant="success" />
    ),
    isEnabled(K.GYM_FINANCE) && (
      <KpiCard key="rate" value={rateLabel(rateLoading, currentRate, t)} label={t.sessionRate} icon={<DollarSign className="h-5 w-5" />} variant="default" />
    ),
  ].filter(Boolean);
  return <div className={`grid grid-cols-1 gap-4 ${KPI_COLS[cards.length] ?? ''}`}>{cards}</div>;
}
