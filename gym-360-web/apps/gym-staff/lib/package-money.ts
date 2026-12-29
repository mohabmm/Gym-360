import { type PackageText, packageText } from '@/lib/package-text';

/** A price to the piaster: 4500.50 is EGP 4,500.50, not 4,501. */
export function priceText(amount: number): string {
  const digits = Number.isInteger(amount) ? 0 : 2;
  return new Intl.NumberFormat('en-EG', { style: 'currency', currency: 'EGP', minimumFractionDigits: digits, maximumFractionDigits: digits }).format(amount);
}

/** NotRecorded: nobody wrote anything about its money (an old sale, an imported one). It may well be paid. */
export type MoneyState = 'Free' | 'Paid' | 'PartPaid' | 'NotPaid' | 'NotRecorded';

export interface PackagePrice {
  totalPrice: number;
  paidAmount?: number | null;
  moneyState?: MoneyState | null;
  /** What is paid for it in the end: the price or, once the rest is cancelled, the value of the sessions taken. */
  amountDue?: number | null;
}

/** What was paid of a package's price, in words; null when the server does not say. */
export function moneyText(p: PackagePrice, t: PackageText = packageText('en')): string | null {
  const price = priceText(p.totalPrice);
  switch (p.moneyState) {
    case 'Free': return t.free;
    case 'Paid': return t.paidInFull;
    case 'PartPaid': return t.paidPart(priceText(p.paidAmount ?? 0), price);
    case 'NotPaid': return t.paidNothing(price);
    case 'NotRecorded': return t.notRecorded;
    default: return null;
  }
}

export const isOwed = (p: PackagePrice) => p.moneyState === 'PartPaid' || p.moneyState === 'NotPaid';

export const leftToPay = (p: PackagePrice) => Math.max(0, (p.amountDue ?? p.totalPrice) - (p.paidAmount ?? 0));

/** What to ask once before taking more money for a package than is left to pay; null when there is nothing to ask. */
export function paymentWarning(p: PackagePrice | undefined, amount: number): string | null {
  if (!p?.moneyState || amount <= leftToPay(p)) return null;
  if (p.moneyState === 'Paid') return `This package is already paid in full (${priceText(p.paidAmount ?? 0)}).`;
  if (p.moneyState === 'Free') return 'This package is free.';
  return `Only ${priceText(leftToPay(p))} is left to pay for this package.`;
}
