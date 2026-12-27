export interface PackageSale {
  memberId: string;
  trainerId: string;
  templateId: string;
  /** One of SALE_PAYMENT_METHODS; empty when the member has not paid yet, so no income is written. */
  paymentMethod?: string;
}

/** What the server needs to sell a package: the gym and the coach used to be left out, so every sale was refused. */
export function assignPackageBody(gymId: string | undefined, sale: PackageSale) {
  if (!gymId) throw new Error('No gym selected.');
  return { gymId, trainerId: sale.trainerId, memberId: sale.memberId, templateId: sale.templateId, paymentMethod: sale.paymentMethod || undefined };
}

/** Ways to pay offered when selling to a member. `value` is the server's own word: any other is refused. */
export const SALE_PAYMENT_METHODS = [
  { value: 'Cash', label: 'Cash' },
  { value: 'Card', label: 'Card' },
  { value: 'BankTransfer', label: 'Bank Transfer' },
  { value: 'Online', label: 'Mobile Wallet / InstaPay' },
] as const;
