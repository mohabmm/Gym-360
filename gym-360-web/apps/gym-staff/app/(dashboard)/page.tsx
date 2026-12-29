'use client';

import type { ReactNode } from 'react';
import { useSession } from 'next-auth/react';
import { KpiCard, formatCurrency, isPathEnabled, FEATURE_FLAG_KEYS as K } from '@gym360/ui';
import { Users, DollarSign, DoorOpen, Dumbbell } from 'lucide-react';
import { useMembers } from '@/lib/hooks/useMembers';
import { useTrainers } from '@/lib/hooks/useTrainers';
import { useClasses } from '@/lib/hooks/useClasses';
import { useCheckIns } from '@/lib/hooks/useCheckIns';
import { useRevenue } from '@/lib/hooks/useRevenue';
import { usePayments } from '@/lib/hooks/useBilling';
import { useRunsTheGym } from '@/lib/hooks/query-helpers';
import { useTrainerRankings } from '@/lib/hooks/useGamification';
import { classesToday, greetingFor, memberGrowth, checkInStats, revenueStats } from '@/lib/dashboard-stats';
import { STAFF_ROUTE_FLAGS, useStaffFlags } from '@/lib/feature-flags';
import { useAttention } from '@/lib/hooks/useAttention';
import { useHomeText } from '@/lib/home-text';
import { RevenueTrendChart } from '@/components/RevenueTrendChart';
import { mayOpen } from '@/components/StaffNav';
import { PtMonthCard } from '@/components/dashboard/PtMonthCard';
import {
  TodaySchedule,
  QuickActions,
  TopClasses,
  NeedsAttention,
  CoachOfMonth,
  RecentActivity,
} from '@/components/dashboard/DashboardSections';

/** Grid that only renders the cells it is given, so hidden features leave no empty columns. */
function Row({ cells, cols }: { cells: (ReactNode | false)[]; cols: Record<number, string> }) {
  const shown = cells.filter(Boolean) as ReactNode[];
  if (shown.length === 0) return null;
  return <div className={`grid grid-cols-1 gap-6 ${cols[shown.length] ?? ''}`}>{shown}</div>;
}

const KPI_COLS: Record<number, string> = { 2: 'md:grid-cols-2', 3: 'md:grid-cols-3', 4: 'md:grid-cols-2 lg:grid-cols-4' };
const PAIR_COLS: Record<number, string> = { 2: 'lg:grid-cols-2' };

/** Who is signed in, from the session (with friendly fallbacks). */
function useStaffIdentity() {
  const { data: session } = useSession();
  const user = session?.user;
  return {
    userName: user?.name,
    gymName: user?.gymName ?? '',
    subRole: user?.staffSubRole ?? 'receptionist',
    canSeeOwnerDashboard: useRunsTheGym(),
  };
}

/** Dashboard data. Each query only runs when its feature is on for the gym. */
function useDashboardData(isEnabled: (key: string) => boolean) {
  const on = {
    finance: isEnabled(K.GYM_FINANCE),
    attendance: isEnabled(K.GYM_ATTENDANCE),
    classes: isEnabled(K.CLASSES),
    coachBoard: isEnabled(K.COACH_LEADERBOARD),
  };
  const { data: members = [] } = useMembers();
  const { data: trainers = [] } = useTrainers();
  const { data: classes = [] } = useClasses(on.classes);
  const { data: checkIns = [] } = useCheckIns(on.attendance, 1);
  const { data: monthlyRevenue = [] } = useRevenue(on.finance);
  const { data: recentPayments = [] } = usePayments(10, on.finance);
  const { data: trainerRankings = [] } = useTrainerRankings(on.coachBoard);
  return {
    on,
    members,
    trainers,
    classes,
    checkIns,
    trainerRankings,
    monthlyRevenue,
    recentPayments,
  };
}

type DashboardData = ReturnType<typeof useDashboardData>;

const countWithStatus = (people: { status: string }[], status: string) => people.filter((p) => p.status === status).length;

/** The figures on top: people always, the gym's income and its check-ins only where they may be seen. */
function KeyFigures({ data, income, now }: { data: DashboardData; income: boolean; now: Date }) {
  const t = useHomeText();
  const { on, members, trainers } = data;
  const revenue = revenueStats(data.monthlyRevenue);
  const checkIns = checkInStats(data.checkIns, now);
  return (
    <Row
      cols={KPI_COLS}
      cells={[
        <KpiCard key="m" value={countWithStatus(members, 'active').toString()} label={t.activeMembers} change={memberGrowth(members, now)} changeSuffix={t.newVsLastMonth} icon={<Users className="h-5 w-5" />} variant="success" />,
        income && <KpiCard key="r" value={formatCurrency(revenue.current)} label={t.monthlyRevenue} change={revenue.change} icon={<DollarSign className="h-5 w-5" />} variant="info" />,
        on.attendance && <KpiCard key="c" value={checkIns.today.toString()} label={t.checkInsToday} change={checkIns.change} changeSuffix={t.vsYesterday} icon={<DoorOpen className="h-5 w-5" />} variant="default" />,
        <KpiCard key="t" value={countWithStatus(trainers, 'active').toString()} label={t.activeTrainers} icon={<Dumbbell className="h-5 w-5" />} variant="default" />,
      ]}
    />
  );
}

/** The income of six months beside today's classes. */
function TodayAndIncome({ data: { on, classes, monthlyRevenue }, income, now }: { data: DashboardData; income: boolean; now: Date }) {
  const t = useHomeText();
  return (
    <Row
      cols={PAIR_COLS}
      cells={[
        income && <RevenueTrendChart key="rev" data={monthlyRevenue} subtitle={t.lastSixMonths} gradientId="colorRev" />,
        on.classes && <TodaySchedule key="sch" classes={classesToday(classes, now)} />,
      ]}
    />
  );
}

function BestOf({ data: { on, classes, trainerRankings } }: { data: DashboardData }) {
  return (
    <Row
      cols={PAIR_COLS}
      cells={[
        on.classes && <TopClasses key="top" classes={classes} />,
        on.coachBoard && <CoachOfMonth key="coach" top={trainerRankings[0]} />,
      ]}
    />
  );
}

export default function DashboardPage() {
  const t = useHomeText();
  const { userName, gymName, subRole, canSeeOwnerDashboard } = useStaffIdentity();
  const { isEnabled } = useStaffFlags();
  const data = useDashboardData(isEnabled);
  const attention = useAttention(isEnabled, data);
  const income = data.on.finance && canSeeOwnerDashboard;
  const training = canSeeOwnerDashboard && isEnabled(K.PT_OWNER_DASHBOARD);
  const now = new Date();

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold font-heading">{t.hello(greetingFor(now.getHours(), t), userName ?? t.someone)}</h1>
        <p className="text-muted-foreground mt-1">{t.today(gymName)}</p>
      </div>

      <KeyFigures data={data} income={income} now={now} />
      <NeedsAttention {...attention} />
      {training && <PtMonthCard />}
      <TodayAndIncome data={data} income={income} now={now} />
      <QuickActions isAllowed={(href) => mayOpen(subRole, href) && isPathEnabled(href, STAFF_ROUTE_FLAGS, isEnabled)} />
      <BestOf data={data} />
      {data.on.finance && <RecentActivity payments={data.recentPayments} />}
    </div>
  );
}
