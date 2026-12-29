import Link from 'next/link';
import { StatusBadge, FEATURE_FLAG_KEYS as K, formatDate, formatDateTime } from '@gym360/ui';
import type { TrainerListItem } from '@gym360/ui';
import { Star } from 'lucide-react';
import { trainerStanding } from '@/lib/trainer-standing';
import { UnderlineTabs } from '@/components/UnderlineTabs';
import { useTrainerText } from '@/lib/trainers-text';
import type { TrainerClientItem, TrainerRating, TrainerSessionItem } from '@/lib/hooks/useTrainers';

/** The member behind an id; the sessions and the ratings carry ids only. */
type NameOf = (memberId: string) => string;

export const TRAINER_TABS = ['Profile', 'Members', 'Sessions', 'Ratings', 'Earnings'] as const;
export type TrainerTab = (typeof TRAINER_TABS)[number];

/** Flag that owns each tab; Profile and Members (coach assignment) are always on. */
const TAB_FLAGS: Partial<Record<TrainerTab, readonly string[]>> = {
  Sessions: [K.PT_DUAL_SESSION_LOGGING],
  Ratings: [K.PT_COACH_RATINGS],
  Earnings: [K.GYM_FINANCE],
};

export function visibleTrainerTabs(isEnabled: (key: string) => boolean): TrainerTab[] {
  return TRAINER_TABS.filter((tab) => TAB_FLAGS[tab]?.some(isEnabled) ?? true);
}

interface TrainerTabBarProps {
  tabs: readonly TrainerTab[];
  active: TrainerTab;
  onChange: (tab: TrainerTab) => void;
}

export function TrainerTabBar({ tabs, active, onChange }: TrainerTabBarProps) {
  const t = useTrainerText();
  return <UnderlineTabs tabs={tabs} active={active} onChange={onChange} nameOf={(tab) => t.tabs[tab]} />;
}

function NotProvided() {
  const t = useTrainerText();
  return <span className="text-muted-foreground italic">{t.notProvided}</span>;
}

function InfoItem({ label, className = 'mt-1 font-medium', wide, children }: { label: string; className?: string; wide?: boolean; children: React.ReactNode }) {
  return (
    <div className={wide ? 'sm:col-span-2' : undefined}>
      <dt className="text-muted-foreground font-medium">{label}</dt>
      <dd className={className}>{children}</dd>
    </div>
  );
}

function SpecializationChips({ specs }: { specs: string[] }) {
  const t = useTrainerText();
  if (specs.length === 0) return <span className="text-muted-foreground italic text-xs">{t.noneListed}</span>;
  return (
    <>
      {specs.map((s) => (
        <span key={s} className="px-2.5 py-0.5 rounded-full bg-accent text-accent-foreground text-xs font-medium border">
          {s}
        </span>
      ))}
    </>
  );
}

export function TrainerProfileTab({ trainer, isEnabled }: { trainer: TrainerListItem; isEnabled: (key: string) => boolean }) {
  const t = useTrainerText();
  const { rating, score } = trainerStanding(trainer, isEnabled, t);
  return (
    <div className="rounded-xl border border-border bg-card p-6 shadow-sm">
      <h3 className="font-heading font-semibold mb-4">{t.information}</h3>
      <dl className="grid grid-cols-1 sm:grid-cols-2 gap-y-4 gap-x-6 text-sm">
        <InfoItem label={t.status} className="mt-1">
          <StatusBadge variant={trainer.status} />
        </InfoItem>
        <InfoItem label={t.email} className="mt-1 font-medium break-all">
          {trainer.email ? (
            <a href={`mailto:${trainer.email}`} className="hover:text-primary hover:underline">
              {trainer.email}
            </a>
          ) : (
            <NotProvided />
          )}
        </InfoItem>
        <InfoItem label={t.phone}>
          {trainer.phone ? (
            <a href={`tel:${trainer.phone}`} dir="ltr" className="hover:text-primary hover:underline">
              {trainer.phone}
            </a>
          ) : (
            <NotProvided />
          )}
        </InfoItem>
        <InfoItem label={t.activeClients}>{trainer.activeMemberCount}</InfoItem>
        {score && <InfoItem label={t.monthlyScore}>{score}</InfoItem>}
        {rating && (
          <InfoItem label={t.rating} className="mt-1 flex items-center gap-1.5 font-medium">
            <Star className="h-4 w-4 fill-amber-400 text-amber-400" />
            {rating}
          </InfoItem>
        )}
        <InfoItem label={t.specializations} className="mt-2 flex flex-wrap gap-2" wide>
          <SpecializationChips specs={trainer.specializations} />
        </InfoItem>
        <InfoItem label={t.bio} className="mt-1 whitespace-pre-line leading-relaxed" wide>
          {trainer.bio?.trim() ? (
            trainer.bio
          ) : (
            <span className="text-muted-foreground italic">{t.noBio}</span>
          )}
        </InfoItem>
      </dl>
    </div>
  );
}

