'use client';

import { useState } from 'react';
import { PageHeader, PageSkeleton, formatDate, useInvalidateQueries, type PendingGym } from '@gym360/ui';
import { UserPlus, Check, X, AlertCircle } from 'lucide-react';
import { usePendingGyms } from '@/lib/hooks';
import { ApproveGymWindow, RejectGymWindow, type Outcome } from '@/components/onboarding-modals';
import { LoadErrorBanner } from '@/components/plans/load-error-banner';

type Decision = { kind: 'approve' | 'reject'; gym: PendingGym };

function OutcomeBar({ text, onDismiss }: { text: Outcome; onDismiss: () => void }) {
  if (!text) return null;
  return (
    <div role="alert" className="flex items-center gap-2 rounded-lg border border-amber-200 bg-amber-50 px-4 py-2 text-sm text-amber-800">
      <AlertCircle className="h-4 w-4 shrink-0" />
      <span className="flex-1">{text}</span>
      <button onClick={onDismiss} aria-label="Dismiss" className="text-amber-500 hover:text-amber-700">✕</button>
    </div>
  );
}

function PendingGymCard({ gym, onDecide }: { gym: PendingGym; onDecide: (decision: Decision) => void }) {
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm hover:shadow-md transition-shadow">
      <div className="flex items-start justify-between">
        <div className="flex items-start gap-4">
          <div className="flex h-12 w-12 items-center justify-center rounded-xl bg-amber-100 text-amber-600">
            <UserPlus className="h-6 w-6" />
          </div>
          <div>
            <h3 className="text-lg font-semibold">{gym.name}</h3>
            <p className="text-sm text-muted-foreground">
              {[gym.city, gym.district].filter(Boolean).join(', ')}
            </p>
            <div className="mt-2 grid grid-cols-2 gap-x-8 gap-y-1 text-sm">
              <div>
                <span className="text-muted-foreground">Owner: </span>
                <span className="font-medium">{gym.ownerName}</span>
              </div>
              <div>
                <span className="text-muted-foreground">Email: </span>
                <span className="font-medium">{gym.ownerEmail}</span>
              </div>
              <div>
                <span className="text-muted-foreground">Phone: </span>
                <span className="font-medium">{gym.ownerPhone}</span>
              </div>
              <div>
                <span className="text-muted-foreground">Submitted: </span>
                <span className="font-medium">{formatDate(gym.submittedAt)}</span>
              </div>
            </div>
          </div>
        </div>
        <div className="flex items-center gap-2">
          <button
            onClick={() => onDecide({ kind: 'reject', gym })}
            className="inline-flex items-center gap-1.5 rounded-lg border border-red-200 bg-red-50 px-3 py-2 text-sm font-medium text-red-700 hover:bg-red-100"
          >
            <X className="h-4 w-4" />
            Reject
          </button>
          <button
            onClick={() => onDecide({ kind: 'approve', gym })}
            className="inline-flex items-center gap-1.5 rounded-lg bg-emerald-600 px-3 py-2 text-sm font-medium text-white hover:bg-emerald-700"
          >
            <Check className="h-4 w-4" />
            Approve
          </button>
        </div>
      </div>
    </div>
  );
}

function AllCaughtUp() {
  return (
    <div className="flex flex-col items-center justify-center py-16 text-center">
      <div className="flex h-16 w-16 items-center justify-center rounded-full bg-emerald-100 mb-4">
        <Check className="h-8 w-8 text-emerald-600" />
      </div>
      <h3 className="text-lg font-semibold">All caught up!</h3>
      <p className="text-sm text-muted-foreground">No pending gym applications.</p>
    </div>
  );
}

export default function GymOnboardingPage() {
  const { data, isError, refetch } = usePendingGyms();
  const { invalidate } = useInvalidateQueries();
  const [decision, setDecision] = useState<Decision | null>(null);
  const [outcome, setOutcome] = useState<Outcome>(null);

  if (isError) return <LoadErrorBanner message="Could not load the gyms waiting for approval." onRetry={() => void refetch()} />;
  if (!data) return <PageSkeleton />;

  const decide = (next: Decision) => {
    setOutcome(null);
    setDecision(next);
  };
  const finish = (result: Outcome) => {
    setDecision(null);
    setOutcome(result);
    invalidate(['gyms']);
  };

  const pendingGyms = data.data;
  const Window = decision?.kind === 'approve' ? ApproveGymWindow : RejectGymWindow;

  return (
    <div className="space-y-6">
      <PageHeader
        title="Gym Onboarding"
        description={`${pendingGyms.length} pending approval requests`}
        breadcrumbs={[{ label: 'Gyms', href: '/gyms' }, { label: 'Onboarding' }]}
      />
      <OutcomeBar text={outcome} onDismiss={() => setOutcome(null)} />
      <div className="space-y-4">
        {pendingGyms.map((gym) => <PendingGymCard key={gym.id} gym={gym} onDecide={decide} />)}
        {pendingGyms.length === 0 && <AllCaughtUp />}
      </div>
      {decision && <Window gym={decision.gym} onClose={() => setDecision(null)} onDone={finish} />}
    </div>
  );
}
