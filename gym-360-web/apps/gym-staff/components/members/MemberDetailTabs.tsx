import { useState } from 'react';
import { StatusBadge, formatCurrency, formatDate, FEATURE_FLAG_KEYS as K } from '@gym360/ui';
import type { MemberListItem, PaymentListItem } from '@gym360/ui';
import type { MemberPackage } from '@/lib/hooks/useMembers';
import { CorrectionLines } from '@/components/billing/CorrectionLines';
import { PackageButtons } from '@/components/billing/PackageButtons';
import { PackageWindow } from '@/components/billing/PackageWindow';
import type { PackageStep } from '@/lib/open-package';
import { useCorrectionText } from '@/lib/corrections-text';
import { sessionsTaken } from '@/lib/package-corrections';
import { priceText } from '@/lib/package-money';
import { MemberSessions } from '@/components/members/MemberSessions';
import { packageName, useMemberText } from '@/lib/members-text';
import { payChoiceName, usePackageText } from '@/lib/package-text';
import { stateText, uiText } from '@gym360/ui';
import { UnderlineTabs } from '@/components/UnderlineTabs';

export const MEMBER_TABS = ['Profile', 'Payments', 'Sessions'] as const;
export type MemberTab = (typeof MEMBER_TABS)[number];

/** Flag that owns each tab; Profile is always on. */
const TAB_FLAGS: Partial<Record<MemberTab, readonly string[]>> = {
  Payments: [K.GYM_FINANCE],
  Sessions: [K.PT_PACKAGES, K.PT_TRIAL_SESSIONS],
};

export function visibleMemberTabs(isEnabled: (key: string) => boolean): MemberTab[] {
  return MEMBER_TABS.filter((tab) => TAB_FLAGS[tab]?.some(isEnabled) ?? true);
}

function Field({ label, children, className = 'font-medium' }: { label: string; children: React.ReactNode; className?: string }) {
  return (
    <div><dt className="text-muted-foreground">{label}</dt><dd className={className}>{children}</dd></div>
  );
}

function ProfileTab({ member }: { member: MemberListItem }) {
  const t = useMemberText();
  return (
    <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
      <div className="rounded-xl border bg-card p-6 shadow-sm">
        <h3 className="text-sm font-semibold mb-4">{t.personal}</h3>
        <dl className="grid grid-cols-2 gap-4 text-sm">
          <Field label={t.name}><bdi>{member.name}</bdi></Field>
          <Field label={t.email} className="font-medium break-all"><bdi>{member.email}</bdi></Field>
          <Field label={t.phone}><bdi dir="ltr">{member.phone}</bdi></Field>
          <Field label={t.floor}>{t.floors[member.section] ?? member.section}</Field>
          <Field label={t.nationalId}>{member.nationalId || '—'}</Field>
          <Field label={t.status} className=""><StatusBadge variant={member.status} /></Field>
        </dl>
      </div>
      <div className="rounded-xl border bg-card p-6 shadow-sm">
        <h3 className="text-sm font-semibold mb-4">{t.membership}</h3>
        <dl className="grid grid-cols-2 gap-4 text-sm">
          <Field label={t.joined}>{formatDate(member.joinDate)}</Field>
        </dl>
      </div>
    </div>
  );
}

