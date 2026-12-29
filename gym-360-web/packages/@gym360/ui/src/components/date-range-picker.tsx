'use client';

import { useState } from 'react';
import { uiText } from '../lib/ui-text';
import { cn, formatDate } from '../lib/utils';
import { Calendar, ChevronDown } from 'lucide-react';
import { subDays, subMonths, startOfMonth, endOfMonth } from 'date-fns';

interface DateRange {
  from: Date;
  to: Date;
}

interface DateRangePickerProps {
  value?: DateRange;
  onChange: (range: DateRange) => void;
  className?: string;
}

/** In the order of the words in ui-text. */
const PRESETS: (() => DateRange)[] = [
  () => ({ from: subDays(new Date(), 7), to: new Date() }),
  () => ({ from: subDays(new Date(), 30), to: new Date() }),
  () => ({ from: subDays(new Date(), 90), to: new Date() }),
  () => ({ from: startOfMonth(new Date()), to: new Date() }),
  () => ({
    from: startOfMonth(subMonths(new Date(), 1)),
    to: endOfMonth(subMonths(new Date(), 1)),
  }),
  () => ({ from: subMonths(new Date(), 6), to: new Date() }),
  () => ({ from: subMonths(new Date(), 12), to: new Date() }),
];

export function DateRangePicker({ value, onChange, className }: DateRangePickerProps) {
  const [isOpen, setIsOpen] = useState(false);
  const t = uiText.use();
  const displayValue = value ? `${formatDate(value.from.toISOString())} - ${formatDate(value.to.toISOString())}` : t.pickDates;

  return (
    <div className={cn('relative', className)}>
      <button
        onClick={() => setIsOpen(!isOpen)}
        className="flex items-center gap-2 h-9 rounded-lg border border-input bg-background px-3 text-sm shadow-sm hover:bg-accent transition-colors"
      >
        <Calendar className="h-4 w-4 text-muted-foreground" />
        <span className="text-sm">{displayValue}</span>
        <ChevronDown className="h-3.5 w-3.5 text-muted-foreground" />
      </button>

      {isOpen && (
        <>
          <div className="fixed inset-0 z-40" onClick={() => setIsOpen(false)} />
          <div className="absolute end-0 top-full mt-1 z-50 rounded-xl border bg-card shadow-lg p-3 w-56">
            <div className="space-y-1">
              {PRESETS.map((range, i) => (
                <button
                  key={t.ranges[i]}
                  onClick={() => {
                    onChange(range());
                    setIsOpen(false);
                  }}
                  className="w-full text-start rounded-lg px-3 py-2 text-sm hover:bg-muted transition-colors"
                >
                  {t.ranges[i]}
                </button>
              ))}
            </div>
          </div>
        </>
      )}
    </div>
  );
}
