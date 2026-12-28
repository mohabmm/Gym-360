export interface PackageSale {
  memberId: string;
  trainerId: string;
  templateId: string;
  /** One of SALE_PAYMENT_METHODS; empty when the member has not paid yet: no income is written, and the package is listed as owed. */
  paymentMethod?: string;
}

/** What the server needs to sell a package: the gym and the coach used to be left out, so every sale was refused. */
export function assignPackageBody(gymId: string | undefined, sale: PackageSale): Record<string, unknown> {
  if (!gymId) throw new Error('No gym selected.');
  const { trainerId, memberId, templateId } = sale;
  return { gymId, trainerId, memberId, templateId, ...(sale.paymentMethod ? { paymentMethod: sale.paymentMethod } : { notPaidYet: true }) };
}

/** Ways to pay offered when selling to a member. `value` is the server's own word: any other is refused. */
export const SALE_PAYMENT_METHODS = [
  { value: 'Cash', label: 'Cash' },
  { value: 'Card', label: 'Card' },
  { value: 'BankTransfer', label: 'Bank Transfer' },
  { value: 'Online', label: 'Mobile Wallet / InstaPay' },
] as const;
