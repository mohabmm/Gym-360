import { ChartContainer, formatCurrency } from '@gym360/ui';
import {
  AreaChart,
  Area,
  BarChart,
  Bar,
  XAxis,
  YAxis,
  CartesianGrid,
  Tooltip,
  PieChart,
  Pie,
  Cell,
} from 'recharts';
import { METHOD_COLORS, wordFor, type MonthBucket, type NameValue } from '@/lib/gym-revenue';
import { useGymText, type GymText } from '@/lib/gyms-text';

const thousands = (v: number) => `${(v / 1000).toFixed(0)}k`;
const currencyTooltip = (v: number) => formatCurrency(v);

export function RevenueTrendChart({ trend, totalRevenue }: { trend: MonthBucket[]; totalRevenue: number }) {
  const t = useGymText();
  return (
    <ChartContainer
      title={t.trend}
      subtitle={totalRevenue > 0 ? t.trendHint : t.trendEmpty}
    >
      <AreaChart data={trend}>
        <defs>
          <linearGradient id="revGrad" x1="0" y1="0" x2="0" y2="1">
            <stop offset="5%" stopColor="#10B981" stopOpacity={0.4} />
            <stop offset="95%" stopColor="#10B981" stopOpacity={0} />
          </linearGradient>
        </defs>
        <CartesianGrid strokeDasharray="3 3" stroke="rgba(148,163,184,0.2)" />
        <XAxis dataKey="label" tick={{ fontSize: 11 }} />
        <YAxis tick={{ fontSize: 11 }} tickFormatter={thousands} />
        <Tooltip formatter={currencyTooltip} contentStyle={{ borderRadius: 8, fontSize: 12 }} />
        <Area type="monotone" dataKey="revenue" name={t.revenue} stroke="#10B981" strokeWidth={2} fill="url(#revGrad)" />
      </AreaChart>
    </ChartContainer>
  );
}

function methodColor(name: string, hasData: boolean) {
  return hasData ? METHOD_COLORS[name] ?? '#94A3B8' : '#CBD5E1';
}

export function RevenueByMethodChart({ byMethod }: { byMethod: NameValue[] }) {
  const t = useGymText();
  const hasData = byMethod.length > 0;
  const data = hasData ? byMethod : [{ name: '', value: 1 }];
  return (
    <ChartContainer title={t.byMethod} subtitle={t.byMethodHint} height={300}>
      <PieChart>
        <Pie
          data={data}
          dataKey="value"
          nameKey="name"
          cx="50%"
          cy="50%"
          outerRadius={90}
          label={(entry) => (hasData ? wordFor(t.methods, entry.name) : t.noData)}
        >
          {data.map((entry) => (
            <Cell key={entry.name} fill={methodColor(entry.name, hasData)} />
          ))}
        </Pie>
        <Tooltip formatter={(value: number, name: string) => [currencyTooltip(value), wordFor(t.methods, name)]} />
      </PieChart>
    </ChartContainer>
  );
}

export function RevenueByPurposeChart({ byPurpose }: { byPurpose: NameValue[] }) {
  const t = useGymText();
  return (
    <ChartContainer title={t.byPurpose} subtitle={t.byPurposeHint} height={260}>
      <BarChart data={byPurpose} layout="vertical" margin={{ left: 60 }}>
        <CartesianGrid strokeDasharray="3 3" stroke="rgba(148,163,184,0.2)" />
        <XAxis type="number" tick={{ fontSize: 11 }} tickFormatter={thousands} />
        <YAxis
          dataKey="name"
          type="category"
          tick={{ fontSize: 11 }}
          tickFormatter={(v: string) => wordFor(t.purposes, v)}
          width={120}
        />
        <Tooltip formatter={currencyTooltip} />
        <Bar dataKey="value" name={t.revenue} fill="#8B5CF6" radius={[0, 4, 4, 0]} />
      </BarChart>
    </ChartContainer>
  );
}
