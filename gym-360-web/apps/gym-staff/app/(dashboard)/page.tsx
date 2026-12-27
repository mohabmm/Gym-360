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
import { classesToday, greetingFor, memberGrowth, checkInStats, revenueStats, attentionItems } from '@/lib/dashboard-stats';
import { STAFF_ROUTE_FLAGS, useStaffFlags } from '@/lib/feature-flags';
import { RevenueTrendChart } from '@/components/RevenueTrendChart';
import { mayOpen } from '@/components/StaffNav';
import { PtDeskSection } from '@/components/dashboard/PtDeskSection';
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
const TRIO_COLS: Record<number, string> = { 2: 'lg:grid-cols-2', 3: 'lg:grid-cols-3' };

/** Who is signed in, from the session (with friendly fallbacks). */
function useStaffIdentity() {
  const { data: session } = useSession();
  const user = session?.user;
  return {
    userName: user?.name ?? 'there',
    gymName: user?.gymName ?? 'your gym',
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
  const { on, members, trainers } = data;
  const revenue = revenueStats(data.monthlyRevenue);
  const checkIns = checkInStats(data.checkIns, now);
  return (
    <Row
      cols={KPI_COLS}
      cells={[
        <KpiCard key="m" value={countWithStatus(members, 'active').toString()} label="Active Members" change={memberGrowth(members, now)} changeSuffix="new vs last month" icon={<Users className="h-5 w-5" />} variant="success" />,
        income && <KpiCard key="r" value={formatCurrency(revenue.current)} label="Monthly Revenue" change={revenue.change} icon={<DollarSign className="h-5 w-5" />} variant="info" />,
        on.attendance && <KpiCard key="c" value={checkIns.today.toString()} label="Today's Check-ins" change={checkIns.change} changeSuffix="vs yesterday" icon={<DoorOpen className="h-5 w-5" />} variant="default" />,
        <KpiCard key="t" value={countWithStatus(trainers, 'active').toString()} label="Active Trainers" icon={<Dumbbell className="h-5 w-5" />} variant="default" />,
      ]}
    />
  );
}

export default function DashboardPage() {
  const { userName, gymName, subRole, canSeeOwnerDashboard } = useStaffIdentity();
  const { isEnabled } = useStaffFlags();
  const data = useDashboardData(isEnabled);
  const { on, members, classes } = data;
  const income = on.finance && canSeeOwnerDashboard;
  const now = new Date();
  const pendingTrainers = countWithStatus(data.trainers, 'pending_approval');

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold font-heading">{greetingFor(now.getHours())}, {userName}!</h1>
        <p className="text-muted-foreground mt-1">Here is what is happening at {gymName} today.</p>
      </div>

      <KeyFigures data={data} income={income} now={now} />

      <PtDeskSection isEnabled={isEnabled} canSeeOwnerDashboard={canSeeOwnerDashboard} />

      <Row
        cols={PAIR_COLS}
        cells={[
          income && <RevenueTrendChart key="rev" data={data.monthlyRevenue} subtitle="Last 6 months (EGP)" gradientId="colorRev" />,
          on.classes && <TodaySchedule key="sch" classes={classesToday(classes, now)} />,
        ]}
      />

      <QuickActions isAllowed={(href) => mayOpen(subRole, href) && isPathEnabled(href, STAFF_ROUTE_FLAGS, isEnabled)} />

      <Row
        cols={TRIO_COLS}
        cells={[
          on.classes && <TopClasses key="top" classes={classes} />,
          <NeedsAttention key="att" items={attentionItems(pendingTrainers, members, isEnabled(K.GYM_MEMBERSHIPS))} />,
          on.coachBoard && <CoachOfMonth key="coach" top={data.trainerRankings[0]} />,
        ]}
      />

      {on.finance && <RecentActivity payments={data.recentPayments} />}
    </div>
  );
}
