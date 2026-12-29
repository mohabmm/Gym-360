'use client';

import { useState } from 'react';
import Link from 'next/link';
import { FEATURE_FLAG_KEYS as K, formatDate } from '@gym360/ui';
import { useStaffFlags } from '@/lib/feature-flags';
import type { ActivePackage } from '@/lib/hooks/useBilling';
import { usePackagesList, type PackageOf, type PackagesList, type Shown } from '@/lib/hooks/usePackagesList';
import { packageName, useMemberText } from '@/lib/members-text';
import { asItIsNow, type OpenPackage, type PackageStep } from '@/lib/open-package';
import { usePackageText } from '@/lib/package-text';
import { useCorrectionText } from '@/lib/corrections-text';
import type { CorrectablePackage } from '@/lib/package-corrections';
import { usePtText } from '@/lib/pt-text';
import { Pages } from '@/components/Pages';
import { PtList } from '@/components/pt/PtList';
import { PtCell, PtPerson, PtRow } from '@/components/pt/PtTable';
import { CorrectionLines } from './CorrectionLines';
import { INPUT } from './Fields';
import { PackageButtons } from './PackageButtons';
import { PackageWindow } from './PackageWindow';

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

function Row({ of: { pkg, phone }, withEnd, onOpen }: { of: PackageOf; withEnd: boolean; onOpen: (opened: OpenPackage) => void }) {
  const m = useMemberText();
  const known = correctable(pkg);
  return (
    <PtRow>
      <PtPerson name={<MemberName pkg={pkg} />} phone={phone} />
      <PtCell>{packageName(pkg.templateName, m)}</PtCell>
      <PtCell>{pkg.status === 'Cancelled' ? <CorrectionLines pkg={known} /> : <SessionsLeft pkg={pkg} />}</PtCell>
      <PtCell><PackageButtons pkg={known} onOpen={(step) => onOpen({ pkg: known, step })} /></PtCell>
      {withEnd && <PtCell>{pkg.expiresAt ? formatDate(pkg.expiresAt) : '—'}</PtCell>}
    </PtRow>
  );
}

function OnlyThese({ label, on, onChange }: { label: string; on: boolean; onChange: (on: boolean) => void }) {
  return (
    <label className="flex items-center gap-2 text-sm font-medium">
      <input type="checkbox" checked={on} onChange={(e) => onChange(e.target.checked)} />
      {label}
    </label>
  );
}

/** Which packages, how many, and the box that finds one by the member's name or phone. */
function ListTop({ list }: { list: PackagesList }) {
  const t = usePackageText();
  const c = useCorrectionText();
  const { shown, typed, found, go } = list;
  const titles: Record<Shown, string> = { active: t.active, owed: t.owed, cancelled: c.onlyCancelled };
  const pick = (which: Shown) => (on: boolean) => go({ shown: on ? which : 'active' });
  return (
    <div className="mb-3 space-y-3">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h3 className="text-sm font-semibold">{titles[shown]}{found.total > 0 && ` (${found.total})`}</h3>
        <div className="flex flex-wrap gap-x-4 gap-y-2">
          <OnlyThese label={t.onlyOwed} on={shown === 'owed'} onChange={pick('owed')} />
          <OnlyThese label={c.onlyCancelled} on={shown === 'cancelled'} onChange={pick('cancelled')} />
        </div>
      </div>
      <input type="search" aria-label={t.findMember} placeholder={t.findMember} value={typed} onChange={(e) => go({ typed: e.target.value })} className={`${INPUT} mt-0 max-w-sm`} />
    </div>
  );
}

/** What an empty list says: nobody by that name, or nothing of that kind yet. */
function useNobody({ shown, typed }: PackagesList): string {
  const t = usePackageText();
  const c = useCorrectionText();
  const { empty } = useMemberText();
  return typed.trim() ? empty : { active: t.noneActive, owed: t.nobodyOwes, cancelled: c.nobodyCancelled }[shown];
}

export function PackagesTable() {
  const pt = usePtText();
  const t = usePackageText();
  const withEnd = useStaffFlags().isEnabled(K.PT_AUTO_EXPIRY);
  const list = usePackagesList();
  const nobody = useNobody(list);
  const [opened, setOpened] = useState<OpenPackage | null>(null);
  const now = opened && { ...opened, pkg: asItIsNow(opened.pkg, { packages: list.packages.map(correctable), onlyOwed: list.shown === 'owed' }) };
  const goTo = (step: PackageStep) => opened && setOpened({ ...opened, step });
  const head = [t.member, t.package, pt.sessions, t.paid, ...(withEnd ? [t.expires] : [])];

  return (
    <section>
      <ListTop list={list} />
      <PtList read={list.read} items={list.found.rows} words={{ failed: t.loadError, empty: nobody }} head={head}>
        {(one) => <Row key={one.pkg.id} of={one} withEnd={withEnd} onOpen={setOpened} />}
      </PtList>
      <Pages of={list.found} onTurn={(page) => list.go({ page })} />
      <PackageWindow opened={now} onStep={goTo} onClose={() => setOpened(null)} />
    </section>
  );
}
