'use client';

import { useState } from 'react';
import { toast } from 'sonner';
import { PageHeader, StatusBadge, KpiCard, Modal, formatCurrency, formatDate } from '@gym360/ui';
import { CreditCard, DollarSign, Plus, Receipt, Edit, Trash2 } from 'lucide-react';
import {
  useMembershipPlans, usePayments, useVoidPayment, useCreateMembershipPlan, useUpdateMembershipPlan,
} from '@/lib/hooks/useBilling';
import { useMembers } from '@/lib/hooks/useMembers';
import { useRevenue } from '@/lib/hooks/useRevenue';
import { useRunsTheGym } from '@/lib/hooks/query-helpers';
import { apiErrorMessage } from '@/lib/api-error';
import { PackagesPanel } from '@/components/billing/PackagesPanel';
import { revenueStats } from '@/lib/dashboard-stats';
import { RecordPaymentModal } from '@/components/billing/RecordPaymentModal';

type MembershipPlan = {
  id: string;
  name: string;
  durationDays: number;
  price: number;
  isActive: boolean;
};

const tabs = ['Payments', 'Plans', 'Packages'] as const;

type MutationCallbacks = { onSuccess: () => void; onError: (err: unknown) => void };

interface SaveEntityOptions<T> {
  label: 'Plan';
  close: () => void;
  update: (entity: T, cbs: MutationCallbacks) => void;
  create: (entity: T, cbs: MutationCallbacks) => void;
}

// Create or update: an empty id means "new".
function saveEntity<T extends { id: string; name: string }>(entity: T | null, opts: SaveEntityOptions<T>) {
  if (!entity) return;
  if (!entity.name.trim()) {
    toast.error(`${opts.label} name required.`);
    return;
  }
  const cbs: MutationCallbacks = {
    onSuccess: () => {
      toast.success(`${opts.label} ${entity.id ? 'updated' : 'created'}.`);
      opts.close();
    },
    onError: (err) => toast.error(apiErrorMessage(err, `Failed to save ${opts.label.toLowerCase()}.`)),
  };
  if (entity.id) opts.update(entity, cbs);
  else opts.create(entity, cbs);
}

