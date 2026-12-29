import type { CorrectablePackage } from '@/lib/package-corrections';

/** Which window about a package is open: its money, or one of the steps that put a wrong sale right. */
export type PackageStep = 'money' | 'wrong' | 'cancel' | 'price';

export interface OpenPackage {
  pkg: CorrectablePackage;
  step: PackageStep;
}

interface ListOnPage {
  packages: CorrectablePackage[];
  /** It holds only packages with money still to come. */
  onlyOwed?: boolean;
}

const allPaid = (p: CorrectablePackage): CorrectablePackage => ({ ...p, moneyState: 'Paid', paidAmount: p.amountDue ?? p.totalPrice });

/** The opened package as the page knows it now. Gone from the list of who still owes, all of it was paid meanwhile. */
export function asItIsNow(opened: CorrectablePackage, { packages, onlyOwed }: ListOnPage): CorrectablePackage {
  const listed = packages.find((p) => p.id === opened.id);
  if (listed) return listed;
  return onlyOwed ? allPaid(opened) : opened;
}
