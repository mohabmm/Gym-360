'use client';

import { useMayCorrect } from '@/lib/hooks/usePackageCorrections';
import { useCorrectionText } from '@/lib/corrections-text';
import type { PackageStep } from '@/lib/open-package';
import { canBeCorrected, type CorrectablePackage } from '@/lib/package-corrections';
import { isOwed } from '@/lib/package-money';
import { usePackageText } from '@/lib/package-text';
import { PackageMoney } from './PackageMoney';

interface Props {
  pkg: CorrectablePackage;
  onOpen: (step: PackageStep) => void;
}

const TAKES_MONEY = 'rounded-lg border px-3 py-1.5 text-sm font-medium hover:bg-muted';
const LOOKS = 'text-sm font-medium underline underline-offset-4';

/** The way to a package's money. A free one, and one the server says nothing of, have none. */
function MoneyButton({ pkg, onOpen }: Props) {
  const t = usePackageText();
  if (!pkg.moneyState || pkg.totalPrice <= 0) return null;
  const isAwaited = isOwed(pkg) || pkg.moneyState === 'NotRecorded';
  return <button type="button" onClick={() => onOpen('money')} className={isAwaited ? TAKES_MONEY : LOOKS}>{isAwaited ? t.received : t.payments}</button>;
}

/** On a running package, quietly, since it is rare: the way to put a wrong sale right. */
function WrongSaleButton({ pkg, onOpen }: Props) {
  const t = useCorrectionText();
  const may = useMayCorrect();
  if (!may || !canBeCorrected(pkg)) return null;
  return (
    // A free trial has nothing else to be wrong than the package itself.
    <button type="button" onClick={() => onOpen(pkg.moneyState === 'Free' ? 'cancel' : 'wrong')} className="text-xs text-muted-foreground hover:text-foreground hover:underline">
      {t.wrongSale}
    </button>
  );
}

/** What was paid of a package, and what can be done about it. */
export function PackageButtons({ pkg, onOpen }: Props) {
  return (
    <div className="flex flex-wrap items-center gap-x-4 gap-y-2">
      <PackageMoney pkg={pkg} />
      <MoneyButton pkg={pkg} onOpen={onOpen} />
      <WrongSaleButton pkg={pkg} onOpen={onOpen} />
    </div>
  );
}
