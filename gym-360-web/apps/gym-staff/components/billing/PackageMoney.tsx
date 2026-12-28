import { usePackageText } from '@/lib/package-text';
import { isOwed, moneyText, type PackagePrice } from '@/lib/package-money';

/** What was paid of a package, marked when money is still to come. */
export function PackageMoney({ pkg }: { pkg: PackagePrice }) {
  const text = moneyText(pkg, usePackageText());
  if (!text) return null;
  return isOwed(pkg)
    ? <span className="inline-block rounded-full bg-amber-100 px-2 py-0.5 text-xs font-medium text-amber-800 dark:bg-amber-950 dark:text-amber-200">{text}</span>
    : <span className="text-xs text-muted-foreground">{text}</span>;
}
