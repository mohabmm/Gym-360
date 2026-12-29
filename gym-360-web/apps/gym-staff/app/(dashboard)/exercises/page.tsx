'use client';

import { useMemo, useState } from 'react';
import { PageHeader, DataTable, StatusBadge, FeatureGate, FEATURE_CODES } from '@gym360/ui';
import { type ColumnDef } from '@tanstack/react-table';
import { Filter, Plus, BookOpen } from 'lucide-react';
import { AddExerciseModal } from '@/components/exercises/AddExerciseModal';
import { MUSCLE_GROUPS, useExercises, type ExerciseRow } from '@/lib/hooks/useExercises';
import { type ExerciseText, useExerciseText } from '@/lib/exercises-text';

const columnsIn = (t: ExerciseText): ColumnDef<ExerciseRow, unknown>[] => [
  {
    accessorKey: 'name',
    header: t.exercise,
    cell: ({ row }) => (
      <div>
        <p className="font-medium">{row.original.name}</p>
        <p className="text-xs text-muted-foreground">{row.original.nameAr}</p>
      </div>
    ),
  },
  { id: 'muscleGroup', header: t.muscle, accessorFn: (e) => e.muscleGroups.map(t.called).join(' · ') },
  { accessorKey: 'equipment', header: t.equipment, cell: ({ row }) => t.called(row.original.equipment) },
  { accessorKey: 'category', header: t.category, cell: ({ row }) => t.called(row.original.category) },
  {
    accessorKey: 'isCustom',
    header: t.source,
    cell: ({ row }) => <StatusBadge variant={row.original.isCustom ? 'pro' : 'default'} label={row.original.isCustom ? t.custom : t.global} />,
  },
];

function LibrarySection({ exercises, isLoading }: { exercises: ExerciseRow[]; isLoading: boolean }) {
  const t = useExerciseText();
  const [muscle, setMuscle] = useState('all');
  const shown = useMemo(() => exercises.filter((e) => muscle === 'all' || e.muscleGroups.includes(muscle)), [exercises, muscle]);

  return (
    <div>
      <h2 className="text-lg font-semibold mb-4 flex items-center gap-2">
        <BookOpen className="h-5 w-5 text-primary" />
        {t.library}
      </h2>
      <div className="flex items-center gap-3 mb-4">
        <Filter className="h-4 w-4 text-muted-foreground" />
        <select value={muscle} onChange={(e) => setMuscle(e.target.value)} className="h-9 rounded-lg border border-input bg-background px-3 text-sm">
          <option value="all">{t.allMuscles}</option>
          {MUSCLE_GROUPS.map((g) => <option key={g} value={g}>{t.called(g)}</option>)}
        </select>
      </div>
      <DataTable data={shown} columns={columnsIn(t)} searchPlaceholder={t.search} searchColumn="name" isLoading={isLoading} />
    </div>
  );
}

function CustomSection({ exercises, onAdd }: { exercises: ExerciseRow[]; onAdd: () => void }) {
  const t = useExerciseText();
  return (
    <div>
      <div className="flex items-center justify-between mb-4">
        <h2 className="text-lg font-semibold">{t.own}</h2>
        <button onClick={onAdd} className="inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90">
          <Plus className="h-4 w-4" /> {t.addOwn}
        </button>
      </div>
      {exercises.length === 0 ? (
        <div className="rounded-xl border bg-card p-6 shadow-sm text-center text-muted-foreground">
          {t.noOwn}
        </div>
      ) : (
        <DataTable data={exercises} columns={columnsIn(t)} searchPlaceholder={t.searchOwn} searchColumn="name" />
      )}
    </div>
  );
}

export default function ExercisesPage() {
  const t = useExerciseText();
  const { data: exercises = [], isLoading, isLoadingError: isError } = useExercises();
  const [showAdd, setShowAdd] = useState(false);

  return (
    <div className="space-y-6">
      <PageHeader title={t.title} description={t.description} />
      {isError && <p className="text-sm text-destructive">{t.loadFailed}</p>}
      <LibrarySection exercises={exercises.filter((e) => !e.isCustom)} isLoading={isLoading} />
      <FeatureGate featureCode={FEATURE_CODES.CUSTOM_EXERCISE_LIBRARY} requiredPlan="Business" name={t.own}>
        <CustomSection exercises={exercises.filter((e) => e.isCustom)} onAdd={() => setShowAdd(true)} />
      </FeatureGate>
      <AddExerciseModal open={showAdd} onClose={() => setShowAdd(false)} />
    </div>
  );
}
