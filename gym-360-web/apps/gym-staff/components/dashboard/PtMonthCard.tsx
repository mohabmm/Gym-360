'use client';

import Link from 'next/link';
import { LineChart } from 'lucide-react';
import { emptyRow, usePtDashboard } from '@/lib/hooks/usePt';
import { usePtText } from '@/lib/pt-text';

const DAYS = 30;

/** The owner's private-training month in one line; it leads to the page with all of it. */
export function PtMonthCard() {
  const t = usePtText();
  const { data } = usePtDashboard(DAYS);
  const { conversionRate, renewals, sessionsLogged } = data?.totals ?? emptyRow();
  return (
    <Link href="/pt/dashboard" className="flex items-center gap-4 rounded-xl border bg-card p-5 shadow-sm transition-all hover:border-primary/30 hover:shadow-md">
      <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-lg bg-primary/10 text-primary"><LineChart className="h-5 w-5" /></div>
      <div className="min-w-0">
        <div className="text-2xl font-bold font-heading">{Math.round(conversionRate)}%</div>
        <div className="text-sm font-medium">{t.conversion} · {t.period(DAYS)}</div>
        <div className="text-xs text-muted-foreground">{t.renewals}: {renewals} · {t.sessionsLogged}: {sessionsLogged}</div>
      </div>
    </Link>
  );
}
