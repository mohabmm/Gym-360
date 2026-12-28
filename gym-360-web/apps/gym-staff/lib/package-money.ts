import { formatCurrency } from '@gym360/ui';

/** NotRecorded: nobody wrote anything about its money (an old sale, an imported one). It may well be paid. */
export type MoneyState = 'Free' | 'Paid' | 'PartPaid' | 'NotPaid' | 'NotRecorded';

export interface PackagePrice {
  totalPrice: number;
  paidAmount?: number | null;
  moneyState?: MoneyState | null;
}

/** What was paid of a package's price, in words; null when the server does not say. */
export function moneyText(p: PackagePrice): string | null {
  switch (p.moneyState) {
    case 'Free': return 'Free';
    case 'Paid': return 'Paid in full';
    case 'PartPaid': return `Paid ${formatCurrency(p.paidAmount ?? 0)} of ${formatCurrency(p.totalPrice)}`;
    case 'NotPaid': return `Not paid yet (${formatCurrency(p.totalPrice)})`;
    case 'NotRecorded': return 'No payment recorded';
    default: return null;
  }
}

export const isOwed = (p: PackagePrice) => p.moneyState === 'PartPaid' || p.moneyState === 'NotPaid';

export const leftToPay = (p: PackagePrice) => Math.max(0, p.totalPrice - (p.paidAmount ?? 0));

/** What to ask once before taking more money for a package than is left to pay; null when there is nothing to ask. */
export function paymentWarning(p: PackagePrice | undefined, amount: number): string | null {
  if (!p?.moneyState || amount <= leftToPay(p)) return null;
  if (p.moneyState === 'Paid') return `This package is already paid in full (${formatCurrency(p.paidAmount ?? 0)}).`;
  if (p.moneyState === 'Free') return 'This package is free.';
  return `Only ${formatCurrency(leftToPay(p))} is left to pay for this package.`;
}
