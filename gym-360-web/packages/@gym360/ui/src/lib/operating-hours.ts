import { DAY_NAMES } from './utils';

/** One weekday on the opening-hours form. */
export type DaySchedule = {
  day: (typeof DAY_NAMES)[number];
  openTime: string;
  closeTime: string;
  is24Hour: boolean;
  isClosed: boolean;
};

/** One weekday as the API sends and takes it. */
export type OperatingHourDto = { dayOfWeek: string; openTime: string; closeTime: string; isClosed: boolean };

const defaultDay = (day: DaySchedule['day']): DaySchedule => ({
  day,
  openTime: '06:00',
  closeTime: '23:00',
  is24Hour: false,
  isClosed: false,
});

export const DEFAULT_HOURS: DaySchedule[] = DAY_NAMES.map(defaultDay);

function isAllDay(open: string, close: string) {
  return open === '00:00' && (close === '23:59' || close === '00:00');
}

function toDaySchedule(day: DaySchedule['day'], found: OperatingHourDto | undefined): DaySchedule {
  if (!found) return defaultDay(day);
  const open = (found.openTime || '06:00').slice(0, 5);
  const close = (found.closeTime || '23:00').slice(0, 5);
  return { day, openTime: open, closeTime: close, is24Hour: isAllDay(open, close), isClosed: found.isClosed };
}

/** Maps BE operating hours onto the fixed week; `null` when the gym has none saved. */
export function mapOperatingHours(data: OperatingHourDto[] | undefined | null): DaySchedule[] | null {
  const rows = data ?? [];
  if (!rows.length) return null;
  const map = new Map(rows.map((h) => [h.dayOfWeek, h]));
  return DAY_NAMES.map((day) => toDaySchedule(day, map.get(day)));
}

/** The week as the API takes it: an all-day day runs from 00:00 to 23:59. */
export const toOperatingHours = (week: DaySchedule[]): OperatingHourDto[] =>
  week.map(({ day, openTime, closeTime, is24Hour, isClosed }) => ({
    dayOfWeek: day,
    openTime: is24Hour ? '00:00' : openTime,
    closeTime: is24Hour ? '23:59' : closeTime,
    isClosed,
  }));
