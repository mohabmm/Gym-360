'use client';

import { useState } from 'react';
import { toast } from 'sonner';
import { Edit, Plus, Trash2 } from 'lucide-react';
import { Modal, StatusBadge, formatCurrency } from '@gym360/ui';
import { apiErrorMessage } from '@/lib/api-error';
import { useBillingText } from '@/lib/billing-text';
import { useCreateMembershipPlan, useMembershipPlans, useUpdateMembershipPlan, type MembershipPlan } from '@/lib/hooks/useBilling';
import { useSiteText } from '@/lib/site-text';
import { Field, INPUT, PLAIN, PRIMARY } from './Fields';

type Plan = Pick<MembershipPlan, 'id' | 'name' | 'durationDays' | 'price' | 'isActive'>;

/** An empty id means a new one. */
const NEW_PLAN: Plan = { id: '', name: '', durationDays: 30, price: 0, isActive: true };

function useSavePlan(onSaved: () => void) {
  const t = useBillingText();
  const create = useCreateMembershipPlan();
  const update = useUpdateMembershipPlan();

  const save = ({ id, ...plan }: Plan) => {
    if (!plan.name.trim()) {
      toast.error(t.planNeedsName);
      return;
    }
    const told = {
      onSuccess: () => {
        toast.success(id ? t.planUpdated : t.planCreated);
        onSaved();
      },
      onError: (err: unknown) => {
        toast.error(apiErrorMessage(err, t.planFailed));
      },
    };
    if (id) update.mutate({ id, ...plan }, told);
    else create.mutate({ name: plan.name, durationDays: plan.durationDays, price: plan.price }, told);
  };
  return { save, saving: create.isPending || update.isPending };
}

function PlanWindow({ start, onClose }: { start: Plan; onClose: () => void }) {
  const t = useBillingText();
  const site = useSiteText();
  const [plan, setPlan] = useState(start);
  const { save, saving } = useSavePlan(onClose);
  const set = (changed: Partial<Plan>) => setPlan({ ...plan, ...changed });
  return (
    <Modal
      open
      onClose={onClose}
      title={plan.id ? t.editPlan : t.newPlan}
      size="md"
      footer={
        <>
          <button onClick={onClose} className={PLAIN}>{site.cancel}</button>
          <button onClick={() => save(plan)} disabled={saving} className={PRIMARY}>{site.save}</button>
        </>
      }
    >
      <div className="space-y-3">
        <Field label={t.name}><input dir="auto" value={plan.name} onChange={(e) => set({ name: e.target.value })} className={INPUT} /></Field>
        <div className="grid grid-cols-2 gap-3">
          <Field label={t.duration}><input type="number" value={plan.durationDays} onChange={(e) => set({ durationDays: Number(e.target.value) })} className={INPUT} /></Field>
          <Field label={t.price}><input type="number" value={plan.price} onChange={(e) => set({ price: Number(e.target.value) })} className={INPUT} /></Field>
        </div>
        {plan.id && (
          <label className="flex items-center gap-2 text-sm">
            <input type="checkbox" checked={plan.isActive} onChange={(e) => set({ isActive: e.target.checked })} />
            {t.active}
          </label>
        )}
      </div>
    </Modal>
  );
}

function PlanCard({ plan, onEdit }: { plan: Plan; onEdit: () => void }) {
  const t = useBillingText();
  const site = useSiteText();
  const update = useUpdateMembershipPlan();
  const stop = () => {
    if (!confirm(t.deactivateQuestion(plan.name))) return;
    update.mutate({ id: plan.id, isActive: false }, {
      onSuccess: () => toast.success(t.deactivated),
      onError: (err) => toast.error(apiErrorMessage(err, t.deactivateFailed)),
    });
  };
  return (
    <div className="rounded-xl border bg-card p-5 shadow-sm">
      <div className="flex items-start justify-between mb-2">
        <h4 className="text-base font-semibold" dir="auto">{plan.name}</h4>
        <StatusBadge variant={plan.isActive ? 'active' : 'inactive'} label={plan.isActive ? t.active : t.inactive} />
      </div>
      <div className="mb-4">
        <div className="text-2xl font-bold">{formatCurrency(plan.price)}</div>
        <div className="text-xs text-muted-foreground">{t.forDays(plan.durationDays)}</div>
      </div>
      <div className="flex items-center gap-2">
        <button onClick={onEdit} className="flex-1 inline-flex items-center justify-center gap-1.5 rounded-md border px-2 py-1.5 text-xs hover:bg-accent">
          <Edit className="h-3 w-3" /> {site.edit}
        </button>
        {plan.isActive && (
          <button
            onClick={stop}
            disabled={update.isPending}
            className="inline-flex items-center justify-center gap-1.5 rounded-md border border-red-200 bg-red-50 px-2 py-1.5 text-xs text-red-700 hover:bg-red-100 disabled:opacity-50"
          >
            <Trash2 className="h-3 w-3" /> {t.deactivate}
          </button>
        )}
      </div>
    </div>
  );
}

/** What the gym sells by the month: each plan with its price, a new one, and stopping one for new members. */
export function MembershipPlans() {
  const t = useBillingText();
  const { data: plans = [] } = useMembershipPlans();
  const [open, setOpen] = useState<Plan | null>(null);
  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <h3 className="text-sm font-semibold">{t.plans(plans.length)}</h3>
        <button onClick={() => setOpen(NEW_PLAN)} className="inline-flex items-center gap-2 rounded-lg bg-primary px-3 py-1.5 text-xs font-medium text-white hover:bg-primary/90">
          <Plus className="h-3.5 w-3.5" /> {t.newPlan}
        </button>
      </div>
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
        {plans.map((plan) => <PlanCard key={plan.id} plan={plan} onEdit={() => setOpen(plan)} />)}
      </div>
      {open && <PlanWindow start={open} onClose={() => setOpen(null)} />}
    </div>
  );
}
