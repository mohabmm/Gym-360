'use client';

import { useState, useMemo } from 'react';
import { useRouter, useSearchParams } from 'next/navigation';
import {
  PageHeader,
  DataTable,
  StatusBadge,
  DateRangePicker,
  formatCurrency,
} from '@gym360/ui';
import { type ColumnDef } from '@tanstack/react-table';
import { Plus, Filter } from 'lucide-react';
import { useGyms, useAdminUsers } from '@/lib/hooks';
import { AddGymModal } from '@/components/add-gym-modal';
import { LoadErrorBanner } from '@/components/plans/load-error-banner';
import { PlanBadge } from '@/components/plan-badge';
import { ChangesOnly } from '@/components/changes-only';
import type { GymListItem } from '@gym360/ui';
import { TableSkeleton } from '@gym360/ui';
import { useGymText, type GymText } from '@/lib/gyms-text';

const gymColumns = (t: GymText): ColumnDef<GymListItem, unknown>[] => [
  {
    accessorKey: 'name',
    header: t.name,
    cell: ({ row }) => (
      <div>
        <p className="font-medium">{row.original.name}</p>
        <p className="text-xs text-muted-foreground">{row.original.gymCode}</p>
      </div>
    ),
  },
  { accessorKey: 'city', header: t.city },
  { accessorKey: 'ownerName', header: t.owner },
  { accessorKey: 'planName', header: t.plan, cell: ({ row }) => <PlanBadge name={row.original.planName} /> },
  { accessorKey: 'activeMemberCount', header: t.members, cell: ({ row }) => <span className="font-medium">{row.original.activeMemberCount}</span> },
  { accessorKey: 'activeTrainerCount', header: t.trainers },
  { accessorKey: 'monthlyRevenue', header: t.planPrice, cell: ({ row }) => <span className="font-medium">{formatCurrency(row.original.monthlyRevenue)}</span> },
  { accessorKey: 'status', header: t.status, cell: ({ row }) => <StatusBadge variant={row.original.status} dot /> },
  { accessorKey: 'paymentStatus', header: t.payment, cell: ({ row }) => <StatusBadge variant={row.original.paymentStatus} /> },
];

const optionsFrom = (names: Record<string, string>) => Object.entries(names).map(([value, label]) => ({ value, label }));

type DateRange = { from: Date; to: Date };

// A select filter set to 'all' matches everything.
const matches = (filter: string, value: string) => filter === 'all' || value === filter;

function inDateRange(createdAt: string, range: DateRange | null) {
  if (!range) return true;
  const created = new Date(createdAt);
  return !(created < range.from || created > range.to);
}

const uniqueSorted = (values: string[]) => [...new Set(values.filter(Boolean))].sort();

function FilterSelect({ value, onChange, allLabel, options }: {
  value: string;
  onChange: (value: string) => void;
  allLabel: string;
  options: { value: string; label: string }[];
}) {
  return (
    <select
      value={value}
      onChange={(e) => onChange(e.target.value)}
      className="h-9 rounded-lg border border-input bg-background px-3 text-sm"
    >
      <option value="all">{allLabel}</option>
      {options.map((o) => (
        <option key={o.value} value={o.value}>{o.label}</option>
      ))}
    </select>
  );
}

interface GymFilters {
  status: string;
  city: string;
  plan: string;
  payment: string;
  dateRange: DateRange | null;
}

function matchesGymFilters(gym: GymListItem, filters: GymFilters): boolean {
  const picked = [[filters.status, gym.status], [filters.city, gym.city], [filters.plan, gym.planName], [filters.payment, gym.paymentStatus]];
  return picked.every(([filter, value]) => matches(filter, value)) && inDateRange(gym.createdAt, filters.dateRange);
}

interface GymFilterBarProps {
  filters: GymFilters;
  onChange: (patch: Partial<GymFilters>) => void;
  gyms: GymListItem[];
}

