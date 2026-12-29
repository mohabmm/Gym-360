import type { SessionPackageTemplate } from '@/lib/hooks/useBilling';
import type { PackageText } from '@/lib/package-text';

/** A price template as it is typed. The desk types the price of the whole package: that is how gyms quote it. */
export interface TemplateForm {
  id: string;
  name: string;
  sessionCount: string;
  totalPrice: string;
  /** Empty: no end date. */
  validityDays: string;
}

export const formOf = (t?: SessionPackageTemplate): TemplateForm => ({
  id: t?.id ?? '',
  name: t?.name ?? '',
  sessionCount: t ? String(t.sessionCount) : '',
  totalPrice: t ? String(t.totalPrice) : '',
  validityDays: t?.validityDays ? String(t.validityDays) : '',
});

const isWhole = (typed: string, from: number, to: number) => Number.isInteger(Number(typed)) && Number(typed) >= from && Number(typed) <= to;

/** The first thing wrong with what is typed, or null. */
export function templateProblem(form: TemplateForm, t: PackageText): string | null {
  if (!form.name.trim()) return t.nameNeeded;
  if (!isWhole(form.sessionCount, 1, Number.MAX_SAFE_INTEGER)) return t.sessionsNeeded;
  if (!(Number(form.totalPrice) > 0)) return t.priceNeeded;
  return form.validityDays && !isWhole(form.validityDays, 1, 730) ? t.badValidity : null;
}

/** The server keeps a price per session and the whole price. Days go along only while they count: what is kept stays. */
export function templateBody(form: TemplateForm, daysCount: boolean) {
  const sessionCount = Number(form.sessionCount);
  const totalPrice = Number(form.totalPrice);
  const days = form.validityDays ? { validityDays: Number(form.validityDays) } : form.id ? { clearValidity: true } : {};
  return { name: form.name.trim(), sessionCount, totalPrice, pricePerSession: totalPrice / sessionCount, ...(daysCount ? days : {}) };
}