export default function BillingPage() {
  const [activeTab, setActiveTab] = useState<(typeof tabs)[number]>('Payments');
  const [showRecordPayment, setShowRecordPayment] = useState(false);
  const [showPlanModal, setShowPlanModal] = useState(false);
  const [editingPlan, setEditingPlan] = useState<MembershipPlan | null>(null);

  const { data: plans = [] } = useMembershipPlans();
  const { data: recentPayments = [] } = usePayments(50);
  const seesIncome = useRunsTheGym();
  const { data: monthlyRevenue = [] } = useRevenue();
  const { data: members = [] } = useMembers();
  const voidPayment = useVoidPayment();
  const createPlan = useCreateMembershipPlan();
  const updatePlan = useUpdateMembershipPlan();

  function showApiError(err: unknown, fallback: string) {
    toast.error(apiErrorMessage(err, fallback));
  }

  function openNewPlan() {
    setEditingPlan({ id: '', name: '', durationDays: 30, price: 0, isActive: true });
    setShowPlanModal(true);
  }
  function openEditPlan(p: MembershipPlan) {
    setEditingPlan({ ...p });
    setShowPlanModal(true);
  }
  function savePlan() {
    saveEntity(editingPlan, {
      label: 'Plan',
      close: () => {
        setShowPlanModal(false);
        setEditingPlan(null);
      },
      update: (p, cbs) => updatePlan.mutate(
        { id: p.id, name: p.name, durationDays: p.durationDays, price: p.price, isActive: p.isActive },
        cbs,
      ),
      create: (p, cbs) => createPlan.mutate(
        { name: p.name, durationDays: p.durationDays, price: p.price },
        cbs,
      ),
    });
  }

  function confirmVoidPayment(p: { id: string; memberName: string; amount: number }) {
    const reason = prompt(`Void payment of ${formatCurrency(p.amount)} for ${p.memberName}?\n\nEnter reason:`);
    if (!reason || !reason.trim()) return;
    voidPayment.mutate(
      { id: p.id, reason: reason.trim() },
      {
        onSuccess: () => toast.success('Payment voided.'),
        onError: (err) => showApiError(err, 'Failed to void payment.'),
      },
    );
  }

  // Soft-delete via isActive=false after a native confirm; toasts on either outcome.
  function deactivatePlan(id: string, question: string) {
    if (!confirm(question)) return;
    updatePlan.mutate(
      { id, isActive: false },
      {
        onSuccess: () => toast.success('Plan deactivated.'),
        onError: (err) => showApiError(err, 'Failed to deactivate plan.'),
      },
    );
  }

  function confirmDeactivatePlan(p: MembershipPlan) {
    deactivatePlan(p.id, `Deactivate plan "${p.name}"? Existing members keep their plan; new sign-ups won't see it.`);
  }

  const thisMonth = revenueStats(monthlyRevenue);

  return (
    <div className="space-y-6">
      <PageHeader
        title="Billing"
        description="Manage payments, plans, and session packages"
        actions={
          <button
            onClick={() => setShowRecordPayment(true)}
            className="inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90"
          >
            <Plus className="h-4 w-4" /> Record Payment
          </button>
        }
      />

      {/* KPIs */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
        {seesIncome && <KpiCard value={formatCurrency(thisMonth.current)} label="Total Revenue (This Month)" change={thisMonth.change} icon={<DollarSign className="h-5 w-5" />} variant="success" />}
        <KpiCard value={recentPayments.filter((p) => p.status === 'completed').length.toString()} label="Completed Payments" icon={<CreditCard className="h-5 w-5" />} variant="info" />
        <KpiCard value={recentPayments.filter((p) => p.status === 'voided').length.toString()} label="Voided Payments" icon={<Receipt className="h-5 w-5" />} variant="warning" />
      </div>

      {/* Tabs */}
      <div className="border-b">
        <div className="flex gap-6">
          {tabs.map((tab) => (
            <button key={tab} onClick={() => setActiveTab(tab)} className={`pb-3 text-sm font-medium border-b-2 ${activeTab === tab ? 'border-primary text-primary' : 'border-transparent text-muted-foreground hover:text-foreground'}`}>
              {tab}
            </button>
          ))}
        </div>
      </div>

      {activeTab === 'Payments' && (
        <div className="rounded-xl border bg-card shadow-sm overflow-hidden">
          <table className="w-full text-sm">
            <thead>
              <tr className="border-b bg-muted/50">
                <th className="text-left py-2.5 px-4 font-semibold text-muted-foreground">Member</th>
                <th className="text-left py-2.5 px-4 font-semibold text-muted-foreground">Type</th>
                <th className="text-left py-2.5 px-4 font-semibold text-muted-foreground">Method</th>
                <th className="text-right py-2.5 px-4 font-semibold text-muted-foreground">Amount</th>
                <th className="text-left py-2.5 px-4 font-semibold text-muted-foreground">Status</th>
                <th className="text-left py-2.5 px-4 font-semibold text-muted-foreground">Date</th>
                <th className="text-right py-2.5 px-4 font-semibold text-muted-foreground">Actions</th>
              </tr>
            </thead>
            <tbody>
              {recentPayments.map((payment) => (
                <tr key={payment.id} className="border-b last:border-0 hover:bg-muted/50">
                  <td className="py-2.5 px-4 font-medium">{payment.memberName}</td>
                  <td className="py-2.5 px-4 capitalize">{payment.type?.replace(/_/g, ' ')}</td>
                  <td className="py-2.5 px-4 capitalize">{payment.method?.replace(/_/g, ' ')}</td>
                  <td className="py-2.5 px-4 text-right font-medium">{formatCurrency(payment.amount)}</td>
                  <td className="py-2.5 px-4"><StatusBadge variant={payment.status} /></td>
                  <td className="py-2.5 px-4">{formatDate(payment.createdAt)}</td>
                  <td className="py-2.5 px-4 text-right">
                    {payment.status === 'completed' && (
                      <button
                        onClick={() => confirmVoidPayment(payment)}
                        disabled={voidPayment.isPending}
                        className="inline-flex items-center gap-1 rounded-md border border-red-200 bg-red-50 px-2 py-1 text-xs text-red-700 hover:bg-red-100 disabled:opacity-50"
                      >
                        <Trash2 className="h-3 w-3" /> Void
                      </button>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {activeTab === 'Plans' && (
        <div className="space-y-4">
          <div className="flex items-center justify-between">
            <h3 className="text-sm font-semibold">Membership Plans ({plans.length})</h3>
            <button
              onClick={openNewPlan}
              className="inline-flex items-center gap-2 rounded-lg bg-primary px-3 py-1.5 text-xs font-medium text-white hover:bg-primary/90"
            >
              <Plus className="h-3.5 w-3.5" /> New Plan
            </button>
          </div>
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
            {plans.map((p) => (
              <div key={p.id} className="rounded-xl border bg-card p-5 shadow-sm">
                <div className="flex items-start justify-between mb-2">
                  <h4 className="text-base font-semibold">{p.name}</h4>
                  <StatusBadge variant={p.isActive ? 'active' : 'inactive'} label={p.isActive ? 'Active' : 'Inactive'} />
                </div>
                <div className="mb-4">
                  <div className="text-2xl font-bold">{formatCurrency(p.price)}</div>
                  <div className="text-xs text-muted-foreground">for {p.durationDays} days</div>
                </div>
                <div className="flex items-center gap-2">
                  <button onClick={() => openEditPlan(p)} className="flex-1 inline-flex items-center justify-center gap-1.5 rounded-md border px-2 py-1.5 text-xs hover:bg-accent">
                    <Edit className="h-3 w-3" /> Edit
                  </button>
                  {p.isActive && (
                    <button
                      onClick={() => confirmDeactivatePlan(p)}
                      disabled={updatePlan.isPending}
                      className="inline-flex items-center justify-center gap-1.5 rounded-md border border-red-200 bg-red-50 px-2 py-1.5 text-xs text-red-700 hover:bg-red-100 disabled:opacity-50"
                    >
                      <Trash2 className="h-3 w-3" /> Deactivate
                    </button>
                  )}
                </div>
              </div>
            ))}
          </div>
        </div>
      )}

      {activeTab === 'Packages' && <PackagesPanel />}

      {/* Plan Edit Modal */}
      <Modal
        open={showPlanModal}
        onClose={() => setShowPlanModal(false)}
        title={editingPlan?.id ? 'Edit Plan' : 'New Plan'}
        size="md"
        footer={
          <>
            <button onClick={() => setShowPlanModal(false)} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted">Cancel</button>
            <button onClick={savePlan} disabled={createPlan.isPending || updatePlan.isPending} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50">Save</button>
          </>
        }
      >
        {editingPlan && (
          <div className="space-y-3">
            <label className="block">
              <span className="text-sm font-medium">Name</span>
              <input value={editingPlan.name} onChange={(e) => setEditingPlan({ ...editingPlan, name: e.target.value })} className="mt-1 w-full h-9 rounded-lg border px-3 text-sm" />
            </label>
            <div className="grid grid-cols-2 gap-3">
              <label className="block">
                <span className="text-sm font-medium">Duration (days)</span>
                <input type="number" value={editingPlan.durationDays} onChange={(e) => setEditingPlan({ ...editingPlan, durationDays: Number(e.target.value) })} className="mt-1 w-full h-9 rounded-lg border px-3 text-sm" />
              </label>
              <label className="block">
                <span className="text-sm font-medium">Price (EGP)</span>
                <input type="number" value={editingPlan.price} onChange={(e) => setEditingPlan({ ...editingPlan, price: Number(e.target.value) })} className="mt-1 w-full h-9 rounded-lg border px-3 text-sm" />
              </label>
            </div>
            {editingPlan.id && (
              <label className="flex items-center gap-2 text-sm">
                <input type="checkbox" checked={editingPlan.isActive} onChange={(e) => setEditingPlan({ ...editingPlan, isActive: e.target.checked })} />
                Active
              </label>
            )}
          </div>
        )}
      </Modal>

      <RecordPaymentModal open={showRecordPayment} onClose={() => setShowRecordPayment(false)} members={members} />
    </div>
  );
}
