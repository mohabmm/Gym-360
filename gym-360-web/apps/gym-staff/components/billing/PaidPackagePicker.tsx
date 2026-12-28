'use client';

import { formatCurrency } from '@gym360/ui';
import { useMemberPackages } from '@/lib/hooks/useMembers';

interface Props {
  memberId: string;
  value: string;
  onPick: (packageId: string) => void;
}

/** Which of the member's packages the money is for. A package they do not have yet is sold from the Packages tab. */
export function PaidPackagePicker({ memberId, value, onPick }: Props) {
  const { data: packages = [], isLoading } = useMemberPackages(memberId);
  if (!memberId) return <p className="text-sm text-muted-foreground">Select the member first.</p>;
  if (!isLoading && packages.length === 0) {
    return <p className="text-sm text-muted-foreground">This member has no package. Sell one from Packages → Assign to member; the payment is recorded with it.</p>;
  }
  return (
    <label className="block">
      <span className="block text-sm font-medium mb-1.5">For package</span>
      <select value={value} onChange={(e) => onPick(e.target.value)} className="w-full h-9 rounded-lg border border-input bg-background px-3 text-sm">
        <option value="">Select package...</option>
        {packages.map((p) => <option key={p.id} value={p.id}>{`${p.name} — ${formatCurrency(p.totalPrice)}, ${p.remainingSessions} left of ${p.totalSessions}`}</option>)}
      </select>
    </label>
  );
}
