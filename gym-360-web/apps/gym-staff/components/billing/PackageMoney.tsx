import { usePackageText } from '@/lib/package-text';
import { isOwed, moneyText, type PackagePrice } from '@/lib/package-money';
import { useCorrectionText } from '@/lib/corrections-text';
import { cancelledMoney, leftToGiveBack } from '@/lib/package-corrections';

type Money = PackagePrice & { status?: string };

function useMoneyText(pkg: Money): string | null {
  const [t, corrections] = [usePackageText(), useCorrectionText()];
  const isSettledApart = pkg.status === 'Cancelled' && pkg.moneyState !== 'NotRecorded';
  return isSettledApart ? cancelledMoney(pkg, corrections) : moneyText(pkg, t);
}

const WAITS = 'inline-block rounded-full bg-amber-100 px-2 py-0.5 text-xs font-medium text-amber-800 dark:bg-amber-950 dark:text-amber-200';

/** What was paid of a package, marked when money is still to come. */
export function PackageMoney({ pkg }: { pkg: Money }) {
  const text = useMoneyText(pkg);
  const waits = isOwed(pkg) || leftToGiveBack(pkg) > 0;
  return text ? <span className={waits ? WAITS : 'text-xs text-muted-foreground'}>{text}</span> : null;
}
