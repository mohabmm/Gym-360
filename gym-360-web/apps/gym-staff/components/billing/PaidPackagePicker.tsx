'use client';

import { type MemberPackage, useMemberPackages } from '@/lib/hooks/useMembers';
import { useBillingText } from '@/lib/billing-text';
import { type MemberText, packageName, useMemberText } from '@/lib/members-text';
import { moneyText } from '@/lib/package-money';
import { type PtText, usePtText } from '@/lib/pt-text';
import { useSiteText } from '@/lib/site-text';

interface Props {
  memberId: string;
  value: string;
  onPick: (picked: MemberPackage | undefined) => void;
}

function Hint({ children }: { children: string }) {
  return <p className="text-sm text-muted-foreground">{children}</p>;
}

const label = (p: MemberPackage, m: MemberText, pt: PtText) => [packageName(p.name, m), moneyText(p), pt.sessionsLeft({ remaining: p.remainingSessions, total: p.totalSessions })].filter(Boolean).join(' — ');

/** Which of the member's packages the money is for. A package they do not have yet is sold from the Packages tab. */
export function PaidPackagePicker({ memberId, value, onPick }: Props) {
  const t = useBillingText();
  const m = useMemberText();
  const pt = usePtText();
  const site = useSiteText();
  const { data: packages, isLoadingError: isError, refetch } = useMemberPackages(memberId);
  if (!memberId) return <Hint>{t.memberFirst}</Hint>;
  if (!packages && isError) {
    return (
      <p role="alert" className="text-sm text-destructive">
        {t.packagesFailed}{' '}
        <button type="button" onClick={() => refetch()} className="font-medium underline">{site.tryAgain}</button>
      </p>
    );
  }
  if (!packages) return <Hint>{t.packagesLoading}</Hint>;
  if (packages.length === 0) {
    return <Hint>{t.noPackage}</Hint>;
  }
  return (
    <label className="block">
      <span className="block text-sm font-medium mb-1.5">{t.forPackage}</span>
      <select value={value} onChange={(e) => onPick(packages.find((p) => p.id === e.target.value))} className="w-full h-9 rounded-lg border border-input bg-background px-3 text-sm">
        <option value="">{t.pickPackage}</option>
        {packages.map((p) => <option key={p.id} value={p.id}>{label(p, m, pt)}</option>)}
      </select>
    </label>
  );
}
