import { type ClassValue, clsx } from 'clsx';
import { twMerge } from 'tailwind-merge';

export function cn(...inputs: ClassValue[]): string {
  return twMerge(clsx(inputs));
}

/** An ISO 4217 currency code such as 'EGP'. */
type CurrencyCode = string;

export function formatCurrency(amount: number, currency: CurrencyCode = 'EGP'): string {
  return new Intl.NumberFormat('en-EG', {
    style: 'currency',
    currency,
    minimumFractionDigits: 0,
    maximumFractionDigits: 0,
  }).format(amount);
}

export function formatNumber(value: number): string {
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

export function formatDate(dateStr: IsoDateString, locale: LocaleTag = 'en-EG'): string {
  return parseDate(dateStr)?.toLocaleDateString(locale, DATE_OPTIONS) ?? EMPTY_DATE;
}

export function formatDateTime(dateStr: IsoDateString, locale: LocaleTag = 'en-EG'): string {
  return parseDate(dateStr)?.toLocaleString(locale, DATE_TIME_OPTIONS) ?? EMPTY_DATE;
}

/** `YYYY-MM-DD` of the day on the user's own clock. `toISOString()` gives the UTC day: yesterday, in Egypt after midnight. */
export function toIsoDay(date: Date): string {
  const two = (n: number) => String(n).padStart(2, '0');
  return `${date.getFullYear()}-${two(date.getMonth() + 1)}-${two(date.getDate())}`;
}

export function formatTime(timeStr: string): string {
  const [hours, minutes] = timeStr.split(':');
  const h = parseInt(hours ?? '0', 10);
  const m = minutes ?? '00';
  const period = h >= 12 ? 'PM' : 'AM';
  const displayHour = h % 12 || 12;
  return `${displayHour}:${m} ${period}`;
}

export function getInitials(name: string): string {
  return name
    .split(' ')
    .map((n) => n[0])
    .filter(Boolean)
    .join('')
    .toUpperCase()
    .slice(0, 2);
}

export function truncate(str: string, length: number): string {
  if (str.length <= length) return str;
  return `${str.slice(0, length)}...`;
}

export function getRelativeTime(dateStr: IsoDateString): string {
  const date = parseDate(dateStr);
  if (!date) return EMPTY_DATE;
  const now = new Date();
  const diffMs = now.getTime() - date.getTime();
  const diffMins = Math.floor(diffMs / 60000);
  const diffHours = Math.floor(diffMs / 3600000);
  const diffDays = Math.floor(diffMs / 86400000);

  if (diffMins < 1) return 'Just now';
  if (diffMins < 60) return `${diffMins}m ago`;
  if (diffHours < 24) return `${diffHours}h ago`;
  if (diffDays < 7) return `${diffDays}d ago`;
  return formatDate(dateStr);
}

export function generateId(): string {
  return crypto.randomUUID();
}

export function sleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

export const DAY_NAMES = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'] as const;
export const DAY_NAMES_AR = ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'] as const;
