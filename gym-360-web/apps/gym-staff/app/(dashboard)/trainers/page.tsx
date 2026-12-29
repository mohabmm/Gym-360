'use client';

import { useState, type ReactNode } from 'react';
import Link from 'next/link';
import { useSession } from 'next-auth/react';
import { toast } from 'sonner';
import { PageHeader, ConfirmModal, FEATURE_FLAG_KEYS as K } from '@gym360/ui';
import type { TrainerListItem } from '@gym360/ui';
import { Plus, Star, Users, Trophy } from 'lucide-react';
import { useTrainers, useApproveTrainer, useRejectTrainer } from '@/lib/hooks/useTrainers';
import { useGymName } from '@/lib/hooks/query-helpers';
import { apiErrorMessage } from '@/lib/api-error';
import { useStaffFlags } from '@/lib/feature-flags';
import { trainerStanding } from '@/lib/trainer-standing';
import { useTrainerText } from '@/lib/trainers-text';
import { GiveFirstPassword } from '@/components/login/GiveFirstPassword';
import { AddTrainerModal } from '@/components/trainers/AddTrainerModal';
import { ClientsWaiting } from '@/components/leaving/ClientsWaiting';

const CARD_CLASS = 'rounded-xl border bg-card p-6 shadow-sm block';

/** Owners/managers open the trainer's page; the desk (receptionist) only sees the card. */
function TrainerCardShell({ trainerId, linked, children }: { trainerId: string; linked: boolean; children: ReactNode }) {
  return linked
    ? <Link href={`/trainers/${trainerId}`} className={`${CARD_CLASS} hover:shadow-md transition-shadow`}>{children}</Link>
    : <div className={CARD_CLASS}>{children}</div>;
}

type Decide = (id: string, name: string) => void;

/** New coaches waiting for the gym's yes or no. */
function PendingTrainers({ trainers, onReject, onApprove }: { trainers: TrainerListItem[]; onReject: Decide; onApprove: Decide }) {
  const t = useTrainerText();
  if (trainers.length === 0) return null;
  return (
    <div className="rounded-xl border border-amber-200 bg-amber-50 p-4">
      <h3 className="text-sm font-semibold text-amber-800 mb-3">{t.pending(trainers.length)}</h3>
      {trainers.map((trainer) => (
        <div key={trainer.id} className="flex items-center justify-between py-2">
          <div className="flex items-center gap-3">
            <div className="h-10 w-10 rounded-full bg-amber-200 flex items-center justify-center text-sm font-bold text-amber-700">
              {trainer.name?.split(' ').slice(-1)[0]?.[0]}
            </div>
            <div>
              <p className="text-sm font-medium text-amber-900">{trainer.name}</p>
              <p className="text-xs text-amber-700">{trainer.specializations.join(', ')}</p>
            </div>
          </div>
          <div className="flex gap-2">
            <button
              onClick={() => onReject(trainer.id, trainer.name)}
              className="rounded-lg border border-red-200 bg-white px-3 py-1.5 text-xs font-medium text-red-600 hover:bg-red-50"
            >
              {t.reject}
            </button>
            <button
              onClick={() => onApprove(trainer.id, trainer.name)}
              className="rounded-lg bg-emerald-600 px-3 py-1.5 text-xs font-medium text-white hover:bg-emerald-700"
            >
              {t.approve}
            </button>
          </div>
        </div>
      ))}
    </div>
  );
}

function Figure({ icon, value, label }: { icon: ReactNode; value: ReactNode; label: string }) {
  return (
    <div className="text-center">
      <div className="flex items-center justify-center gap-1">
        {icon}
        <span className="text-sm font-bold">{value}</span>
      </div>
      <p className="text-[10px] text-muted-foreground">{label}</p>
    </div>
  );
}

