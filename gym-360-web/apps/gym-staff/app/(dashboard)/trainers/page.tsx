'use client';

import { useMemo, useState, type ReactNode } from 'react';
import Link from 'next/link';
import { useSession } from 'next-auth/react';
import { toast } from 'sonner';
import { PageHeader, Modal, ConfirmModal, FEATURE_FLAG_KEYS as K } from '@gym360/ui';
import type { TrainerListItem } from '@gym360/ui';
import { Plus, Star, Users, Trophy } from 'lucide-react';
import { useTrainers, useApproveTrainer, useRejectTrainer, useCreateTrainer } from '@/lib/hooks/useTrainers';
import { useGymName } from '@/lib/hooks/query-helpers';
import { apiErrorMessage } from '@/lib/api-error';
import { isEmail, type LoginDetails } from '@/lib/login-details';
import { useLoginText } from '@/lib/login-text';
import { fullName, type TypedName } from '@/lib/person-name';
import { useSiteText } from '@/lib/site-text';
import { useStaffFlags } from '@/lib/feature-flags';
import { trainerStanding } from '@/lib/trainer-standing';
import { useTrainerText, type TrainerText } from '@/lib/trainers-text';
import { GiveFirstPassword } from '@/components/login/GiveFirstPassword';
import { ClientsWaiting } from '@/components/leaving/ClientsWaiting';
import { LoginDetailsModal } from '@/components/login/LoginDetailsModal';

const CARD_CLASS = 'rounded-xl border bg-card p-6 shadow-sm block';

/** Owners/managers open the trainer's page; the desk (receptionist) only sees the card. */
function TrainerCardShell({ trainerId, linked, children }: { trainerId: string; linked: boolean; children: ReactNode }) {
  return linked
    ? <Link href={`/trainers/${trainerId}`} className={`${CARD_CLASS} hover:shadow-md transition-shadow`}>{children}</Link>
    : <div className={CARD_CLASS}>{children}</div>;
}

interface NewTrainer extends TypedName { phone: string; email: string }

