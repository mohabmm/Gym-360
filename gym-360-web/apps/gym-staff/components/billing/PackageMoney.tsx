import { usePackageText } from '@/lib/package-text';
import { isOwed, moneyText, type PackagePrice } from '@/lib/package-money';
import { useCorrectionText } from '@/lib/corrections-text';
import { cancelledMoney, leftToGiveBack } from '@/lib/package-corrections';

/** What was paid of a package, marked when money is still to come. */
export function PackageMoney({ pkg }: { pkg: PackagePrice & { status?: string } }) {
  const [t, corrections] = [usePackageText(), useCorrectionText()];
  const text = pkg.status === 'Cancelled' && pkg.moneyState !== 'NotRecorded' ? cancelledMoney(pkg, corrections) : moneyText(pkg, t);
  if (!text) return null;
  return isOwed(pkg) || leftToGiveBack(pkg) > 0
    ? <span className="inline-block rounded-full bg-amber-100 px-2 py-0.5 text-xs font-medium text-amber-800 dark:bg-amber-950 dark:text-amber-200">{text}</span>
    : <span className="text-xs text-muted-foreground">{text}</span>;
}