function TrainerCard({ trainer, canManage }: { trainer: TrainerListItem; canManage: boolean }) {
  const t = useTrainerText();
  const { isEnabled } = useStaffFlags();
  const { rating, score } = trainerStanding(trainer, isEnabled, t);
  return (
    <TrainerCardShell trainerId={trainer.id} linked={canManage}>
      <div className="flex items-start gap-4">
        <div className="h-14 w-14 rounded-full bg-primary/10 flex items-center justify-center text-lg font-bold text-primary shrink-0">
          {trainer.name?.split(' ').slice(-1)[0]?.[0]}
        </div>
        <div className="flex-1 min-w-0">
          <h3 className="font-semibold truncate">{trainer.name}</h3>
          <div className="flex flex-wrap gap-1 mt-2">
            {trainer.specializations.map((spec) => (
              <span key={spec} className="text-[10px] bg-primary/10 text-primary px-2 py-0.5 rounded-full">{spec}</span>
            ))}
          </div>
        </div>
      </div>
      <div className="flex justify-around gap-2 mt-4 pt-4 border-t">
        {rating && <Figure icon={<Star className="h-3.5 w-3.5 text-[#D4AF37]" fill="#D4AF37" />} value={rating} label={t.rating} />}
        <Figure icon={<Users className="h-3.5 w-3.5 text-primary" />} value={trainer.activeMemberCount} label={t.members} />
        {score && <Figure icon={<Trophy className="h-3.5 w-3.5 text-emerald-500" />} value={score} label={t.score} />}
      </div>
      {/* The desk has no coach page to give it from. */}
      {!canManage && <div className="mt-4"><GiveFirstPassword person={trainer} app="coach" /></div>}
    </TrainerCardShell>
  );
}

type Decision = 'approved' | 'rejected';

/** Coaches waiting for a yes or a no. The answer shows at once, and is taken back when it could not be saved. */
function useDecisions(trainers: TrainerListItem[]) {
  const t = useTrainerText();
  const approveTrainer = useApproveTrainer();
  const rejectTrainer = useRejectTrainer();
  const [decisions, setDecisions] = useState<Partial<Record<string, Decision>>>({});
  const [target, setTarget] = useState<{ id: string; name: string } | null>(null);

  const decide = (id: string, decision?: Decision) => setDecisions((all) => ({ ...all, [id]: decision }));
  const orTakeBack = (id: string, failed: string) => (err: unknown) => {
    decide(id);
    toast.error(apiErrorMessage(err, failed));
  };

  const approve: Decide = (id, name) => {
    decide(id, 'approved');
    approveTrainer.mutate(id, { onSuccess: () => toast.success(t.approved(name)), onError: orTakeBack(id, t.approveFailed(name)) });
  };
  const confirm = () => {
    if (!target) return;
    const { id, name } = target;
    decide(id, 'rejected');
    rejectTrainer.mutate({ trainerId: id, reason: t.rejectReason }, { onSuccess: () => toast.success(t.rejected(name)), onError: orTakeBack(id, t.rejectFailed(name)) });
    setTarget(null);
  };

  return {
    active: trainers.filter((coach) => coach.status === 'active' || decisions[coach.id] === 'approved'),
    pending: trainers.filter((coach) => coach.status === 'pending_approval' && !decisions[coach.id]),
    approve,
    reject: ((id, name) => setTarget({ id, name })) as Decide,
    rejecting: { name: target?.name ?? '', confirm, cancel: () => setTarget(null) },
  };
}

export default function TrainersPage() {
  const t = useTrainerText();
  const gymName = useGymName();
  const { data: session } = useSession();
  // Receptionists can add a coach; approving sign-ups and trainer pages stay owner/manager.
  const canManage = session?.user?.staffSubRole !== 'receptionist';
  const { data: trainers = [], isLoading } = useTrainers();
  const { active, pending, approve, reject, rejecting } = useDecisions(trainers);

  const [showAddTrainer, setShowAddTrainer] = useState(false);

  return (
    <div className="space-y-6">
      <PageHeader
        title={t.title}
        description={t.count(trainers.length, gymName)}
        actions={
          <button
            onClick={() => setShowAddTrainer(true)}
            className="inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90"
          >
            <Plus className="h-4 w-4" /> {t.add}
          </button>
        }
      />

      {isLoading && (
        <div className="rounded-xl border bg-card p-6 text-center text-sm text-muted-foreground">
          {t.loading}
        </div>
      )}

      {/* Pending Approval */}
      {canManage && <PendingTrainers trainers={pending} onReject={reject} onApprove={approve} />}
      {canManage && <ClientsWaiting />}

      {!isLoading && trainers.length === 0 && (
        <p className="rounded-xl border bg-card p-8 text-center text-sm text-muted-foreground">{t.empty}</p>
      )}

      {/* Active Trainers Grid */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
        {active.map((trainer) => (
          <TrainerCard key={trainer.id} trainer={trainer} canManage={canManage} />
        ))}
      </div>

      <AddTrainerModal open={showAddTrainer} onClose={() => setShowAddTrainer(false)} />

      <ConfirmModal
        open={!!rejecting.name}
        onClose={rejecting.cancel}
        onConfirm={rejecting.confirm}
        title={t.rejectTitle}
        description={t.rejectQuestion(rejecting.name)}
        confirmLabel={t.reject}
        variant="danger"
      />
    </div>
  );
}