function PaymentsTab({ payments }: { payments: PaymentListItem[] }) {
  const t = useMemberText();
  const pay = usePackageText();
  const c = useCorrectionText();
  const ui = uiText.use();
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-4">{t.paymentHistory}</h3>
      {payments.length === 0 && <p className="text-sm text-muted-foreground">{t.noPayments}</p>}
      <div className="space-y-3">
        {payments.map((p) => (
          <div key={p.id} className="flex items-center justify-between py-2 border-b last:border-0">
            <div>
              <p className="text-sm font-medium capitalize">{pay.purposes[p.type] ?? stateText(p.type, ui)}</p>
              <p className="text-xs text-muted-foreground">{formatDate(p.createdAt)} &middot; {payChoiceName(p.method, pay)}</p>
            </div>
            <div className="text-end">
              <p className="text-sm font-medium">{p.amount < 0 ? c.givenBack(priceText(-p.amount)) : formatCurrency(p.amount)}</p>
              <StatusBadge variant={p.status} className="mt-0.5" />
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}

function usedPercent(used: number, total: number) {
  return total > 0 ? (used / total) * 100 : 0;
}

function PackageCard({ pkg: p, trainerName, memberName }: { pkg: MemberPackage; trainerName: string; memberName: string }) {
  const t = useMemberText();
  const pkg = { ...p, memberName };
  const used = Math.max(0, sessionsTaken(pkg));
  const [step, setStep] = useState<PackageStep | null>(null);
  return (
    <div className="rounded-lg border p-4">
      <div className="flex items-start justify-between gap-4">
        <div>
          <p className="text-sm font-medium" dir="auto">{packageName(p.name, t)}</p>
          <p className="text-xs text-muted-foreground mt-0.5">
            {t.coachLine} <span className="font-medium text-foreground">{trainerName}</span>
          </p>
          {p.coachLeft && p.remainingSessions > 0 && (
            <p className="text-xs text-amber-700 dark:text-amber-300 mt-0.5">{t.coachLeft}</p>
          )}
          <p className="text-xs text-muted-foreground mt-0.5">
            {[p.createdAt && t.started(formatDate(p.createdAt)), p.expiresAt && t.expires(formatDate(p.expiresAt))].filter(Boolean).join(' · ')}
          </p>
        </div>
        <div className="text-end">
          <StatusBadge variant={p.status.toLowerCase()} label={t.packageStates[p.status]} />
          <p className="text-sm font-medium mt-1">{priceText(p.totalPrice)}</p>
        </div>
      </div>
      <div className="mt-3 flex items-center gap-3">
        <div className="flex-1 h-2 rounded-full bg-muted overflow-hidden">
          <div
            className="h-full bg-emerald-500"
            style={{ width: `${usedPercent(used, p.totalSessions)}%` }}
          />
        </div>
        <p className="text-xs font-medium tabular-nums whitespace-nowrap">
          {t.used(used, p.totalSessions, p.remainingSessions)}
        </p>
      </div>
      <div className="mt-3"><PackageButtons pkg={pkg} onOpen={setStep} /></div>
      <CorrectionLines pkg={pkg} />
      <PackageWindow opened={step && { pkg, step }} onStep={setStep} onClose={() => setStep(null)} />
    </div>
  );
}

interface SessionsTabProps {
  packages: MemberPackage[];
  loading: boolean;
  trainerNameById: Map<string, string>;
  memberName: string;
}

function PackageList({ packages, loading, trainerNameById, memberName }: SessionsTabProps) {
  const t = useMemberText();
  if (loading) return <p className="text-sm text-muted-foreground">{t.loadingPackages}</p>;
  if (packages.length === 0) {
    return <p className="text-sm text-muted-foreground">{t.noPackages}</p>;
  }
  return (
    <div className="space-y-3">
      {packages.map((p) => (
        <PackageCard key={p.id} pkg={p} trainerName={trainerNameById.get(p.trainerId) ?? '—'} memberName={memberName} />
      ))}
    </div>
  );
}

function SessionsTab({ memberId, ...props }: SessionsTabProps & { memberId: string }) {
  const t = useMemberText();
  return (
    <div className="space-y-6">
      <div className="rounded-xl border bg-card p-6 shadow-sm">
        <h3 className="text-sm font-semibold mb-4">{t.packages}</h3>
        <PackageList {...props} />
      </div>
      <MemberSessions memberId={memberId} trainerNameById={props.trainerNameById} />
    </div>
  );
}

interface MemberTabBarProps {
  tabs: readonly MemberTab[];
  active: MemberTab;
  onChange: (tab: MemberTab) => void;
}

export function MemberTabBar({ tabs, active, onChange }: MemberTabBarProps) {
  const t = useMemberText();
  return <UnderlineTabs tabs={tabs} active={active} onChange={onChange} nameOf={(tab) => t.tabs[tab]} />;
}

interface MemberTabContentProps extends Omit<SessionsTabProps, 'memberName'> {
  tab: MemberTab;
  member: MemberListItem;
  payments: PaymentListItem[];
}

export function MemberTabContent({ tab, member, payments, ...sessions }: MemberTabContentProps) {
  switch (tab) {
    case 'Profile':
      return <ProfileTab member={member} />;
    case 'Payments':
      return <PaymentsTab payments={payments} />;
    case 'Sessions':
      return <SessionsTab memberId={member.id} {...sessions} memberName={member.name} />;
  }
}
