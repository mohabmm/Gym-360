'use client';

import { uiText } from '../lib/ui-text';
import type { DaySchedule } from '../lib/operating-hours';

interface WeekHoursProps {
  week: DaySchedule[];
  onChange: (week: DaySchedule[]) => void;
}

const TIME_CLASS = 'col-span-6 sm:col-span-3 w-full min-w-0 rounded-md border bg-background px-2 py-1 text-xs disabled:bg-muted';

/** A gym's week, one row a day: open all day, closed, or from one time to another. */
export function WeekHours({ week, onChange }: WeekHoursProps) {
  const t = uiText.use();
  const change = (day: DaySchedule['day'], patch: Partial<DaySchedule>) =>
    onChange(week.map((row) => (row.day === day ? { ...row, ...patch } : row)));

  return (
    <div className="space-y-2">
      {week.map((row) => (
        <div key={row.day} role="group" aria-label={t.days[row.day]} className="grid grid-cols-12 items-center gap-x-2 gap-y-3 rounded-lg border px-3 py-2 text-sm">
          <div className="col-span-4 sm:col-span-2 font-medium">{t.days[row.day]}</div>
          <label className="col-span-4 sm:col-span-2 flex items-center gap-2 text-xs">
            <input type="checkbox" checked={row.is24Hour} onChange={(e) => change(row.day, { is24Hour: e.target.checked, isClosed: false })} />
            {t.allDay}
          </label>
          <label className="col-span-4 sm:col-span-2 flex items-center gap-2 text-xs">
            <input type="checkbox" checked={row.isClosed} onChange={(e) => change(row.day, { isClosed: e.target.checked, is24Hour: false })} />
            {t.dayClosed}
          </label>
          {(['openTime', 'closeTime'] as const).map((time) => (
            <input
              key={time}
              type="time"
              aria-label={(time === 'openTime' ? t.opens : t.closes)(t.days[row.day])}
              value={row[time]}
              disabled={row.is24Hour || row.isClosed}
              onChange={(e) => change(row.day, { [time]: e.target.value })}
              className={TIME_CLASS}
            />
          ))}
        </div>
      ))}
    </div>
  );
}
