import Link from 'next/link';
import { StatusBadge, formatCurrency, getRelativeTime, formatTime } from '@gym360/ui';
import type { GymClass, PaymentListItem } from '@gym360/ui';
import { UserPlus, CreditCard, CalendarDays, Megaphone, Trophy, Clock } from 'lucide-react';
import { ClassBadge } from '@/components/classes/ClassBadge';
import { usePackageText } from '@/lib/package-text';
import type { TrainerRankingEntry } from '@/lib/hooks/useGamification';
import type { AttentionItem } from '@/lib/dashboard-stats';
import { useHomeText, type HomeText } from '@/lib/home-text';

export function TodaySchedule({ classes }: { classes: GymClass[] }) {
  const t = useHomeText();
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-4 flex items-center gap-2">
        <Clock className="h-4 w-4 text-primary" />
        {t.schedule}
      </h3>
      {classes.length === 0 && <p className="text-xs text-muted-foreground">{t.noClassesToday}</p>}
      <div className="space-y-3">
        {classes.map((cls) => (
          <div key={cls.id} className="flex items-center gap-3 py-2 border-b last:border-0">
            <div className="w-1 h-10 rounded-full" style={{ backgroundColor: cls.color ?? '#C41E3A' }} />
            <div className="flex-1">
              <p className="text-sm font-medium">{cls.name}</p>
              <p className="text-xs text-muted-foreground">
                {formatTime(cls.startTime)} - {formatTime(cls.endTime)} &middot; {cls.trainerName}
              </p>
            </div>
            <div className="text-end">
              <p className="text-sm font-medium">{cls.enrolledCount}/{cls.capacity}</p>
              <ClassBadge status={cls.status} className="mt-0.5" />
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}

const quickActions = (t: HomeText) => [
  { href: '/members', label: t.addMember, Icon: UserPlus },
  { href: '/billing', label: t.recordPayment, Icon: CreditCard },
  { href: '/classes', label: t.createClass, Icon: CalendarDays },
  { href: '/announcements', label: t.sendAnnouncement, Icon: Megaphone },
];

/** Quick links; `isAllowed` drops actions whose feature is OFF for the gym. */
export function QuickActions({ isAllowed = () => true }: { isAllowed?: (href: string) => boolean }) {
  const actions = quickActions(useHomeText()).filter((a) => isAllowed(a.href));
  if (actions.length < 2) return null;
  return (
    <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
      {actions.map(({ href, label, Icon }) => (
        <Link key={href} href={href} className="flex flex-col items-center gap-2 rounded-xl border bg-card p-4 shadow-sm hover:shadow-md hover:border-primary/30 transition-all">
          <div className="flex h-10 w-10 items-center justify-center rounded-lg bg-primary/10 text-primary"><Icon className="h-5 w-5" /></div>
          <span className="text-sm font-medium">{label}</span>
        </Link>
      ))}
    </div>
  );
}

export function TopClasses({ classes }: { classes: GymClass[] }) {
  const t = useHomeText();
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-4">{t.topClasses}</h3>
      <div className="space-y-3">
        {[...classes].sort((a, b) => b.enrolledCount - a.enrolledCount).slice(0, 4).map((cls) => (
          <div key={cls.id} className="flex items-center justify-between py-2 border-b last:border-0">
            <div>
              <p className="text-sm font-medium">{cls.name}</p>
              <p className="text-xs text-muted-foreground">{cls.trainerName}</p>
            </div>
            <span className="text-sm font-medium">{cls.enrolledCount}/{cls.capacity}</span>
          </div>
        ))}
      </div>
    </div>
  );
}

/** What waits for somebody, each line leading to where it is done. `ready` is false until every list was read. */
export function NeedsAttention({ items, ready }: { items: AttentionItem[]; ready: boolean }) {
  const t = useHomeText();
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-4">{t.attention}</h3>
      {items.length === 0 && ready && <p className="text-xs text-muted-foreground py-2">{t.allDone}</p>}
      <div className="grid grid-cols-1 gap-x-8 md:grid-cols-2 xl:grid-cols-3">
        {items.map(({ what, count, href, color }) => (
          <Link key={what} href={href} className="flex items-center gap-3 border-b py-3 hover:underline">
            <span className={`h-2 w-2 shrink-0 rounded-full ${color}`} />
            <span className="flex-1">
              <span className="block text-sm font-medium">{t[what].title}</span>
              <span className="block text-xs text-muted-foreground">{t[what].count(count)}</span>
            </span>
          </Link>
        ))}
      </div>
    </div>
  );
}

function RatingStars({ rating }: { rating: number }) {
  return (
    <div className="flex items-center justify-center gap-1 mt-2">
      {Array.from({ length: 5 }).map((_, i) => (
        <svg key={i} className={`h-4 w-4 ${i < Math.round(rating) ? 'text-[#D4AF37]' : 'text-gray-300'}`} fill="currentColor" viewBox="0 0 20 20">
          <path d="M9.049 2.927c.3-.921 1.603-.921 1.902 0l1.07 3.292a1 1 0 00.95.69h3.462c.969 0 1.371 1.24.588 1.81l-2.8 2.034a1 1 0 00-.364 1.118l1.07 3.292c.3.921-.755 1.688-1.54 1.118l-2.8-2.034a1 1 0 00-1.175 0l-2.8 2.034c-.784.57-1.838-.197-1.539-1.118l1.07-3.292a1 1 0 00-.364-1.118L2.98 8.72c-.783-.57-.38-1.81.588-1.81h3.461a1 1 0 00.951-.69l1.07-3.292z" />
        </svg>
      ))}
      <span className="text-sm ms-1">{rating}</span>
    </div>
  );
}

export function CoachOfMonth({ top }: { top: TrainerRankingEntry | undefined }) {
  const t = useHomeText();
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-4 flex items-center gap-2">
        <Trophy className="h-4 w-4 text-[#D4AF37]" />
        {t.coachOfMonth}
      </h3>
      {top && (
        <div className="text-center py-4">
          <div className="h-16 w-16 rounded-full bg-[#D4AF37]/10 flex items-center justify-center text-[#D4AF37] font-heading font-bold text-xl mx-auto mb-3">
            {top.trainerName?.split(' ').slice(-1)[0]?.[0]}
          </div>
          <p className="font-semibold">{top.trainerName}</p>
          {top.rating !== null && <RatingStars rating={top.rating} />}
        </div>
      )}
    </div>
  );
}

export function RecentActivity({ payments }: { payments: PaymentListItem[] }) {
  const t = useHomeText();
  const p = usePackageText();
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-4">{t.recent}</h3>
      <div className="space-y-3">
        {payments.slice(0, 5).map((payment) => (
          <div key={payment.id} className="flex items-center justify-between py-2 border-b last:border-0">
            <div className="flex items-center gap-3">
              <div className="flex h-8 w-8 items-center justify-center rounded-lg bg-primary/10 text-primary">
                <CreditCard className="h-4 w-4" />
              </div>
              <div>
                <p className="text-sm font-medium"><bdi>{payment.memberName}</bdi> - {p.purposes[payment.type] ?? payment.type}</p>
                <p className="text-xs text-muted-foreground">{getRelativeTime(payment.createdAt)}</p>
              </div>
            </div>
            <div className="text-end">
              <p className="text-sm font-medium">{formatCurrency(payment.amount)}</p>
              <StatusBadge variant={payment.status} className="mt-0.5" />
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}
