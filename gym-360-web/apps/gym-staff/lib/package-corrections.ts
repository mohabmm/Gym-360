import { formatDate } from '@gym360/ui';
import type { CorrectionText } from '@/lib/corrections-text';
import { priceText, type PackagePrice } from '@/lib/package-money';

/** What the desk put right on a package: the rest cancelled, or only the price corrected. It stays readable. */
export interface PackageCorrections {
  cancelledSessions?: number;
  cancelledAt?: string | null;
  cancelledByName?: string | null;
  cancelReason?: string | null;
  givenBackAmount?: number | null;
  /** The value of the sessions taken so far. */
  takenValue?: number | null;
  priceBefore?: number | null;
  priceCorrectedByName?: string | null;
  priceCorrectionReason?: string | null;
  priceCorrectedAt?: string | null;
}

/** A package as the correction windows need it, from any list of the site. */
export interface CorrectablePackage extends PackagePrice, PackageCorrections {
  id: string;
  memberName: string;
  status: string;
  totalSessions: number;
  remainingSessions: number;
}

/** Those fields of the server's answer. */
export const correctionsOf = (p: PackageCorrections): PackageCorrections => ({
  cancelledSessions: p.cancelledSessions,
  cancelledAt: p.cancelledAt,
  cancelledByName: p.cancelledByName,
  cancelReason: p.cancelReason,
  givenBackAmount: p.givenBackAmount,
  takenValue: p.takenValue,
  priceBefore: p.priceBefore,
  priceCorrectedByName: p.priceCorrectedByName,
  priceCorrectionReason: p.priceCorrectionReason,
  priceCorrectedAt: p.priceCorrectedAt,
});

export const isCancelled = (p: { status: string }) => p.status === 'Cancelled';

/** Running, on a server that can put it right (an older one does not say what is due). */
export const canBeCorrected = (p: CorrectablePackage) => p.amountDue != null && p.status === 'Active' && p.remainingSessions > 0;

export const sessionsTaken = (p: CorrectablePackage) => p.totalSessions - p.remainingSessions - (p.cancelledSessions ?? 0);

/** What goes back when nothing else was agreed: what was paid, without the sessions taken. */
export const suggestedGiveBack = (p: CorrectablePackage) => Math.max(0, (p.paidAmount ?? 0) - (p.takenValue ?? 0));

/** How the account stands once this much is handed over. */
export const afterGivingBack = (p: CorrectablePackage, givenBack: number, t: CorrectionText) =>
  balanceText((p.takenValue ?? 0) - (p.paidAmount ?? 0) + givenBack, t);

/** Who still has money with whom: above zero is for the gym, below zero for the member. */
export function balanceText(owed: number, t: CorrectionText): string {
  if (Math.abs(owed) < 0.01) return t.settled;
  return owed > 0 ? t.owedToGym(priceText(owed)) : t.owedToMember(priceText(-owed));
}

/** Money of a cancelled package that is still with the gym and not for the sessions taken. */
export const leftToGiveBack = (p: PackagePrice & { status?: string }) =>
  p.status === 'Cancelled' ? Math.max(0, (p.paidAmount ?? 0) - (p.amountDue ?? 0)) : 0;

/** The money line of a cancelled package; null where no money was in it. */
export function cancelledMoney(p: PackagePrice, t: CorrectionText): string | null {
  const [due, paid] = [p.amountDue ?? 0, p.paidAmount ?? 0];
  return p.totalPrice > 0 && (due > 0 || paid > 0) ? balanceText(due - paid, t) : null;
}

const line = (...parts: (string | null | undefined | false)[]) => parts.filter(Boolean).join(' · ');

/** What was done, who did it, when and why: the lines under a package that was put right. */
export function correctionLines(p: CorrectablePackage, t: CorrectionText): string[] {
  const lines: string[] = [];
  const taken = sessionsTaken(p);
  if (isCancelled(p)) {
    lines.push(line(t.restCancelled(p.cancelledSessions ?? 0, taken <= 0), p.cancelledAt && formatDate(p.cancelledAt), p.cancelledByName));
    if (p.givenBackAmount) lines.push(t.givenBack(priceText(p.givenBackAmount)));
    if (taken > 0) lines.push(t.counted(taken));
    if (p.cancelReason) lines.push(t.because(p.cancelReason));
  }
  if (p.priceBefore != null) {
    lines.push(line(t.priceWas(priceText(p.priceBefore), priceText(p.totalPrice)), p.priceCorrectedByName,
      p.priceCorrectedAt && formatDate(p.priceCorrectedAt), p.priceCorrectionReason && t.because(p.priceCorrectionReason)));
  }
  return lines;
}

/** Set on a session once it stopped counting. */
export interface TakenBack {
  at?: string | null;
  byCoach?: boolean;
  afterObjection?: boolean;
  reason?: string | null;
  byName?: string | null;
}

/** «اترجّعت · نهى · 29/12» and why. */
export function takenBackLines(back: TakenBack, t: CorrectionText): string[] {
  const who = back.byName || (back.byCoach ? t.byCoach : t.byDesk);
  const why = back.afterObjection ? line(t.afterObjection, back.reason) : back.reason && t.because(back.reason);
  return [line(t.takenBack, who, back.at && formatDate(back.at)), why].filter((text): text is string => !!text);
}
