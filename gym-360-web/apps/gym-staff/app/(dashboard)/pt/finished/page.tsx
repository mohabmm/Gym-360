'use client';

import Link from 'next/link';
import { PageHeader, formatDate } from '@gym360/ui';
import { ContactLinks } from '@/components/pt/ContactLinks';
import { PtList } from '@/components/pt/PtList';
import { PtActions, PtCell, PtPerson, PtRow } from '@/components/pt/PtTable';
import { type FinishedPackage, useFinishedPackages } from '@/lib/hooks/usePt';
import { usePackageText } from '@/lib/package-text';
import { usePtText } from '@/lib/pt-text';

function Row({ finished }: { finished: FinishedPackage }) {
  const t = usePtText();
  const sale = `/packages?memberId=${finished.memberId}&trainerId=${finished.trainerId}`;
  return (
    <PtRow>
      <PtPerson name={<Link href={`/members/${finished.memberId}`} className="hover:underline">{finished.memberName}</Link>} phone={finished.memberPhone} />
      <PtCell>{finished.trainerName}</PtCell>
      <PtCell>{t.sessionsCount(finished.totalSessions)}</PtCell>
      <PtCell>
        {formatDate(finished.finishedAt)}
        <span className="block text-xs text-muted-foreground">{t.daysAgo(finished.daysSinceFinished)}</span>
      </PtCell>
      <PtActions>
        <Link href={sale} className="text-sm font-medium text-primary hover:underline">{t.sell}</Link>
        <ContactLinks phone={finished.memberPhone} />
      </PtActions>
    </PtRow>
  );
}

/** pt.packages: who used up a paid package and has not bought the next one, the latest first. */
export default function FinishedPackagesPage() {
  const t = usePtText();
  const p = usePackageText();
  const { data: list = [], ...read } = useFinishedPackages();
  return (
    <div className="space-y-6">
      <PageHeader title={p.finishedTitle} description={p.finishedDescription} />
      <PtList read={read} items={list} words={{ failed: t.loadError, empty: p.finishedEmpty }} head={[t.member, t.coach, t.sessions, p.finishedOn, '']}>
        {(finished) => <Row key={finished.packageId} finished={finished} />}
      </PtList>
    </div>
  );
}
