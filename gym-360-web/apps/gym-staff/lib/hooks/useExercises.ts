import { useQuery } from '@tanstack/react-query';
import { TRAINING } from '@gym360/ui';
import apiClient from '@/lib/api-client';
import { postData, useGymId, useGymMutation } from './query-helpers';

/** The names the server knows; anything else is refused. */
export const MUSCLE_GROUPS = ['Chest', 'Back', 'Shoulders', 'Biceps', 'Triceps', 'Legs', 'Glutes', 'Core', 'Cardio', 'FullBody'] as const;
export const EQUIPMENT = ['Barbell', 'Dumbbell', 'Machine', 'Cable', 'Bodyweight', 'Kettlebell', 'Band', 'Other', 'None'] as const;
export const CATEGORIES = ['Strength', 'Cardio', 'Flexibility', 'Plyometric'] as const;

export interface ExerciseRow {
  id: string;
  name: string;
  nameAr: string;
  muscleGroups: string[];
  equipment: string;
  category: string;
  /** Added by this gym, not from the shared library. */
  isCustom: boolean;
}

export interface NewExercise {
  name: string;
  nameAr: string;
  muscleGroup: string;
  equipment: string;
  category: string;
}

type ExerciseDto = Omit<ExerciseRow, 'nameAr' | 'isCustom'> & { nameAr: string | null; scope: string };

const toRow = ({ id, name, nameAr, muscleGroups, equipment, category, scope }: ExerciseDto): ExerciseRow => ({
  id, name, nameAr: nameAr ?? '', muscleGroups, equipment, category, isCustom: scope === 'GymSpecific',
});

const exercisesKey = (gymId: string | undefined) => ['exercises', gymId];

/** The shared library and the gym's own exercises, in one list. */
export function useExercises() {
  const gymId = useGymId();
  return useQuery<ExerciseRow[]>({
    queryKey: exercisesKey(gymId),
    enabled: !!gymId,
    queryFn: async () => {
      const res = await apiClient.get(TRAINING.EXERCISES, { params: { gymId, page: 1, pageSize: 1000 } });
      return (res.data.data?.items ?? []).map(toRow);
    },
  });
}

export function useAddExercise() {
  return useGymMutation(
    ({ name, nameAr, muscleGroup, equipment, category }: NewExercise, { gymId, userId }) =>
      postData(TRAINING.EXERCISES, {
        name: name.trim(),
        nameAr: nameAr.trim() || null,
        muscleGroups: [muscleGroup],
        equipment,
        category,
        scope: 'GymSpecific',
        gymId,
        createdBy: userId,
      }),
    ({ gymId }) => exercisesKey(gymId),
  );
}
