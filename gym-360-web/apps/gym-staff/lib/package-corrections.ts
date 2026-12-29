'use client';

import { formatDate, useDocumentLocale, type Locale } from '@gym360/ui';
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
  cancelledSessions: p.cancelledSessions ?? 0,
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

const sessionsAr = (n: number) => (n === 1 ? 'حصة واحدة' : n === 2 ? 'حصتين' : n >= 3 && n <= 10 ? `${n} حصص` : `${n} حصة`);
const sessionsEn = (n: number) => `${n} session${n === 1 ? '' : 's'}`;

function takenAr(taken: number): string {
  if (taken <= 0) return 'يعني الباقة كلها. مفيش ولا حصة اتاخدت منها.';
  if (taken === 1) return 'والحصة اللي اتاخدت تفضل محسوبة.';
  return `${taken === 2 ? 'والحصتين' : `والـ${taken}`} اللي اتاخدوا يفضلوا محسوبين.`;
}

const TEXT = {
  en: {
    wrongSale: 'Wrong sale? Cancel or correct',
    whatWasWrong: 'What was wrong with this sale?',
    wrongPackage: 'The package itself: cancel the rest',
    wrongPrice: 'Only the price',
    wrongPayment: 'The payment: how much or how',
    wrongPaymentHint: 'Opens the payments, where each one can be corrected.',
    priceNow: (price: string) => `The price written is ${price}. The package goes on.`,
    cancelTitle: 'Cancel the rest of the package?',
    question: (left: number, taken: number) => taken > 0
      ? `${sessionsEn(left)} will be cancelled. The ${taken} already taken stay${taken === 1 ? 's' : ''} counted.`
      : `${sessionsEn(left)} will be cancelled: the whole package. None of it was used.`,
    numbers: (paid: string, taken: string) => `Paid ${paid}. The sessions taken are worth ${taken}.`,
    notRecorded: 'No payment is recorded for this package. If money was paid, record it first.',
    told: 'The member and the coach are told.',
    giveBack: 'Amount to give back (EGP)',
    howGiven: 'How it is given back',
    reason: 'Reason',
    reasonNeeded: 'Write the reason.',
    badGiveBack: (paid: string) => `Type an amount from 0 to ${paid}.`,
    cancelRest: 'Cancel the rest',
    cancelled: 'The rest of the package was cancelled.',
    priceTitle: 'Correct the package’s price',
    priceHint: 'The sessions stay as they are, and the first price stays written on the package.',
    rightPrice: 'The right price of the whole package (EGP)',
    badPrice: (paid: string) => `Type a price not below what was paid (${paid}). If the payment is wrong, correct it first.`,
    savePrice: 'Save the price',
    priceSaved: 'The price was corrected.',
    failed: 'It was not saved. Try again.',
    back: 'Back',
    takenWorth: 'The sessions taken',
    settled: 'The account is settled',
    owedToGym: (money: string) => `${money} still owed to the gym`,
    owedToMember: (money: string) => `${money} still owed to the member`,
    givenBack: (money: string) => `${money} given back`,
    giveBackNow: 'Amount given back (EGP)',
    gaveBack: 'I gave the money back',
    restCancelled: (n: number, whole: boolean) => `${whole ? 'The package was cancelled' : 'The rest was cancelled'} · ${sessionsEn(n)}`,
    counted: (n: number) => `Taken and counted: ${n}`,
    because: (reason: string) => `Reason: ${reason}`,
    priceWas: (before: string, now: string) => `Price corrected: it was ${before}, now ${now}`,
    onlyCancelled: 'Only the cancelled ones',
    nobodyCancelled: 'No package was cancelled.',
    takeBackTitle: 'Take this session back?',
    takeBackYes: 'Take back',
    takenBack: 'Taken back',
    byCoach: 'the coach',
    byDesk: 'the front desk',
    afterObjection: 'After the member objected',
    backToPackage: (name: string, left: number, total: number) => `It goes back to “${name}”: ${left} of ${total} left now, ${left + 1} after it. It stops counting for the coach.`,
    backToNothing: 'It stops counting for the member and the coach. The rest of its package was cancelled, so no session is added to it.',
    problems: {
      'Billing.PackageSessions.Conflict': 'The number of sessions left changed a moment ago. Look at the numbers, then press again.',
      'Billing.PackageCancelled.Conflict': 'The rest of this package was already cancelled. The package says who did it and why.',
      'Billing.SessionUnderReview.Conflict': 'A session of this package has the member’s objection waiting for an answer. Answer it first.',
    } as Record<string, string>,
  },
  ar: {
    wrongSale: 'بيعة غلط؟ إلغاء أو تصليح',
    whatWasWrong: 'إيه اللي غلط في البيعة دي؟',
    wrongPackage: 'الباقة نفسها غلط: إلغاء الباقي',
    wrongPrice: 'السعر بس غلط',
    wrongPayment: 'الدفعة غلط: المبلغ أو الطريقة',
    wrongPaymentHint: 'هتفتح المدفوعات، وتصلّح الدفعة من هناك.',
    priceNow: (price: string) => `السعر المكتوب ${price}. الباقة والحصص زي ما هي.`,
    cancelTitle: 'إلغاء الباقي من الباقة؟',
    question: (left: number, taken: number) => `هيتلغي ${sessionsAr(left)}، ${takenAr(taken)}`,
    numbers: (paid: string, taken: string) => `اتدفع ${paid}، وثمن الحصص اللي اتاخدت ${taken}.`,
    notRecorded: 'مفيش دفعة متسجلة على الباقة دي. لو فيه فلوس اتدفعت، سجّلها الأول.',
    told: 'هيوصل خبر للعضو والكابتن.',
    giveBack: 'المبلغ اللي هيرجع للعضو (جنيه)',
    howGiven: 'هيرجع إزاي',
    reason: 'السبب',
    reasonNeeded: 'اكتب السبب.',
    badGiveBack: (paid: string) => `اكتب مبلغ من 0 لـ ${paid}.`,
    cancelRest: 'الغي الباقي',
    cancelled: 'الباقي من الباقة اتلغى.',
    priceTitle: 'تصليح سعر الباقة',
    priceHint: 'الحصص زي ما هي، والسعر القديم يفضل مكتوب على الباقة.',
    rightPrice: 'السعر الصح للباقة كلها (جنيه)',
    badPrice: (paid: string) => `اكتب سعر مش أقل من اللي اتدفع (${paid}). لو الدفعة هي اللي غلط، صلّحها الأول.`,
    savePrice: 'احفظ السعر',
    priceSaved: 'السعر اتصلّح.',
    failed: 'ما اتحفظش. جرّب تاني.',
    back: 'رجوع',
    takenWorth: 'ثمن الحصص اللي اتاخدت',
    settled: 'الحساب خالص',
    owedToGym: (money: string) => `فاضل للجيم ${money}`,
    owedToMember: (money: string) => `فاضل للعضو ${money}`,
    givenBack: (money: string) => `رجع للعضو ${money}`,
    giveBackNow: 'المبلغ اللي رجع للعضو (جنيه)',
    gaveBack: 'رجّعت الفلوس',
    restCancelled: (n: number, whole: boolean) => `${whole ? 'الباقة اتلغت' : 'اتلغى الباقي'} · ${sessionsAr(n)}`,
    counted: (n: number) => `اللي اتاخد ومحسوب: ${sessionsAr(n)}`,
    because: (reason: string) => `السبب: ${reason}`,
    priceWas: (before: string, now: string) => `السعر اتصلّح: كان ${before} وبقى ${now}`,
    onlyCancelled: 'اللي اتلغى باقيها بس',
    nobodyCancelled: 'مفيش باقات اتلغت.',
    takeBackTitle: 'ترجّع الحصة دي؟',
    takeBackYes: 'رجّعها',
    takenBack: 'اترجّعت',
    byCoach: 'الكابتن',
    byDesk: 'الاستقبال',
    afterObjection: 'بعد اعتراض العضو',
    backToPackage: (name: string, left: number, total: number) => `هترجع لـ«${name}»: باقي دلوقتي ${left} من ${total}، وهيبقى الباقي ${left + 1}. ومش هتتحسب للكابتن.`,
    backToNothing: 'مش هتتحسب على العضو ولا للكابتن. الباقة نفسها اتلغى باقيها، فمفيش حصة هترجع لها.',
    problems: {
      'Billing.PackageSessions.Conflict': 'عدد الحصص الباقية اتغيّر من شوية. راجع الأرقام، وبعدين دوس تاني.',
      'Billing.PackageCancelled.Conflict': 'الباقي من الباقة دي اتلغى خلاص. هتلاقي مين وليه مكتوبين على الباقة.',
      'Billing.SessionUnderReview.Conflict': 'فيه حصة من الباقة دي عليها اعتراض مستني رد. رد عليه الأول.',
    } as Record<string, string>,
  },
} as const;

export type CorrectionText = (typeof TEXT)['en'];

export const correctionText = (locale: Locale): CorrectionText => TEXT[locale] as CorrectionText;
export const useCorrectionText = (): CorrectionText => correctionText(useDocumentLocale());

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

type Refusal = { response?: { data?: { errors?: { code?: string; message?: string }[] } } };

/** Why it was not saved, in the page's language where the desk can do something about it. */
export function correctionProblem(err: unknown, t: CorrectionText): string {
  const refusal = (err as Refusal)?.response?.data?.errors?.[0];
  return t.problems[refusal?.code ?? ''] ?? refusal?.message ?? t.failed;
}
