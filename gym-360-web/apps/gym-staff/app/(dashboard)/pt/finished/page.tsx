'use client';

import Link from 'next/link';
import { PageHeader, formatDate } from '@gym360/ui';
import { ContactLinks } from '@/components/pt/ContactLinks';
import { PtCell, PtState, PtTable } from '@/components/pt/PtTable';
import { type FinishedPackage, useFinishedPackages } from '@/lib/hooks/usePt';
import { usePackageText } from '@/lib/package-text';
import { usePtText } from '@/lib/pt-text';

function Row({ finished }: { finished: FinishedPackage }) {
  const t = usePtText();
  const sale = `/packages?memberId=${finished.memberId}&trainerId=${finished.trainerId}`;
  return (
    <tr>
      <PtCell className="font-medium">
        <Link href={`/members/${finished.memberId}`} className="hover:underline">{finished.memberName}</Link>
        {finished.memberPhone && <span className="block text-xs text-muted-foreground" dir="ltr">{finished.memberPhone}</span>}
      </PtCell>
      <PtCell>{finished.trainerName}</PtCell>
      <PtCell>{t.sessionsCount(finished.totalSessions)}</PtCell>
      <PtCell>
        {formatDate(finished.finishedAt)}
        <span className="block text-xs text-muted-foreground">{t.daysAgo(finished.daysSinceFinished)}</span>
      </PtCell>
      <PtCell className="text-end whitespace-nowrap space-x-3 rtl:space-x-reverse">
        <Link href={sale} className="text-sm font-medium text-primary hover:underline">{t.sell}</Link>
        <ContactLinks phone={finished.memberPhone} />
      </PtCell>
    </tr>
  );
}

/** pt.packages: who used up a paid package and has not bought the next one, the latest first. */
export default function FinishedPackagesPage() {
  const t = usePtText();
  const p = usePackageText();
  const { data: list = [], isLoading, isLoadingError: isError } = useFinishedPackages();
  return (
    <div className="space-y-6">
      <PageHeader title={p.finishedTitle} description={p.finishedDescription} />
      {isLoading && <PtState text="…" />}
      {isError && <PtState text={t.loadError} />}
      {!isLoading && !isError && list.length === 0 && <PtState text={p.finishedEmpty} />}
      {list.length > 0 && (
        <PtTable head={[t.member, t.coach, t.sessions, p.finishedOn, '']}>
          {list.map((finished) => <Row key={finished.packageId} finished={finished} />)}
        </PtTable>
      )}
    </div>
  );
}
