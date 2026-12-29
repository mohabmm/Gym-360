import { useState } from 'react';
import { toast } from 'sonner';
import { FEATURE_FLAG_KEYS as K, Modal, formatDateTime } from '@gym360/ui';
import { apiErrorMessage } from '@/lib/api-error';
import { useMemberSessions, useTakeSessionBack, type MemberSession } from '@/lib/hooks/useMemberSessions';
import { useMayCorrect } from '@/lib/hooks/usePackageCorrections';
import { useMemberPackages } from '@/lib/hooks/useMembers';
import { useCorrectionText } from '@/lib/corrections-text';
import { isCancelled, takenBackLines } from '@/lib/package-corrections';
import { packageName, useMemberText } from '@/lib/members-text';
import { usePtText } from '@/lib/pt-text';
import { useStaffFlags } from '@/lib/feature-flags';

const SHOWN_FIRST = 10;

/** pt.dual_session_logging — the member's last sessions, and the way to take back one recorded by mistake. */
export function MemberSessions({ memberId, trainerNameById }: { memberId: string; trainerNameById: Map<string, string> }) {
  const t = usePtText();
  const { isEnabled } = useStaffFlags();
  const on = isEnabled(K.PT_DUAL_SESSION_LOGGING);
  const { data: sessions = [], isLoading, isError } = useMemberSessions(memberId, on);
  const [target, setTarget] = useState<MemberSession | null>(null);
  const [all, setAll] = useState(false);
  if (!on) return null;

  const state = isLoading ? '…' : isError ? t.loadError : sessions.length === 0 ? t.noSessions : null;
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold mb-4">{t.lastSessions}</h3>
      {state && <p className="text-sm text-muted-foreground">{state}</p>}
      <ul className="divide-y">
        {(all ? sessions : sessions.slice(0, SHOWN_FIRST)).map((s) => (
          <SessionLine key={s.id} session={s} coach={trainerNameById.get(s.trainerId)} onTakeBack={() => setTarget(s)} />
        ))}
      </ul>
      {!all && sessions.length > SHOWN_FIRST && (
        <button onClick={() => setAll(true)} className="mt-3 text-sm font-medium underline">
          {t.showAll} ({sessions.length})
        </button>
      )}
      {target && <TakeBackModal session={target} memberId={memberId} onClose={() => setTarget(null)} />}
    </div>
  );
}

function SessionLine({ session, coach, onTakeBack }: { session: MemberSession; coach?: string; onTakeBack: () => void }) {
  const t = usePtText();
  const c = useCorrectionText();
  const may = useMayCorrect();
  const takenBack = session.memberConfirmation === 'Reversed';
  return (
    <li className="flex items-center justify-between gap-4 py-2">
      <div>
        <p className={`text-sm font-medium ${takenBack ? 'line-through' : ''}`}>{formatDateTime(session.scheduledAt)}</p>
        <p className="text-xs text-muted-foreground">
          {coach}
        </p>
        {takenBack && takenBackLines(session.takenBack ?? {}, c).map((text) => <p key={text} className="text-xs font-medium text-muted-foreground">{text}</p>)}
      </div>
      {!takenBack && may && (
        <button onClick={onTakeBack} className="rounded-lg border px-3 py-1.5 text-xs font-medium hover:bg-muted">
          {t.takeBack}
        </button>
      )}
    </li>
  );
}

/** Where the session goes, with the package's numbers when the server says which package counted it. */
function useWhatWillHappen(session: MemberSession, memberId: string): string {
  const t = usePtText();
  const c = useCorrectionText();
  const m = useMemberText();
  const { data: packages = [] } = useMemberPackages(memberId);
  const pkg = packages.find((p) => p.id === session.packageId);
  if (!pkg) return t.takeBackBody;
  return `${isCancelled(pkg) ? c.backToNothing : c.backToPackage(packageName(pkg.name, m), pkg.remainingSessions, pkg.totalSessions)} ${c.told}`;
}

function TakeBackModal({ session, memberId, onClose }: { session: MemberSession; memberId: string; onClose: () => void }) {
  const t = usePtText();
  const c = useCorrectionText();
  const whatWillHappen = useWhatWillHappen(session, memberId);
  const takeBack = useTakeSessionBack();
  const [reason, setReason] = useState('');
  const pending = takeBack.isPending;

  const send = () =>
    takeBack.mutate(
      { sessionId: session.id, reason: reason.trim(), packageId: session.packageId },
      {
        onSuccess: () => { toast.success(t.reversed); onClose(); },
        onError: (e: unknown) => toast.error(apiErrorMessage(e, t.loadError)),
      },
    );

  return (
    <Modal
      open
      onClose={() => !pending && onClose()}
      title={c.takeBackTitle}
      size="sm"
      footer={
        <>
          <button onClick={onClose} disabled={pending} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted disabled:opacity-50">
            {t.cancel}
          </button>
          <button
            onClick={send}
            disabled={pending || !reason.trim()}
            className="rounded-lg bg-red-600 px-4 py-2 text-sm font-medium text-white hover:bg-red-700 disabled:opacity-50"
          >
            {c.takeBackYes}
          </button>
        </>
      }
    >
      <p className="text-sm font-medium">{formatDateTime(session.scheduledAt)}</p>
      <p className="mt-1 text-sm text-muted-foreground">{whatWillHappen}</p>
      <label className="mt-4 block text-sm">
        {t.reason}
        <textarea
          value={reason}
          onChange={(e) => setReason(e.target.value)}
          maxLength={500}
          rows={2}
          className="mt-1 w-full rounded-lg border border-input bg-background px-3 py-2 text-sm"
        />
      </label>
    </Modal>
  );
}
