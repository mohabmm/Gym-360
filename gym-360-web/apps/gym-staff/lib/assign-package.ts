export interface PackageSale {
  memberId: string;
  trainerId: string;
  templateId: string;
}

/** What the server needs to sell a package: the gym and the coach used to be left out, so every sale was refused. */
export function assignPackageBody(gymId: string | undefined, sale: PackageSale) {
  if (!gymId) throw new Error('No gym selected.');
  return { gymId, trainerId: sale.trainerId, memberId: sale.memberId, templateId: sale.templateId };
}
