'use client';

import { PieChart, Pie, Cell, Tooltip, ResponsiveContainer } from 'recharts';
import { cn } from '@gym360/ui';
import type { PlanDistribution } from '@gym360/ui';
import { planNameIn, useAdminText, type AdminText } from '@/lib/admin-text';

/**
 * Plan Distribution donut.
 *
 * The platform analytics `planDistribution` returns EVERY subscription plan —
 * including zero-count rows and stale QA/test plans. Plotting all of them made
 * the chart flaky:
 *   - zero-count slices piled overlapping "0%" labels at the pie centre
 *   - a single 100% slice rendered as a glitchy broken "C" ring (arc seam)
 *   - a local 4-colour palette fought the BE-provided per-plan `color`
 *
 * This component is the single source of truth for both the dashboard and the
 * analytics page: filter to plans with data, honour the BE `color`, kill the
 * seam (`stroke="none"`) and the entrance flicker (`isAnimationActive=false`),
 * and read plan names off a calm side legend instead of cramped inline labels.
 */

const FALLBACK = ['#3B82F6', '#8B5CF6', '#F59E0B', '#10B981', '#EF4444', '#6B7280'];
const isHex = (c?: string): c is string => !!c && /^#([0-9a-f]{3}|[0-9a-f]{6})$/i.test(c);

interface Slice {
  name: string;
  count: number;
  color: string;
  /** Of the gyms shown here, not of all the plans that no gym has. */
  percent: number;
}

/** Only plans that actually have a gym: no empty ones, no old test plans. */
export function slicesOf(plans: PlanDistribution[], t: AdminText): Slice[] {
  const used = plans.filter((p) => p.count > 0);
  const total = used.reduce((sum, p) => sum + p.count, 0);
  return used.map(({ plan, count, color }, i) => ({
    name: planNameIn(plan, t),
    count,
    color: isHex(color) ? color : FALLBACK[i % FALLBACK.length],
    percent: Math.round((count / total) * 100),
  }));
}

function Donut({ slices, size }: { slices: Slice[]; size: number }) {
  const t = useAdminText();
  return (
    <div dir="ltr" style={{ width: size, height: size }} className="shrink-0">
      <ResponsiveContainer width="100%" height="100%">
        <PieChart>
          <Pie
            data={slices}
            cx="50%"
            cy="50%"
            outerRadius={Math.round(size * 0.4)}
            innerRadius={Math.round(size * 0.24)}
            dataKey="count"
            nameKey="name"
            stroke="none"
            isAnimationActive={false}
            paddingAngle={slices.length > 1 ? 2 : 0}
          >
            {slices.map(({ name, color }) => <Cell key={name} fill={color} />)}
          </Pie>
          <Tooltip formatter={(value: number, name: string) => [t.gyms(value), name]} />
        </PieChart>
      </ResponsiveContainer>
    </div>
  );
}

/** The names under the ring where the card is narrow, beside it where they fit: never out of the card. */
function Legend({ slices }: { slices: Slice[] }) {
  return (
    <ul className="min-w-0 flex-[1_1_10rem] space-y-2 text-sm">
      {slices.map(({ name, count, color, percent }) => (
        <li key={name} className="flex items-center gap-2">
          <span className="h-2.5 w-2.5 shrink-0 rounded-full" style={{ backgroundColor: color }} />
          <span className="min-w-0 flex-1 truncate font-medium" title={name}>{name}</span>
          <span className="tabular-nums text-muted-foreground">{count}</span>
          <span className="w-10 text-end font-semibold tabular-nums">{percent}%</span>
        </li>
      ))}
    </ul>
  );
}

export function PlanDistributionChart({ data = [], height = 220, className }: { data?: PlanDistribution[]; height?: number; className?: string }) {
  const t = useAdminText();
  const slices = slicesOf(data, t);
  return (
    <div className={cn('rounded-xl border bg-card p-6 shadow-sm', className)}>
      <h3 className="text-sm font-semibold mb-4">{t.planShare}</h3>
      {slices.length === 0 ? (
        <div className="flex items-center justify-center text-sm text-muted-foreground" style={{ height }}>{t.noPlanData}</div>
      ) : (
        <div className="flex flex-wrap items-center justify-center gap-6" style={{ minHeight: height }}>
          <Donut slices={slices} size={height} />
          <Legend slices={slices} />
        </div>
      )}
    </div>
  );
}
