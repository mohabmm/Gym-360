'use client';

import { useState } from 'react';
import { toast } from 'sonner';
import { ConfirmModal, PageHeader, formatDateTime } from '@gym360/ui';
import { useKeepSession, useReverseSession, useSessionsForReview } from '@/lib/hooks/usePt';
import { useMembers } from '@/lib/hooks/useMembers';
import { useTrainers } from '@/lib/hooks/useTrainers';
import { usePtText } from '@/lib/pt-text';
import { PtCell, PtState, PtTable } from '@/components/pt/PtTable';

/** pt.dual_session_logging — sessions the trainee disputed; the desk reverses them or keeps them. */
export default function DisputedSessionsPage() {
  const t = usePtText();
  const { data: sessions = [], isLoading, isLoadingError: isError } = useSessionsForReview();
  const { data: members = [] } = useMembers();
  const { data: trainers = [] } = useTrainers();
  const reverse = useReverseSession();
  const keep = useKeepSession();
  const [target, setTarget] = useState<{ id: string; happened: boolean } | null>(null);
  const answer = target?.happened ? keep : reverse;

  const memberName = new Map(members.map((m) => [m.id, m.name] as const));
  const trainerName = new Map(trainers.map((tr) => [tr.id, tr.name] as const));

  const confirm = () => {
    if (!target) return;
    answer.mutate(target.id, {
      onSuccess: () => toast.success(target.happened ? t.kept : t.reversed),
      onError: (e: unknown) => toast.error(e instanceof Error ? e.message : t.loadError),
      onSettled: () => setTarget(null),
    });
  };

  return (
    <div className="space-y-6">
      <PageHeader title={t.reviewTitle} description={t.reviewDescription} />
      <ReviewState isLoading={isLoading} isError={isError} isEmpty={sessions.length === 0} />
      {sessions.length > 0 && (
        <PtTable head={[t.member, t.coach, t.sessionDate, t.disputeReason, '']}>
          {sessions.map((s) => (
            <DisputedRow
              key={s.id}
              member={memberName.get(s.memberId)}
              coach={trainerName.get(s.trainerId)}
              scheduledAt={s.scheduledAt}
              reason={s.disputeReason}
              onKeep={() => setTarget({ id: s.id, happened: true })}
              onReverse={() => setTarget({ id: s.id, happened: false })}
            />
          ))}
        </PtTable>
      )}
      <AnswerModal happened={target?.happened ?? null} onClose={() => !answer.isPending && setTarget(null)} onConfirm={confirm} />
    </div>
  );
}

/** Loading, error or "nothing to review" line; nothing once there are rows. */
/** Asks once more before the desk's answer to a dispute counts; null while no session is picked. */
function AnswerModal({ happened, ...actions }: { happened: boolean | null; onClose: () => void; onConfirm: () => void }) {
  const t = usePtText();
  const words = happened
    ? { title: t.keepConfirmTitle, description: t.keepConfirmBody, confirmLabel: t.keep, variant: 'info' as const }
    : { title: t.reverseConfirmTitle, description: t.reverseConfirmBody, confirmLabel: t.reverse, variant: 'danger' as const };
  return <ConfirmModal open={happened !== null} {...words} {...actions} />;
}

function ReviewState({ isLoading, isError, isEmpty }: { isLoading: boolean; isError: boolean; isEmpty: boolean }) {
  const t = usePtText();
  if (isLoading) return <PtState text="…" />;
  if (isError) return <PtState text={t.loadError} />;
  return isEmpty ? <PtState text={t.reviewEmpty} /> : null;
}

function DisputedRow({ member, coach, scheduledAt, reason, onKeep, onReverse }: {
  member?: string;
  coach?: string;
  scheduledAt: string;
  reason?: string | null;
  onKeep: () => void;
  onReverse: () => void;
}) {
  const t = usePtText();
  return (
    <tr>
      <PtCell className="font-medium">{member ?? '—'}</PtCell>
      <PtCell>{coach ?? '—'}</PtCell>
      <PtCell>{formatDateTime(scheduledAt)}</PtCell>
      <PtCell>{reason?.trim() || '—'}</PtCell>
      <PtCell className="space-x-2 text-end rtl:space-x-reverse">
        <button
          onClick={onKeep}
          className="rounded-lg border border-gray-200 bg-white px-3 py-1.5 text-sm font-medium text-gray-700 hover:bg-gray-50"
        >
          {t.keep}
        </button>
        <button
          onClick={onReverse}
          className="rounded-lg border border-red-200 bg-red-50 px-3 py-1.5 text-sm font-medium text-red-700 hover:bg-red-100"
        >
          {t.reverse}
        </button>
      </PtCell>
    </tr>
  );
}
