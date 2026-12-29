import { type ClassValue, clsx } from 'clsx';
import { twMerge } from 'tailwind-merge';
import { pageLocale } from './locale';
import type { Count, Name, Phone, Pounds } from './said';

export function cn(...inputs: ClassValue[]): string {
  return twMerge(clsx(inputs));
}

/** An ISO 4217 currency code such as 'EGP'. */
type CurrencyCode = string;

/** Pounds are written «جنيه» on an Arabic page. */
function money(amount: Pounds, currency: CurrencyCode, digits: Count): string {
  const rounded = { minimumFractionDigits: digits, maximumFractionDigits: digits };
  if (pageLocale() === 'ar' && currency === 'EGP') return `${new Intl.NumberFormat('en-EG', rounded).format(amount)} جنيه`;
  return new Intl.NumberFormat('en-EG', { style: 'currency', currency, ...rounded }).format(amount);
}

/** A round sum, for totals. */
export const formatCurrency = (amount: Pounds, currency: CurrencyCode = 'EGP') => money(amount, currency, 0);

/** A price to the piaster: 4500.50 is EGP 4,500.50, not 4,501. */
export const formatPrice = (amount: Pounds) => money(amount, 'EGP', Number.isInteger(amount) ? 0 : 2);

export function formatNumber(value: Count): string {
  if (value >= 1_000_000) {
    return `${(value / 1_000_000).toFixed(1)}M`;
  }
  if (value >= 1_000) {
    return `${(value / 1_000).toFixed(1)}K`;
  }
  return value.toString();
}

// Empty/absent dates (optional API fields like expiryDate, lastCheckIn) reach
// these as '' or null. `new Date('')` is an Invalid Date, which toLocaleString
// renders as the literal "Invalid Date" in tables — show an em dash instead.
const EMPTY_DATE = '—';

/** The time of a day as the API writes it: "18:30". */
type ClockTime = string;

/** An ISO-8601 date or date-time string as emitted by the API. */
type IsoDateString = string;

function parseDate(dateStr: IsoDateString | null | undefined): Date | null {
  if (!dateStr) return null;
  const d = new Date(dateStr);
  return Number.isNaN(d.getTime()) ? null : d;
}

const DATE_OPTIONS: Intl.DateTimeFormatOptions = {
  year: 'numeric',
  month: 'short',
  day: 'numeric',
};

const DATE_TIME_OPTIONS: Intl.DateTimeFormatOptions = {
  ...DATE_OPTIONS,
  hour: '2-digit',
  minute: '2-digit',
};

/** A BCP 47 locale tag such as 'en-EG' or 'ar-EG'. */
type LocaleTag = Intl.LocalesArgument;

/** Arabic month names with the digits of the phone apps (1 2 3). */
const pageTag = (): LocaleTag => (pageLocale() === 'ar' ? 'ar-EG-u-nu-latn' : 'en-EG');

export function formatDate(dateStr: IsoDateString, locale: LocaleTag = pageTag()): string {
  return parseDate(dateStr)?.toLocaleDateString(locale, DATE_OPTIONS) ?? EMPTY_DATE;
}

export function formatDateTime(dateStr: IsoDateString, locale: LocaleTag = pageTag()): string {
  return parseDate(dateStr)?.toLocaleString(locale, DATE_TIME_OPTIONS) ?? EMPTY_DATE;
}

/** `YYYY-MM-DD` of the day on the user's own clock. `toISOString()` gives the UTC day: yesterday, in Egypt after midnight. */
export function toIsoDay(date: Date): string {
  const two = (n: Count) => String(n).padStart(2, '0');
  return `${date.getFullYear()}-${two(date.getMonth() + 1)}-${two(date.getDate())}`;
}

export function formatTime(timeStr: ClockTime): string {
  const [hours, minutes] = timeStr.split(':');
  const h = parseInt(hours ?? '0', 10);
  const m = minutes ?? '00';
  const [am, pm] = pageLocale() === 'ar' ? ['ص', 'م'] : ['AM', 'PM'];
  const period = h >= 12 ? pm : am;
  const displayHour = h % 12 || 12;
  return `${displayHour}:${m} ${period}`;
}

/** Digits typed on an Arabic (٠١٢) or Persian (۰۱۲) keyboard as 0 1 2, as the server keeps them. */
export const westernDigits = (text: string) => text.replace(/[٠-٩۰-۹]/g, (d) => String(d.charCodeAt(0) & 0xf));

/**
 * wa.me link for an Egyptian number: digits only, local 01x… becomes 201x…. Null without a usable number.
 */
export function whatsAppLink(phone: Phone | null | undefined, message?: Name): string | null {
  const digits = westernDigits(phone ?? '').replace(/\D/g, '').replace(/^00/, '');
  if (digits.length < 10) return null;
  const number = digits.startsWith('0') ? `2${digits}` : digits.length === 10 ? `20${digits}` : digits;
  return `https://wa.me/${number}${message ? `?text=${encodeURIComponent(message)}` : ''}`;
}

export function getInitials(name: Name): string {
  return name
    .split(' ')
    .map((n) => n[0])
    .filter(Boolean)
    .join('')
    .toUpperCase()
    .slice(0, 2);
}

const AGO = {
  en: { now: 'Just now', minutes: (n: Count) => `${n}m ago`, hours: (n: Count) => `${n}h ago`, days: (n: Count) => `${n}d ago` },
  ar: {
    now: 'دلوقتي',
    minutes: (n: Count) => `من ${arabicCount(n, ['دقيقة', 'دقيقتين', 'دقايق', 'دقيقة'])}`,
    hours: (n: Count) => `من ${arabicCount(n, ['ساعة', 'ساعتين', 'ساعات', 'ساعة'])}`,
    days: (n: Count) => `من ${arabicCount(n, ['يوم', 'يومين', 'أيام', 'يوم'])}`,
  },
};

/** The words of a thing in Arabic for one, for two, for 3 to 10, and from 11 on. */
export type ArabicForms = readonly [one: string, two: string, few: string, many: string];

/** حصة واحدة, حصتين, 3 حصص, 11 حصة. */
export function arabicCount(n: Count, [one, two, few, many]: ArabicForms): string {
  if (n === 1) return one;
  if (n === 2) return two;
  return `${n} ${n >= 3 && n <= 10 ? few : many}`;
}

export function getRelativeTime(dateStr: IsoDateString): string {
  const date = parseDate(dateStr);
  if (!date) return EMPTY_DATE;
  const ago = AGO[pageLocale()];
  const minutes = Math.floor((Date.now() - date.getTime()) / 60_000);
  if (minutes < 1) return ago.now;
  if (minutes < 60) return ago.minutes(minutes);
  if (minutes < 24 * 60) return ago.hours(Math.floor(minutes / 60));
  if (minutes < 7 * 24 * 60) return ago.days(Math.floor(minutes / (24 * 60)));
  return formatDate(dateStr);
}

export function generateId(): string {
  return crypto.randomUUID();
}

export function sleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

export const DAY_NAMES = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'] as const;