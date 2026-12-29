'use client';

import { type MemberPackage, useMemberPackages } from '@/lib/hooks/useMembers';
import { moneyText } from '@/lib/package-money';

interface Props {
  memberId: string;
  value: string;
  onPick: (picked: MemberPackage | undefined) => void;
}

function Hint({ children }: { children: string }) {
  return <p className="text-sm text-muted-foreground">{children}</p>;
}

const label = (p: MemberPackage) => [p.name, moneyText(p), `${p.remainingSessions} left of ${p.totalSessions}`].filter(Boolean).join(' — ');

/** Which of the member's packages the money is for. A package they do not have yet is sold from the Packages tab. */
export function PaidPackagePicker({ memberId, value, onPick }: Props) {
  const { data: packages, isLoadingError: isError, refetch } = useMemberPackages(memberId);
  if (!memberId) return <Hint>Select the member first.</Hint>;
  if (!packages && isError) {
    return (
      <p role="alert" className="text-sm text-destructive">
        Could not load this member&apos;s packages, so the payment cannot be recorded yet.{' '}
        <button type="button" onClick={() => refetch()} className="font-medium underline">Try again</button>
      </p>
    );
  }
  if (!packages) return <Hint>Loading this member’s packages…</Hint>;
  if (packages.length === 0) {
    return <Hint>This member has no package. Sell one from Packages → Assign to member; the payment is recorded with it.</Hint>;
  }
  return (
    <label className="block">
      <span className="block text-sm font-medium mb-1.5">For package</span>
      <select value={value} onChange={(e) => onPick(packages.find((p) => p.id === e.target.value))} className="w-full h-9 rounded-lg border border-input bg-background px-3 text-sm">
        <option value="">Select package...</option>
        {packages.map((p) => <option key={p.id} value={p.id}>{label(p)}</option>)}
      </select>
    </label>
  );
}