function GymFilterBar({ filters, onChange, gyms }: GymFilterBarProps) {
  const t = useGymText();
  const optionsOf = (pick: (gym: GymListItem) => string) => uniqueSorted(gyms.map(pick)).map((value) => ({ value, label: value }));
  return (
    <div className="flex items-center gap-3 flex-wrap">
      <Filter className="h-4 w-4 text-muted-foreground" />
      <FilterSelect value={filters.status} onChange={(status) => onChange({ status })} allLabel={t.allStatuses} options={optionsFrom(t.statuses)} />
      <FilterSelect value={filters.city} onChange={(city) => onChange({ city })} allLabel={t.allCities} options={optionsOf((g) => g.city)} />
      <FilterSelect value={filters.plan} onChange={(plan) => onChange({ plan })} allLabel={t.allPlans} options={optionsOf((g) => g.planName)} />
      <FilterSelect value={filters.payment} onChange={(payment) => onChange({ payment })} allLabel={t.allPayments} options={optionsFrom(t.payments)} />
      <DateRangePicker
        value={filters.dateRange ?? undefined}
        onChange={(dateRange) => onChange({ dateRange })}
        className="ms-auto"
      />
      {filters.dateRange && (
        <button
          onClick={() => onChange({ dateRange: null })}
          className="text-xs text-muted-foreground hover:text-foreground underline"
        >
          {t.clearDate}
        </button>
      )}
    </div>
  );
}

function GymsTableArea({ isError, isLoading, gyms, onRowClick }: {
  isError: boolean;
  isLoading: boolean;
  gyms: GymListItem[];
  onRowClick: (gym: GymListItem) => void;
}) {
  const t = useGymText();
  if (isError) return <LoadErrorBanner message={t.listFailed} />;
  if (isLoading) return <TableSkeleton rows={8} columns={9} />;
  return (
    <DataTable
      data={gyms}
      columns={gymColumns(t)}
      searchPlaceholder={t.search}
      searchColumn="name"
      enableExport
      onRowClick={onRowClick}
    />
  );
}

export default function GymsPage() {
  const t = useGymText();
  const router = useRouter();
  // The dashboard's payment warning opens this page on the gyms it speaks of.
  const paymentAsked = useSearchParams().get('paymentStatus') ?? 'all';
  const [filters, setFilters] = useState<GymFilters>({ status: 'all', city: 'all', plan: 'all', payment: paymentAsked, dateRange: null });
  const [showAddModal, setShowAddModal] = useState(false);

  const { data: gymsData, isLoading, isError } = useGyms();
  const { data: usersData, isError: usersError } = useAdminUsers();
  const allGyms = gymsData?.data ?? [];

  const owners = useMemo(
    () => (usersData?.data ?? []).filter((u) => u.role === 'owner' || u.role === 'gym_owner'),
    [usersData],
  );

  const filteredGyms = useMemo(() => allGyms.filter((gym) => matchesGymFilters(gym, filters)), [allGyms, filters]);

  return (
    <div className="space-y-6">
      <PageHeader
        title={t.title}
        description={gymsData ? t.count(allGyms.length) : undefined}
        actions={
          <ChangesOnly>
            <button
              onClick={() => setShowAddModal(true)}
              className="inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90"
            >
              <Plus className="h-4 w-4" />
              {t.add}
            </button>
          </ChangesOnly>
        }
      />

      <GymFilterBar filters={filters} onChange={(patch) => setFilters((before) => ({ ...before, ...patch }))} gyms={allGyms} />

      <GymsTableArea
        isError={isError}
        isLoading={isLoading}
        gyms={filteredGyms}
        onRowClick={(gym) => router.push(`/gyms/${gym.id}`)}
      />

      <AddGymModal open={showAddModal} owners={owners} ownersNotLoaded={usersError} onClose={() => setShowAddModal(false)} />
    </div>
  );
}