/** Loading / empty / list switch shared by the Members and Sessions tabs. */
function AsyncList<T>({ loading, items, loadingText, emptyText, children }: {
  loading: boolean;
  items: T[] | undefined;
  loadingText: string;
  emptyText: string;
  children: (items: T[]) => React.ReactNode;
}) {
  if (loading) return <div className="p-10 text-center text-sm text-muted-foreground">{loadingText}</div>;
  if (!items || items.length === 0) return <div className="p-10 text-center text-sm text-muted-foreground">{emptyText}</div>;
  return <div className="divide-y divide-border">{children(items)}</div>;
}

function clientContactLine(c: TrainerClientItem) {
  const separator = c.memberNumber && (c.email || c.phone) ? ' · ' : '';
  return `${c.memberNumber ? `#${c.memberNumber}` : ''}${separator}${c.email ?? c.phone ?? ''}`;
}

function ClientRow({ client: c }: { client: TrainerClientItem }) {
  const t = useTrainerText();
  return (
    <Link
      href={`/members/${c.id}`}
      className="flex items-center justify-between px-6 py-4 hover:bg-muted/30 transition-colors"
    >
      <div>
        <p className="font-medium text-sm">{c.name}</p>
        <p className="text-xs text-muted-foreground mt-0.5">{clientContactLine(c)}</p>
      </div>
      <span className="text-xs text-muted-foreground">
        {t.joined(formatDate(c.joinedAt))}
      </span>
    </Link>
  );
}

export function TrainerMembersTab({ trainer, clients, loading }: { trainer: TrainerListItem; clients: TrainerClientItem[] | undefined; loading: boolean }) {
  const t = useTrainerText();
  return (
    <div className="rounded-xl border border-border bg-card shadow-sm overflow-hidden">
      <div className="flex items-center justify-between p-6 border-b border-border">
        <div>
          <h3 className="font-heading font-semibold">{t.assignedClients}</h3>
          <p className="text-xs text-muted-foreground mt-1">
            {t.trainingWith(trainer.activeMemberCount, trainer.name)}
          </p>
        </div>
      </div>
      <AsyncList items={clients} loading={loading} loadingText={t.loadingClients} emptyText={t.noClients}>
        {(items) => items.map((c) => <ClientRow key={c.id} client={c} />)}
      </AsyncList>
    </div>
  );
}

function SessionRow({ session: s, member }: { session: TrainerSessionItem; member: string }) {
  const t = useTrainerText();
  return (
    <div className="flex items-center justify-between px-6 py-3 text-sm">
      <div>
        <p className="font-medium">{formatDateTime(s.scheduledStart)}</p>
        <p className="text-xs text-muted-foreground mt-0.5"><bdi>{member}</bdi>{s.type ? ` · ${t.sessionKinds[s.type] ?? s.type}` : ''}</p>
      </div>
      <StatusBadge variant={s.status.replace(/([a-z])([A-Z])/g, '$1_$2').toLowerCase()} />
    </div>
  );
}

export function TrainerSessionsTab({ sessions, loading, nameOf }: { sessions: TrainerSessionItem[] | undefined; loading: boolean; nameOf: NameOf }) {
  const t = useTrainerText();
  return (
    <div className="rounded-xl border border-border bg-card shadow-sm overflow-hidden">
      <div className="p-6 border-b border-border">
        <h3 className="font-heading font-semibold">{t.sessionHistory}</h3>
        <p className="text-xs text-muted-foreground mt-1">{t.sessionHint}</p>
      </div>
      <AsyncList items={sessions} loading={loading} loadingText={t.loadingSessions} emptyText={t.noSessions}>
        {(items) => items.map((s) => <SessionRow key={s.id} session={s} member={nameOf(s.memberId)} />)}
      </AsyncList>
    </div>
  );
}

function RatingRow({ rating: r, from }: { rating: TrainerRating; from: string }) {
  return (
    <div className="px-6 py-4 text-sm">
      <div className="flex items-center justify-between gap-3">
        <p className="font-medium">{from}</p>
        <span className="flex items-center gap-1.5 font-medium">
          <Star className="h-4 w-4 fill-amber-400 text-amber-400" /> {r.stars}/5
        </span>
      </div>
      {r.comment && <p className="mt-1" dir="auto">{r.comment}</p>}
      <p className="text-xs text-muted-foreground mt-1">{formatDate(r.createdAt)}</p>
    </div>
  );
}

export function TrainerRatingsTab({ ratings, loading, nameOf }: { ratings: TrainerRating[] | undefined; loading: boolean; nameOf: NameOf }) {
  const t = useTrainerText();
  return (
    <div className="rounded-xl border border-border bg-card shadow-sm overflow-hidden">
      <div className="flex items-center justify-between p-6 border-b border-border flex-wrap gap-2">
        <h3 className="font-heading font-semibold">{t.clientRatings}</h3>
        <p className="text-xs text-amber-700 bg-amber-50 border border-amber-200 px-2.5 py-1 rounded-lg">{t.onlyManagers}</p>
      </div>
      <AsyncList items={ratings} loading={loading} loadingText={t.loadingRatings} emptyText={t.noRatings}>
        {(items) => items.map((r) => <RatingRow key={r.id} rating={r} from={nameOf(r.clientId)} />)}
      </AsyncList>
    </div>
  );
}
