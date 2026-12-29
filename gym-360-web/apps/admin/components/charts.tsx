import { ChartContainer, pageLocale } from '@gym360/ui';
import type { Count, Pounds, When } from '@gym360/ui/lib/said';
import { AreaChart, Area, BarChart, Bar, XAxis, YAxis, CartesianGrid, Tooltip } from 'recharts';
import { useAdminText } from '@/lib/admin-text';

// Charts are direct children of ChartContainer's ResponsiveContainer (it sizes
// its child by cloning it), so these are whole cards rather than bare charts.

const AXIS = { tick: { fontSize: 12 }, stroke: '#94A3B8' };
/** «2026-08-01», the month of a point, as people say it. Anything else is left as it came. */
export function monthOf(date: When): string {
  if (!/^\d{4}-\d{2}(-\d{2})?$/.test(date)) return date;
  const [year, month] = date.split('-').map(Number);
  return new Date(year, month - 1, 1).toLocaleDateString(pageLocale() === 'ar' ? 'ar-EG-u-nu-latn' : 'en-EG', { month: 'short', year: 'numeric' });
}

const GRID_STROKE = '#E2E8F0';

/** Formats an axis value in thousands, e.g. 12000 → "12K". */
export const thousands = (v: Pounds) => `${(v / 1000).toFixed(0)}K`;

/** The server sends a change of exactly 0 for "not measured yet": the card then shows no arrow instead of a proud +0%. */
export const measured = (change: Count) => change || undefined;

/** What a chart says while there is nothing to draw: an empty frame looks broken. */
function NothingYet({ title }: { title: string }) {
  const t = useAdminText();
  return (
    <div className="rounded-xl border bg-card p-6 shadow-sm">
      <h3 className="text-sm font-semibold">{title}</h3>
      <p className="py-16 text-center text-sm text-muted-foreground">{t.notMeasured}</p>
    </div>
  );
}

interface CardProps<T> {
  title: string;
  subtitle: string;
  data: T[];
}

interface AreaTrendCardProps<T> extends CardProps<T> {
  /** Unique per page: the SVG gradient is referenced by id. */
  gradientId: string;
  yTickFormatter?: (v: number) => string;
  valueFormatter?: (v: number) => string;
}

/** Green filled area chart of `value` over `date`. */
export function AreaTrendCard<T>({ title, subtitle, data, gradientId, yTickFormatter, valueFormatter }: AreaTrendCardProps<T>) {
  if (data.length === 0) return <NothingYet title={title} />;
  return (
    <ChartContainer title={title} subtitle={subtitle}>
      <AreaChart data={data}>
        <defs>
          <linearGradient id={gradientId} x1="0" y1="0" x2="0" y2="1">
            <stop offset="5%" stopColor="#10B981" stopOpacity={0.3} />
            <stop offset="95%" stopColor="#10B981" stopOpacity={0} />
          </linearGradient>
        </defs>
        <CartesianGrid strokeDasharray="3 3" stroke={GRID_STROKE} />
        <XAxis dataKey="date" {...AXIS} tickFormatter={monthOf} />
        <YAxis {...AXIS} tickFormatter={yTickFormatter} />
        {/* Recharts passes (value, name, …) — hand the formatter only the value. */}
        <Tooltip labelFormatter={monthOf} formatter={valueFormatter && ((value: number) => valueFormatter(value))} />
        <Area type="monotone" dataKey="value" stroke="#10B981" strokeWidth={2} fill={`url(#${gradientId})`} />
      </AreaChart>
    </ChartContainer>
  );
}

/** Vertical bar chart of `value` over `date`. */
export function BarTrendCard<T>({ title, subtitle, data, color }: CardProps<T> & { color: string }) {
  if (data.length === 0) return <NothingYet title={title} />;
  return (
    <ChartContainer title={title} subtitle={subtitle}>
      <BarChart data={data}>
        <CartesianGrid strokeDasharray="3 3" stroke={GRID_STROKE} />
        <XAxis dataKey="date" {...AXIS} tickFormatter={monthOf} />
        <YAxis {...AXIS} />
        <Tooltip labelFormatter={monthOf} />
        <Bar dataKey="value" fill={color} radius={[4, 4, 0, 0]} />
      </BarChart>
    </ChartContainer>
  );
}
