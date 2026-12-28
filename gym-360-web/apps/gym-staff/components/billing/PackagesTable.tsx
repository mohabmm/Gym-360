'use client';

import { useState } from 'react';
import { Plus } from 'lucide-react';
import { formatDate } from '@gym360/ui';
import { type ActivePackage, useActivePackages, useOwedPackages } from '@/lib/hooks/useBilling';
import { usePtText } from '@/lib/pt-text';
import { PackageMoney } from './PackageMoney';

const HEAD = 'text-left py-2.5 px-4 font-semibold text-muted-foreground';
const CELL = 'py-2.5 px-4';

function SessionsLeft({ pkg }: { pkg: ActivePackage }) {
  const pt = usePtText();
  return (
    <div className="flex items-center gap-2">
      <div className="h-1.5 w-20 rounded-full bg-muted overflow-hidden">
        <div className="h-full bg-primary" style={{ width: `${(pkg.remaining / pkg.total) * 100}%` }} />
      </div>
      <span className="text-xs text-muted-foreground">{pt.sessionsLeft(pkg)}</span>
    </div>
  );
}

function Rows({ packages }: { packages: ActivePackage[] }) {
  return packages.map((pk) => (
    <tr key={pk.id} className="border-b last:border-0 hover:bg-muted/50">
      <td className={`${CELL} font-medium`}>{pk.memberName}</td>
      <td className={CELL}>{pk.templateName}</td>
      <td className={CELL}><SessionsLeft pkg={pk} /></td>
      <td className={CELL}><PackageMoney pkg={pk} /></td>
      <td className={CELL}>{formatDate(pk.expiresAt)}</td>
    </tr>
  ));
}

/** The gym's running packages, or everybody with money still to pay (also after the last session). */
function useShownPackages(onlyOwed: boolean) {
  const active = useActivePackages();
  const owed = useOwedPackages(onlyOwed);
  return onlyOwed ? owed : active;
}

export function PackagesTable({ onSell }: { onSell: () => void }) {
  const pt = usePtText();
  const [onlyOwed, setOnlyOwed] = useState(false);
  const { data: packages = [], isLoading, isError } = useShownPackages(onlyOwed);
  const nothing = isError ? 'Could not load the packages. Refresh the page to try again.' : 'Nobody owes anything on a package.';

  return (
    <div>
      <div className="flex flex-wrap items-center justify-between gap-2 mb-3">
        <h3 className="text-sm font-semibold">{onlyOwed ? 'Still to pay' : 'Active Packages'} ({packages.length})</h3>
        <div className="flex items-center gap-4">
          <label className="flex items-center gap-2 text-xs font-medium">
            <input type="checkbox" checked={onlyOwed} onChange={(e) => setOnlyOwed(e.target.checked)} />
            Only who still owes
          </label>
          <button onClick={onSell} className="inline-flex items-center gap-2 rounded-lg border px-3 py-1.5 text-xs font-medium hover:bg-accent">
            <Plus className="h-3.5 w-3.5" /> Assign to member
          </button>
        </div>
      </div>
      <div className="rounded-xl border bg-card shadow-sm overflow-x-auto">
        <table className="w-full text-sm">
          <thead>
            <tr className="border-b bg-muted/50">
              {['Member', 'Template', pt.sessions, 'Paid', 'Expires'].map((name) => <th key={name} className={HEAD}>{name}</th>)}
            </tr>
          </thead>
          <tbody><Rows packages={packages} /></tbody>
        </table>
        {(onlyOwed || isError) && !isLoading && packages.length === 0 && <p className="p-4 text-sm text-muted-foreground">{nothing}</p>}
      </div>
    </div>
  );
}
