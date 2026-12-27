const HOUR = 3_600_000;
const DAY = 24 * HOUR;

/** The date on the gym's wall, as "2026-12-27". */
const cairoDate = (time: number) => new Date(time).toLocaleDateString('en-CA', { timeZone: 'Africa/Cairo' });

/**
 * When the gym's day began: midnight in Cairo, today or `daysAgo` days back. Does not depend on the
 * computer's own clock zone. Cairo is 3 hours ahead of UTC in summer and 2 in winter; on the night
 * the clock goes forward the day begins at 1:00, which is also 2 hours before UTC midnight.
 */
export function startOfGymDay(now: Date, daysAgo = 0): Date {
  const utcMidnight = Date.parse(`${cairoDate(now.getTime())}T00:00:00Z`) - daysAgo * DAY;
  const summer = utcMidnight - 3 * HOUR;
  const isSummer = cairoDate(summer) === new Date(utcMidnight).toISOString().slice(0, 10);
  return new Date(isSummer ? summer : utcMidnight - 2 * HOUR);
}
