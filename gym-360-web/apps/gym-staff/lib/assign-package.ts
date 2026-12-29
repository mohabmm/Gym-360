import { pageLocale } from '@gym360/ui/lib/locale';
import { siteText } from '@/lib/site-text';

export interface PackageSale {
  memberId: string;
  trainerId: string;
  templateId: string;
  /** One of SALE_PAYMENT_METHODS; empty when the member has not paid yet: no income is written, and the package is listed as owed. */
  paymentMethod?: string;
  /** What was received at the moment of the sale, when it is only a part of the price. */
  paidAmount?: number;
}

/** What is typed in "received now": nothing means the whole price. Null when it is not a part of the price. */
export function receivedOf(typed: string, price: number): { paidAmount?: number } | null {
  if (typed.trim() === '') return {};
  const amount = Number(typed);
  if (!(amount > 0) || amount > price) return null;
  return amount === price ? {} : { paidAmount: amount };
}

/** What the server needs to sell a package: the gym and the coach used to be left out, so every sale was refused. */
export function assignPackageBody(gymId: string | undefined, sale: PackageSale): Record<string, unknown> {
  if (!gymId) throw new Error(siteText(pageLocale()).noGym);
  const { trainerId, memberId, templateId } = sale;
  return { gymId, trainerId, memberId, templateId, ...howPaid(sale) };
}

/** The money of a sale as the server takes it. "Not paid yet" is told, so the package is listed as owed. */
export function howPaid({ paymentMethod, paidAmount }: Pick<PackageSale, 'paymentMethod' | 'paidAmount'>) {
  if (!paymentMethod) return { notPaidYet: true };
  return paidAmount ? { paymentMethod, paidAmount } : { paymentMethod };
}

/** Ways to pay offered when selling to a member. `value` is the server's own word: any other is refused. */
export const SALE_PAYMENT_METHODS = [
  { value: 'Cash', label: 'Cash' },
  { value: 'Card', label: 'Card' },
  { value: 'BankTransfer', label: 'Bank Transfer' },
  { value: 'Online', label: 'Mobile Wallet / InstaPay' },
] as const;
