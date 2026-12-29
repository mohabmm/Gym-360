'use client';

import { useState } from 'react';
import { usePackageText } from '@/lib/package-text';
import { isOwed } from '@/lib/package-money';
import { PackageMoney } from './PackageMoney';
import { PackageMoneyModal, type PackageWithMoney } from './PackageMoneyModal';

/** What was paid of a package, and the way to its money: a free one and one the server says nothing of have none. */
export function PackageMoneyButton({ pkg }: { pkg: PackageWithMoney }) {
  const t = usePackageText();
  const [open, setOpen] = useState(false);
  const hasAccount = pkg.totalPrice > 0 && !!pkg.moneyState;
  return (
    <div className="flex flex-wrap items-center gap-3">
      <PackageMoney pkg={pkg} />
      {hasAccount && (
        <button type="button" onClick={() => setOpen(true)} className="text-sm font-medium text-primary hover:underline">
          {isOwed(pkg) || pkg.moneyState === 'NotRecorded' ? t.received : t.payments}
        </button>
      )}
      {open && <PackageMoneyModal pkg={pkg} onClose={() => setOpen(false)} />}
    </div>
  );
}
