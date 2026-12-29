'use client';

import { useState } from 'react';
import Link from 'next/link';
import { FEATURE_FLAG_KEYS as K, formatDate } from '@gym360/ui';
import { useStaffFlags } from '@/lib/feature-flags';
import { type ActivePackage, useActivePackages, useCancelledPackages, useOwedPackages } from '@/lib/hooks/useBilling';
import { packageName, useMemberText } from '@/lib/members-text';
import { usePackageText } from '@/lib/package-text';
import { useCorrectionText } from '@/lib/corrections-text';
import type { CorrectablePackage } from '@/lib/package-corrections';
import { usePtText } from '@/lib/pt-text';
import { PtCell, PtState, PtTable } from '@/components/pt/PtTable';
import { PackageMoneyButton } from './PackageMoneyButton';
import { CorrectionLines, WrongSaleButton } from './WrongSale';

type Shown = 'active' | 'owed' | 'cancelled';

const correctable = ({ remaining, total, ...pkg }: ActivePackage): CorrectablePackage => ({ ...pkg, remainingSessions: remaining, totalSessions: total });

function SessionsLeft({ pkg }: { pkg: ActivePackage }) {
  const pt = usePtText();
  return (
    <div className="flex items-center gap-2">
      <div className="h-1.5 w-20 rounded-full bg-muted overflow-hidden">
        <div className="h-full bg-primary" style={{ width: `${(pkg.remaining / pkg.total) * 100}%` }} />
      </div>
      <span className="text-xs text-muted-foreground">{pt.sessionsLeft(pkg)}</span>
    </div>
  );
}

/** Their page, unless they were removed: then only the name, and that they left. */
function MemberName({ pkg }: { pkg: ActivePackage }) {
  const t = usePackageText();
  if (pkg.memberId && !pkg.memberLeft) return <Link href={`/members/${pkg.memberId}`} className="hover:underline">{pkg.memberName}</Link>;
  return <>{pkg.memberName}{pkg.memberLeft && <span className="block text-xs text-muted-foreground">{t.noLongerMember}</span>}</>;
}

function Row({ pkg, withEnd }: { pkg: ActivePackage; withEnd: boolean }) {
  const m = useMemberText();
  return (
    <tr className="hover:bg-muted/50">
      <PtCell className="font-medium"><MemberName pkg={pkg} /></PtCell>
      <PtCell>{packageName(pkg.templateName, m)}</PtCell>
      <PtCell>{pkg.status === 'Cancelled' ? <CorrectionLines pkg={correctable(pkg)} /> : <SessionsLeft pkg={pkg} />}</PtCell>
      <PtCell><PackageMoneyButton pkg={pkg} /><WrongSaleButton pkg={correctable(pkg)} /></PtCell>
      {withEnd && <PtCell>{pkg.expiresAt ? formatDate(pkg.expiresAt) : '—'}</PtCell>}
    </tr>
  );
}

/** The gym's running packages, everybody with money still to pay (also after the last session), or the cancelled ones. */
function useShownPackages(shown: Shown) {
  const active = useActivePackages();
  const owed = useOwedPackages(shown === 'owed');
  const cancelled = useCancelledPackages(shown === 'cancelled');
  return { active, owed, cancelled }[shown];
}

function OnlyThese({ label, on, onChange }: { label: string; on: boolean; onChange: (on: boolean) => void }) {
  return (
    <label className="flex items-center gap-2 text-sm font-medium">
      <input type="checkbox" checked={on} onChange={(e) => onChange(e.target.checked)} />
      {label}
    </label>
  );
}

export function PackagesTable() {
  const pt = usePtText();
  const t = usePackageText();
  const withEnd = useStaffFlags().isEnabled(K.PT_AUTO_EXPIRY);
  const c = useCorrectionText();
  const [shown, setShown] = useState<Shown>('active');
  const { data: packages = [], isLoading, isLoadingError: isError } = useShownPackages(shown);
  const head = [t.member, t.package, pt.sessions, t.paid, ...(withEnd ? [t.expires] : [])];

  return (
    <section>
      <div className="flex flex-wrap items-center justify-between gap-2 mb-3">
        <h3 className="text-sm font-semibold">{{ active: t.active, owed: t.owed, cancelled: c.onlyCancelled }[shown]} ({packages.length})</h3>
        <div className="flex flex-wrap gap-4">
          <OnlyThese label={t.onlyOwed} on={shown === 'owed'} onChange={(on) => setShown(on ? 'owed' : 'active')} />
          <OnlyThese label={c.onlyCancelled} on={shown === 'cancelled'} onChange={(on) => setShown(on ? 'cancelled' : 'active')} />
        </div>
      </div>
      {isLoading && <PtState text="…" />}
      {isError && <PtState text={t.loadError} />}
      {shown !== 'active' && !isLoading && !isError && packages.length === 0 && <PtState text={shown === 'owed' ? t.nobodyOwes : c.nobodyCancelled} />}
      {packages.length > 0 && <PtTable head={head}>{packages.map((p) => <Row key={p.id} pkg={p} withEnd={withEnd} />)}</PtTable>}
    </section>
  );
}
