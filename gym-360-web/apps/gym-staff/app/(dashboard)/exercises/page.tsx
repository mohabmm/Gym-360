'use client';

import { useMemo, useState } from 'react';
import { PageHeader, DataTable, StatusBadge, FeatureGate, FEATURE_CODES } from '@gym360/ui';
import { type ColumnDef } from '@tanstack/react-table';
import { Filter, Plus, BookOpen } from 'lucide-react';
import { AddExerciseModal } from '@/components/exercises/AddExerciseModal';
import { MUSCLE_GROUPS, useExercises, type ExerciseRow } from '@/lib/hooks/useExercises';

const columns: ColumnDef<ExerciseRow, unknown>[] = [
  {
    accessorKey: 'name',
    header: 'Exercise',
    cell: ({ row }) => (
      <div>
        <p className="font-medium">{row.original.name}</p>
        <p className="text-xs text-muted-foreground">{row.original.nameAr}</p>
      </div>
    ),
  },
  { id: 'muscleGroup', header: 'Muscle Group', accessorFn: (e) => e.muscleGroups.join(', ') },
  { accessorKey: 'equipment', header: 'Equipment' },
  { accessorKey: 'category', header: 'Category' },
  {
    accessorKey: 'isCustom',
    header: 'Source',
    cell: ({ row }) => <StatusBadge variant={row.original.isCustom ? 'pro' : 'default'} label={row.original.isCustom ? 'Custom' : 'Global'} />,
  },
];

function LibrarySection({ exercises, isLoading }: { exercises: ExerciseRow[]; isLoading: boolean }) {
  const [muscle, setMuscle] = useState('all');
  const shown = useMemo(() => exercises.filter((e) => muscle === 'all' || e.muscleGroups.includes(muscle)), [exercises, muscle]);

  return (
    <div>
      <h2 className="text-lg font-semibold mb-4 flex items-center gap-2">
        <BookOpen className="h-5 w-5 text-primary" />
        Global Exercise Library
      </h2>
      <div className="flex items-center gap-3 mb-4">
        <Filter className="h-4 w-4 text-muted-foreground" />
        <select value={muscle} onChange={(e) => setMuscle(e.target.value)} className="h-9 rounded-lg border border-input bg-background px-3 text-sm">
          <option value="all">All Muscle Groups</option>
          {MUSCLE_GROUPS.map((g) => <option key={g} value={g}>{g}</option>)}
        </select>
      </div>
      <DataTable data={shown} columns={columns} searchPlaceholder="Search exercises..." searchColumn="name" isLoading={isLoading} />
    </div>
  );
}

function CustomSection({ exercises, onAdd }: { exercises: ExerciseRow[]; onAdd: () => void }) {
  return (
    <div>
      <div className="flex items-center justify-between mb-4">
        <h2 className="text-lg font-semibold">Custom Exercises</h2>
        <button onClick={onAdd} className="inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90">
          <Plus className="h-4 w-4" /> Add Custom Exercise
        </button>
      </div>
      {exercises.length === 0 ? (
        <div className="rounded-xl border bg-card p-6 shadow-sm text-center text-muted-foreground">
          No custom exercises yet. Create one to get started.
        </div>
      ) : (
        <DataTable data={exercises} columns={columns} searchPlaceholder="Search custom exercises..." searchColumn="name" />
      )}
    </div>
  );
}

export default function ExercisesPage() {
  const { data: exercises = [], isLoading, isLoadingError: isError } = useExercises();
  const [showAdd, setShowAdd] = useState(false);

  return (
    <div className="space-y-6">
      <PageHeader title="Exercises" description="Global exercise library and custom exercises" />
      {isError && <p className="text-sm text-destructive">Could not load the exercises. Refresh the page to try again.</p>}
      <LibrarySection exercises={exercises.filter((e) => !e.isCustom)} isLoading={isLoading} />
      <FeatureGate featureCode={FEATURE_CODES.CUSTOM_EXERCISE_LIBRARY} requiredPlan="Business">
        <CustomSection exercises={exercises.filter((e) => e.isCustom)} onAdd={() => setShowAdd(true)} />
      </FeatureGate>
      <AddExerciseModal open={showAdd} onClose={() => setShowAdd(false)} />
    </div>
  );
}
