'use client';

import { useState } from 'react';
import { CreditCard, DollarSign, Plus, Receipt } from 'lucide-react';
import { PageHeader, KpiCard, formatCurrency } from '@gym360/ui';
import { MembershipPlans } from '@/components/billing/MembershipPlans';
import { PackagesPanel } from '@/components/billing/PackagesPanel';
import { PaymentsTable } from '@/components/billing/PaymentsTable';
import { RecordPaymentModal } from '@/components/billing/RecordPaymentModal';
import { UnderlineTabs } from '@/components/UnderlineTabs';
import { useBillingText } from '@/lib/billing-text';
import { revenueStats } from '@/lib/dashboard-stats';
import { useRunsTheGym } from '@/lib/hooks/query-helpers';
import { usePayments } from '@/lib/hooks/useBilling';
import { useMembers } from '@/lib/hooks/useMembers';
import { useRevenue } from '@/lib/hooks/useRevenue';

const TABS = ['Payments', 'Plans', 'Packages'] as const;

function Totals({ statuses }: { statuses: string[] }) {
  const t = useBillingText();
  const seesIncome = useRunsTheGym();
  const { data: monthlyRevenue = [] } = useRevenue();
  const thisMonth = revenueStats(monthlyRevenue);
  const count = (status: string) => statuses.filter((s) => s === status).length.toString();
  return (
    <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
      {seesIncome && <KpiCard value={formatCurrency(thisMonth.current)} label={t.revenue} change={thisMonth.change} icon={<DollarSign className="h-5 w-5" />} variant="success" />}
      <KpiCard value={count('completed')} label={t.completed} icon={<CreditCard className="h-5 w-5" />} variant="info" />
      <KpiCard value={count('voided')} label={t.voided} icon={<Receipt className="h-5 w-5" />} variant="warning" />
    </div>
  );
}

export default function BillingPage() {
  const t = useBillingText();
  const [tab, setTab] = useState<(typeof TABS)[number]>('Payments');
  const [recording, setRecording] = useState(false);
  const { data: payments = [] } = usePayments(50);
  const { data: members = [] } = useMembers();

  return (
    <div className="space-y-6">
      <PageHeader
        title={t.title}
        description={t.description}
        actions={
          <button onClick={() => setRecording(true)} className="inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90">
            <Plus className="h-4 w-4" /> {t.record}
          </button>
        }
      />
      <Totals statuses={payments.map((p) => p.status)} />
      <UnderlineTabs tabs={TABS} active={tab} onChange={setTab} nameOf={(name) => t.tabs[name]} />
      {tab === 'Payments' && <PaymentsTable payments={payments} />}
      {tab === 'Plans' && <MembershipPlans />}
      {tab === 'Packages' && <PackagesPanel />}
      <RecordPaymentModal open={recording} onClose={() => setRecording(false)} members={members} />
    </div>
  );
}
