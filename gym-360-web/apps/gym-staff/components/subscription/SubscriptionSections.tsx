import { StatusBadge, KpiCard, formatDate, stateText, uiText } from '@gym360/ui';
import { CreditCard, CheckCircle2, Users, Dumbbell, UserCheck } from 'lucide-react';
import { type SubscriptionText, useSubscriptionText } from '@/lib/subscription-text';
import type { MySubscription } from '@/lib/hooks/useBilling';

/** A feature's name; one we have no name for shows its code as words. */
const featureName = (code: string, t: SubscriptionText) => t.featureNames[code] ?? code.replace(/_/g, ' ').replace(/\b\w/g, (c) => c.toUpperCase());

const optionalDate = (iso: string | null) => (iso ? formatDate(iso) : '—');

const limitLabel = (limit: number, t: SubscriptionText) => (limit < 0 ? t.unlimited : limit.toString());

export function CurrentPlanCard({ sub }: { sub: MySubscription }) {
  const t = useSubscriptionText();
  const states = uiText.use();
  return (
    <div className="lg:col-span-2 rounded-xl border bg-card p-6 shadow-sm">
      <div className="flex items-start justify-between mb-4">
        <div>
          <p className="text-xs uppercase text-muted-foreground tracking-wide">{t.current}</p>
          <h2 className="text-2xl font-bold mt-1">{sub.planName}</h2>
        </div>
        <div className="flex flex-col items-end gap-2">
          <StatusBadge variant={sub.isActive ? 'active' : 'inactive'} dot />
          <StatusBadge variant={sub.paymentStatus.toLowerCase() === 'paid' ? 'active' : 'overdue'} label={stateText(sub.paymentStatus, states)} />
          {sub.isTrial && <StatusBadge variant="warning" label={t.trial} />}
        </div>
      </div>

      <dl className="grid grid-cols-1 sm:grid-cols-2 gap-4 text-sm">
        <div>
          <dt className="text-muted-foreground">{t.started}</dt>
          <dd className="font-medium">{formatDate(sub.startedAt)}</dd>
        </div>
        <div>
          <dt className="text-muted-foreground">{t.expires}</dt>
          <dd className="font-medium">{formatDate(sub.expiresAt)}</dd>
        </div>
        <div>
          <dt className="text-muted-foreground">{t.lastPayment}</dt>
          <dd className="font-medium">{optionalDate(sub.lastPaymentAt)}</dd>
        </div>
        <div>
          <dt className="text-muted-foreground">{t.nextPayment}</dt>
          <dd className="font-medium">{optionalDate(sub.nextPaymentDue)}</dd>
        </div>
        {sub.overdueSince && (
          <div className="sm:col-span-2 rounded-lg bg-red-50 dark:bg-red-950/20 px-3 py-2">
            <dt className="text-red-700 dark:text-red-400 text-xs uppercase">{t.overdueSince}</dt>
            <dd className="font-medium text-red-700 dark:text-red-400">{formatDate(sub.overdueSince)}</dd>
          </div>
        )}
      </dl>
    </div>
  );
}

export function PlanLimits({ memberLimit, trainerLimit, staffLimit }: { memberLimit: number; trainerLimit: number; staffLimit: number }) {
  const t = useSubscriptionText();
  return (
    <div className="space-y-4">
      <KpiCard
        value={limitLabel(memberLimit, t)}
        label={t.memberLimit}
        icon={<Users className="h-5 w-5" />}
      />
      <KpiCard
        value={limitLabel(trainerLimit, t)}
        label={t.trainerLimit}
        icon={<UserCheck className="h-5 w-5" />}
      />
      <KpiCard
        value={limitLabel(staffLimit, t)}
        label={t.staffLimit}
        icon={<Dumbbell className="h-5 w-5" />}
      />
    </div>
  );
}

export function PlanFeatures({ enabledFeatures }: { enabledFeatures: string[] }) {
  const t = useSubscriptionText();
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <div className="flex items-center justify-between mb-4">
        <div>
          <h3 className="text-base font-semibold">{t.features}</h3>
          <p className="text-xs text-muted-foreground mt-1">
            {t.enabled(enabledFeatures.length)}
          </p>
        </div>
        <CreditCard className="h-5 w-5 text-muted-foreground" />
      </div>

      {enabledFeatures.length === 0 ? (
        <p className="text-sm text-muted-foreground">{t.noFeatures}</p>
      ) : (
        <ul className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3">
          {enabledFeatures.map((code) => (
            <li
              key={code}
              className="flex items-center gap-2 rounded-lg border bg-muted/30 px-3 py-2 text-sm"
            >
              <CheckCircle2 className="h-4 w-4 text-emerald-600 shrink-0" />
              <span>{featureName(code, t)}</span>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
