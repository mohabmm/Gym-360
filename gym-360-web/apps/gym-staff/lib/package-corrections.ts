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
  /** The part of it that the gym gave back of its own will, once cancelled; `amountDue` is already without it. An older server does not say. */
  forgivenAmount?: number | null;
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
  forgivenAmount: p.forgivenAmount,
  priceBefore: p.priceBefore,
  priceCorrectedByName: p.priceCorrectedByName,
  priceCorrectionReason: p.priceCorrectionReason,
  priceCorrectedAt: p.priceCorrectedAt,
});

const line = (...parts: (string | null | undefined | false)[]) => parts.filter(Boolean).join(' · ');

export const isCancelled = (p: { status: string }) => p.status === 'Cancelled';

const isRunning = (p: CorrectablePackage) => p.status === 'Active' && p.remainingSessions > 0;

/** Running, on a server that can put it right (an older one does not say what is due). */
export const canBeCorrected = (p: CorrectablePackage) => p.amountDue != null && isRunning(p);

export const sessionsTaken = (p: CorrectablePackage) => p.totalSessions - p.remainingSessions - (p.cancelledSessions ?? 0);

/** What goes back when nothing else was agreed: what was paid, without the sessions taken. */
export const suggestedGiveBack = (p: CorrectablePackage) => Math.max(0, (p.paidAmount ?? 0) - (p.takenValue ?? 0));

/** How the account stands once this much is handed over. */
export function afterGivingBack(p: CorrectablePackage, givenBack: number, t: CorrectionText): string {
  const owed = (p.takenValue ?? 0) - (p.paidAmount ?? 0);
  // More than was due back is the gym's own will and no debt of the member's; an older server still counts it as one.
  const goodWill = p.forgivenAmount == null ? 0 : Math.max(0, givenBack - Math.max(0, -owed));
  const stands = balanceText(owed + givenBack - goodWill, t);
  return goodWill > 0 ? line(t.forgiven(priceText(goodWill)), stands) : stands;
}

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
  const hadMoney = p.totalPrice > 0 && Math.max(due, paid) > 0;
  return hadMoney ? balanceText(due - paid, t) : null;
}

const sumOf = (say: (money: string) => string, sum: number | null | undefined) => (sum ? say(priceText(sum)) : null);

function cancelLines(p: CorrectablePackage, t: CorrectionText) {
  const taken = sessionsTaken(p);
  return [
    line(t.restCancelled(p.cancelledSessions ?? 0, taken <= 0), p.cancelledAt && formatDate(p.cancelledAt), p.cancelledByName),
    sumOf(t.givenBack, p.givenBackAmount),
    sumOf(t.forgiven, p.forgivenAmount),
    taken > 0 && t.counted(taken),
    p.cancelReason && t.because(p.cancelReason),
  ];
}

function priceLine(p: CorrectablePackage, before: number, t: CorrectionText) {
  const when = p.priceCorrectedAt && formatDate(p.priceCorrectedAt);
  return line(t.priceWas(priceText(before), priceText(p.totalPrice)), p.priceCorrectedByName, when, p.priceCorrectionReason && t.because(p.priceCorrectionReason));
}

/** What was done, who did it, when and why: the lines under a package that was put right. */
export function correctionLines(p: CorrectablePackage, t: CorrectionText): string[] {
  const lines = [...(isCancelled(p) ? cancelLines(p, t) : []), p.priceBefore != null && priceLine(p, p.priceBefore, t)];
  return lines.filter((text): text is string => !!text);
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