function whatIsMissing({ firstName, phone, email }: NewTrainer, t: TrainerText): string | null {
  if (!firstName.trim()) return t.needsName;
  if (!phone.trim()) return t.needsPhone;
  return isEmail(email) ? null : t.needsEmail;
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

const EMPTY_TRAINER: NewTrainer = { firstName: '', lastName: '', email: '', phone: '' };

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

export default function TrainersPage() {
  const t = useTrainerText();
  const loginText = useLoginText();
  const site = useSiteText();
  const gymName = useGymName();
  const { data: session } = useSession();
  // Receptionists can add a coach; approving sign-ups and trainer pages stay owner/manager.
  const canManage = session?.user?.staffSubRole !== 'receptionist';
  const { data: trainers = [], isLoading } = useTrainers();
  const approveTrainer = useApproveTrainer();
  const rejectTrainer = useRejectTrainer();
  const createTrainer = useCreateTrainer();

  const [decisions, setDecisions] = useState<Partial<Record<string, 'approved' | 'rejected'>>>({});
  const [showAddTrainer, setShowAddTrainer] = useState(false);
  const [newTrainer, setNewTrainer] = useState(EMPTY_TRAINER);
  const [formError, setFormError] = useState<string | null>(null);
  const [login, setLogin] = useState<LoginDetails | null>(null);
  const [rejectTarget, setRejectTarget] = useState<{ id: string; name: string } | null>(null);

  const activeTrainers = useMemo(
    () => trainers.filter((coach) => coach.status === 'active' || decisions[coach.id] === 'approved'),
    [trainers, decisions]
  );
  const pendingTrainers = useMemo(
    () => trainers.filter((coach) => coach.status === 'pending_approval' && !decisions[coach.id]),
    [trainers, decisions]
  );

  const handleApprove = (id: string, name: string) => {
    setDecisions((d) => ({ ...d, [id]: 'approved' }));
    approveTrainer.mutate(id, {
      onSuccess: () => toast.success(t.approved(name)),
      onError: (err) => {
        setDecisions((d) => { const next = { ...d }; delete next[id]; return next; });
        toast.error(apiErrorMessage(err, t.approveFailed(name)));
      },
    });
  };
  const handleReject = (id: string, name: string) => {
    setRejectTarget({ id, name });
  };
  const confirmReject = () => {
    if (!rejectTarget) return;
    const { id, name } = rejectTarget;
    setDecisions((d) => ({ ...d, [id]: 'rejected' }));
    rejectTrainer.mutate({ trainerId: id, reason: t.rejectReason }, {
      onSuccess: () => toast.success(t.rejected(name)),
      onError: (err) => {
        setDecisions((d) => { const next = { ...d }; delete next[id]; return next; });
        toast.error(apiErrorMessage(err, t.rejectFailed(name)));
      },
    });
    setRejectTarget(null);
  };
  const handleCreateTrainer = () => {
    const missing = whatIsMissing(newTrainer, t);
    setFormError(missing);
    if (missing) return;
    const name = fullName(newTrainer);
    createTrainer.mutate(
      { ...newTrainer, email: newTrainer.email.trim() },
      {
        onSuccess: ({ initialPassword, listError }) => {
          toast.success(t.added(name));
          if (listError) toast.error(listError);
          setLogin({ name, firstName: newTrainer.firstName, email: newTrainer.email.trim(), phone: newTrainer.phone, password: initialPassword, app: 'coach' });
          setNewTrainer(EMPTY_TRAINER);
          setShowAddTrainer(false);
        },
        onError: (err: unknown) => setFormError(apiErrorMessage(err, t.addFailed)),
      }
    );
  };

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
      {canManage && <PendingTrainers trainers={pendingTrainers} onReject={handleReject} onApprove={handleApprove} />}
      {canManage && <ClientsWaiting />}

      {!isLoading && trainers.length === 0 && (
        <p className="rounded-xl border bg-card p-8 text-center text-sm text-muted-foreground">{t.empty}</p>
      )}

      {/* Active Trainers Grid */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
        {activeTrainers.map((trainer) => (
          <TrainerCard key={trainer.id} trainer={trainer} canManage={canManage} />
        ))}
      </div>

      <Modal
        open={showAddTrainer}
        onClose={() => { setShowAddTrainer(false); setFormError(null); }}
        title={t.add}
        size="md"
        footer={
          <>
            <button onClick={() => { setShowAddTrainer(false); setFormError(null); }} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted" disabled={createTrainer.isPending}>{site.cancel}</button>
            <button onClick={handleCreateTrainer} disabled={createTrainer.isPending} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50">{createTrainer.isPending ? site.adding : t.add}</button>
          </>
        }
      >
        <div className="space-y-3">
          {formError && <p className="text-sm text-destructive">{formError}</p>}
          <div className="grid grid-cols-2 gap-3">
            {(['firstName', 'lastName'] as const).map((part) => (
              <label key={part} className="block">
                <span className="text-sm font-medium">{t[part]}</span>
                <input dir="auto" value={newTrainer[part]} onChange={(e) => setNewTrainer({ ...newTrainer, [part]: e.target.value })} className="mt-1 w-full h-9 rounded-lg border border-input bg-background px-3 text-sm" />
              </label>
            ))}
          </div>
          <label className="block">
            <span className="text-sm font-medium">{t.emailToSignIn}</span>
            <input type="email" dir="ltr" value={newTrainer.email} onChange={(e) => setNewTrainer({ ...newTrainer, email: e.target.value })} className="mt-1 w-full h-9 rounded-lg border border-input bg-background px-3 text-sm" />
          </label>
          <label className="block">
            <span className="text-sm font-medium">{t.phone}</span>
            <input type="tel" dir="ltr" value={newTrainer.phone} onChange={(e) => setNewTrainer({ ...newTrainer, phone: e.target.value })} className="mt-1 w-full h-9 rounded-lg border border-input bg-background px-3 text-sm" />
          </label>
          <div className="rounded-lg border border-amber-200 bg-amber-50 p-3 text-xs text-amber-900">
            <p>{loginText.firstPasswordHint} {loginText.keepsOwn}</p>
          </div>
        </div>
      </Modal>

      <LoginDetailsModal title={t.trainerAdded} details={login} onClose={() => setLogin(null)} />

      <ConfirmModal
        open={!!rejectTarget}
        onClose={() => setRejectTarget(null)}
        onConfirm={confirmReject}
        title={t.rejectTitle}
        description={t.rejectQuestion(rejectTarget?.name ?? '')}
        confirmLabel={t.reject}
        variant="danger"
      />
    </div>
  );
}
