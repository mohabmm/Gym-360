import { howPaid, receivedOf } from '@/lib/assign-package';
import type { SessionPackageTemplate } from '@/lib/hooks/useBilling';
import type { PackageInterestLead } from '@/lib/hooks/usePt';
import type { PackageText } from '@/lib/package-text';
import type { SaleText } from '@/lib/sale-text';

/** What is sold: one of the gym's packages by its id, any other number of sessions, or the free trial. */
export const OTHER = 'other';
export const TRIAL = 'trial';

export const MOST_SESSIONS = 100;
export const MOST_TRIAL = 20;

export interface SaleForm {
  trainerId: string;
  what: string;
  sessionCount: string;
  totalPrice: string;
  paymentMethod: string;
  /** What was received now; empty: the whole price. */
  received: string;
}

export interface Offers {
  /** The gym's packages on sale. */
  templates: SessionPackageTemplate[];
  /** What the member asked for in the app, if anything. */
  asked?: PackageInterestLead;
  packages: boolean;
  trials: boolean;
}

/** The asked package while it is still on sale. */
const askedTemplate = ({ templates, asked }: Offers) => templates.find((p) => p.id === asked?.requestedTemplateId);

function startWhat(offers: Offers): string {
  if (!offers.packages) return TRIAL;
  // They asked for a number the gym has no package of.
  const [first] = offers.asked?.requestedSessions ? [] : offers.templates;
  return (askedTemplate(offers) ?? first)?.id ?? OTHER;
}

const startCount = (what: string, asked?: PackageInterestLead) => (what === TRIAL ? '1' : String(asked?.requestedSessions ?? ''));

/** The window as it opens: what the member asked for and with whom, else the gym's first package. */
export function startOfSale(offers: Offers): SaleForm {
  const what = startWhat(offers);
  return {
    trainerId: offers.asked?.trainerId ?? '',
    what,
    sessionCount: startCount(what, offers.asked),
    totalPrice: '',
    paymentMethod: 'Cash',
    received: '',
  };
}

/** The numbers of what is picked; the gym's own package brings its price. */
export function termsOf(form: SaleForm, templates: SessionPackageTemplate[]) {
  const template = templates.find((p) => p.id === form.what);
  if (template) return { template, sessions: template.sessionCount, price: template.totalPrice };
  return { sessions: Number(form.sessionCount), price: form.what === TRIAL ? 0 : Number(form.totalPrice.trim()) };
}

const isCount = (n: number, most: number) => Number.isInteger(n) && n === Math.min(Math.max(n, 1), most);

const MONEY_IS_WRONG = null;

/** The money part of the sale; null when what was received is no part of the price. */
function moneyOf(price: number, { paymentMethod, received }: SaleForm) {
  if (!price) return {};
  const part = paymentMethod ? receivedOf(received, price) : {};
  return part ? howPaid({ paymentMethod, ...part }) : MONEY_IS_WRONG;
}

/** The numbers typed by hand; the gym's own package brings right ones. */
function numbersProblem({ sessions, price }: { sessions: number; price: number }, most: number, t: SaleText): string | null {
  if (!isCount(sessions, most)) return t.badSessions(most);
  return price >= 0 ? null : t.badPrice;
}

/** What still has to be put right before the sale can go, or null. */
export function saleProblem(form: SaleForm, templates: SessionPackageTemplate[], t: SaleText, p: PackageText): string | null {
  if (!form.trainerId) return t.needsTrainer;
  const { template, sessions, price } = termsOf(form, templates);
  const typedWrong = template ? null : numbersProblem({ sessions, price }, form.what === TRIAL ? MOST_TRIAL : MOST_SESSIONS, t);
  return typedWrong ?? (moneyOf(price, form) === MONEY_IS_WRONG ? p.badReceived : null);
}

/** The sale as the two addresses of the server take it. */
export function saleRequest(form: SaleForm, templates: SessionPackageTemplate[], memberId: string) {
  const { template, sessions, price } = termsOf(form, templates);
  const who = { memberId, trainerId: form.trainerId };
  const money = moneyOf(price, form) ?? {};
  if (template) return { fromList: { ...who, templateId: template.id, ...money } };
  return { ofAnySize: { ...who, sessionCount: sessions, totalPrice: price || undefined, ...money, isTrial: form.what === TRIAL } };
}
