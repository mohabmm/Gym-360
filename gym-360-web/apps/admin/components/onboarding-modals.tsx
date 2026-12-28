'use client';

import { useState } from 'react';
import { Modal, extractApiErrors, type PendingGym, type SubscriptionPlan } from '@gym360/ui';
import { useApproveGym, useChangePlan, usePlans, useRejectGym } from '@/lib/hooks';
import { plansOnOffer } from '@/lib/plans';

/** How a decision ended, for the page to say once the window has closed. */
export type Outcome = string | null;

const alreadyDecided = (gym: PendingGym) => `"${gym.name}" is no longer pending: it was already approved or rejected.`;

/** Runs a decision; a refusal stays in the window, unless somebody else decided first. */
function useDecision(gym: PendingGym, onDone: (outcome: Outcome) => void) {
  const [busy, setBusy] = useState(false);
  const [refusal, setRefusal] = useState<string | null>(null);

  const decide = async (work: () => Promise<Outcome>) => {
    setBusy(true);
    setRefusal(null);
    try {
      onDone(await work());
    } catch (err) {
      const [error] = extractApiErrors(err);
      if (error.code === 'Gyms.NotPendingApproval') onDone(alreadyDecided(gym));
      else setRefusal(error.message);
    } finally {
      setBusy(false);
    }
  };

  return { busy, refusal, decide };
}

interface DecisionWindowProps {
  gym: PendingGym;
  onClose: () => void;
  onDone: (outcome: Outcome) => void;
}

interface FooterProps {
  onCancel: () => void;
  onConfirm: () => void;
  disabled: boolean;
  label: string;
  tone: string;
}

function Footer({ onCancel, onConfirm, disabled, label, tone }: FooterProps) {
  return (
    <>
      <button onClick={onCancel} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted">Cancel</button>
      <button onClick={onConfirm} disabled={disabled} className={`rounded-lg px-4 py-2 text-sm font-medium text-white disabled:opacity-50 ${tone}`}>{label}</button>
    </>
  );
}

const Refusal = ({ text }: { text: string | null }) => (text ? <p role="alert" className="text-sm text-red-600">{text}</p> : null);

/** The plan a new gym starts on unless the admin picks another: the server's own choice too. */
const usualPlan = (plans: SubscriptionPlan[]) => (plans.find((p) => p.code === 'pro') ?? plans[0])?.id;

/** The plans to choose from, and the one chosen so far. */
function usePlanChoice() {
  const { data, isError } = usePlans();
  const plans = plansOnOffer(data?.data ?? []);
  const [picked, setPicked] = useState<string>();
  return { plans, notLoaded: isError, planId: picked ?? usualPlan(plans), pick: setPicked };
}

/** Approves the gym, then puts it on the plan the admin chose. */
function useApproval(gym: PendingGym) {
  const approve = useApproveGym();
  const changePlan = useChangePlan();

  // The approval cannot be taken back, so a plan refused after it is said on the page, not here.
  const putOnPlan = async (id: string): Promise<Outcome> => {
    try {
      await changePlan.mutateAsync({ gymId: gym.id, planId: id, reason: 'Onboarding approval' });
      return null;
    } catch (err) {
      return `${gym.name} is approved, but its plan was not set (${extractApiErrors(err)[0].message}). Set it on the gym's page, under Subscription & Features.`;
    }
  };

  return async (planId: string | undefined): Promise<Outcome> => {
    await approve.mutateAsync({ gymId: gym.id });
    return planId ? putOnPlan(planId) : null;
  };
}

const priceOf = (plan: SubscriptionPlan) => (plan.monthlyPriceEgp === 0 ? 'Free' : `EGP ${plan.monthlyPriceEgp}/mo`);

/** Nobody is mailed, so the admin is given who to call. */
const TellTheOwner = ({ gym }: { gym: PendingGym }) => (
  <p className="text-sm text-muted-foreground">
    No email is sent. Tell {gym.ownerName || 'the owner'} yourself that the gym is open{gym.ownerPhone && `: ${gym.ownerPhone}`}.
  </p>
);

export function ApproveGymWindow({ gym, onClose, onDone }: DecisionWindowProps) {
  const { plans, notLoaded, planId, pick } = usePlanChoice();
  const approveOn = useApproval(gym);
  const { busy, refusal, decide } = useDecision(gym, onDone);

  return (
    <Modal
      open
      onClose={onClose}
      title={`Approve ${gym.name}`}
      footer={<Footer onCancel={onClose} onConfirm={() => decide(() => approveOn(planId))} disabled={busy || !planId} label={busy ? 'Approving...' : 'Approve & Create'} tone="bg-emerald-600 hover:bg-emerald-700" />}
    >
      <div className="space-y-4">
        <div>
          <label className="block text-sm font-medium mb-1.5">Assign Plan</label>
          <select value={planId} onChange={(e) => pick(e.target.value)} className="w-full h-9 rounded-lg border border-input bg-background px-3 text-sm">
            {plans.map((plan) => (
              <option key={plan.id} value={plan.id}>
                {plan.name} - {priceOf(plan)}
              </option>
            ))}
          </select>
        </div>
        <TellTheOwner gym={gym} />
        <Refusal text={notLoaded ? 'The plans could not be loaded. Close this window and try again.' : refusal} />
      </div>
    </Modal>
  );
}

export function RejectGymWindow({ gym, onClose, onDone }: DecisionWindowProps) {
  const [reason, setReason] = useState('');
  const reject = useRejectGym();
  const { busy, refusal, decide } = useDecision(gym, onDone);

  const confirm = () =>
    decide(async () => {
      await reject.mutateAsync({ gymId: gym.id, reason: reason.trim() });
      return null;
    });

  return (
    <Modal
      open
      onClose={onClose}
      title={`Reject ${gym.name}`}
      footer={<Footer onCancel={onClose} onConfirm={confirm} disabled={busy || !reason.trim()} label={busy ? 'Rejecting...' : 'Reject Application'} tone="bg-red-600 hover:bg-red-700" />}
    >
      <label className="block text-sm font-medium mb-1.5">Reason for rejection</label>
      <textarea
        value={reason}
        onChange={(e) => setReason(e.target.value)}
        placeholder="Explain why this application is being rejected..."
        rows={4}
        className="w-full rounded-lg border border-input bg-background px-3 py-2 text-sm resize-none"
      />
      <Refusal text={refusal} />
    </Modal>
  );
}
