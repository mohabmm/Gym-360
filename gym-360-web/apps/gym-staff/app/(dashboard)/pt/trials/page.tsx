'use client';

import Link from 'next/link';
import { PageHeader, StatusBadge, formatDate } from '@gym360/ui';
import { useNotConvertedTrials } from '@/lib/hooks/usePt';
import { usePtText } from '@/lib/pt-text';
import { ContactLinks } from '@/components/pt/ContactLinks';
import { PtList } from '@/components/pt/PtList';
import { PtActions, PtCell, PtPerson, PtRow } from '@/components/pt/PtTable';

/** pt.trial_end_alerts — the desk's "finished trial, not converted" list. */
export default function NotConvertedTrialsPage() {
  const t = usePtText();
  const { data: trials = [], ...read } = useNotConvertedTrials();

  return (
    <div className="space-y-6">
      <PageHeader title={t.trialsTitle} description={t.trialsDescription} />
      <PtList read={read} items={trials} words={{ failed: t.loadError, empty: t.trialsEmpty }} head={[t.member, t.coach, t.finishedOn, '', '']}>
        {(trial) => (
          <PtRow key={trial.packageId}>
            <PtPerson name={trial.memberName} phone={trial.memberPhone} />
            <PtCell>{trial.trainerName}</PtCell>
            <PtCell>
              {formatDate(trial.finishedAt)}
              <span className="block text-xs text-muted-foreground">{t.daysAgo(trial.daysSinceFinished)}</span>
            </PtCell>
            <PtCell>
              <StatusBadge
                variant={trial.conversionWindowClosed ? 'inactive' : 'warning'}
                label={trial.conversionWindowClosed ? t.windowClosed : t.windowOpen}
              />
            </PtCell>
            <PtActions>
              <Link href={`/packages?memberId=${trial.memberId}`} className="text-sm font-medium text-primary hover:underline">{t.sell}</Link>
              <ContactLinks phone={trial.memberPhone} />
              <Link href={`/members/${trial.memberId}`} className="text-sm font-medium text-primary hover:underline">{t.openProfile}</Link>
            </PtActions>
          </PtRow>
        )}
      </PtList>
    </div>
  );
}
