'use client';

import { useMemo, useState } from 'react';
import { toast } from 'sonner';
import { PageHeader, ConfirmModal } from '@gym360/ui';
import { Plus } from 'lucide-react';
import { ClassDay } from '@/components/classes/ClassDay';
import { ClassWindow, type ClassDraft } from '@/components/classes/ClassWindow';
import { useClasses, useCreateClass, useUpdateClass, useDeleteClass } from '@/lib/hooks/useClasses';
import { useTrainers } from '@/lib/hooks/useTrainers';
import { apiErrorMessage } from '@/lib/api-error';
import type { GymClass } from '@gym360/ui';
import { classCoach, groupByDay } from '@/lib/class-form';
import { useGymName } from '@/lib/hooks/query-helpers';

const BLANK: ClassDraft = {
  name: '',
  trainerId: '',
  capacity: 20,
  dayOfWeek: 0,
  startTime: '18:00',
  endTime: '19:00',
  isRecurring: true,
};

const draftOf = ({ id, name, description, trainerId, capacity, dayOfWeek, startTime, endTime, isRecurring }: GymClass): ClassDraft =>
  ({ id, name, description, trainerId, capacity, dayOfWeek, startTime, endTime, isRecurring });

/** The window that creates or edits a class: what is typed in it, and saving it. */
function useClassWindow() {
  const { data: trainers = [] } = useTrainers();
  const createClass = useCreateClass();
  const updateClass = useUpdateClass();
  const [open, setOpen] = useState(false);
  const [typed, setTyped] = useState(BLANK);
  const draft = { ...typed, trainerId: classCoach(typed.trainerId, trainers) };

  const openWith = (start: ClassDraft) => {
    setTyped(start);
    setOpen(true);
  };

  const onSave = () => {
    const { id, ...payload } = draft;
    const answers = {
      onSuccess: () => {
        toast.success(id ? 'Class updated.' : 'Class created.');
        setOpen(false);
      },
      onError: (err: unknown) => {
        toast.error(apiErrorMessage(err, 'Failed to save class.'));
      },
    };
    if (id) updateClass.mutate({ id, ...payload }, answers);
    else createClass.mutate(payload, answers);
  };

  return {
    openWith,
    shown: {
      open, draft, trainers, onSave,
      saving: createClass.isPending || updateClass.isPending,
      onChange: (change: Partial<ClassDraft>) => setTyped((now) => ({ ...now, ...change })),
      onClose: () => setOpen(false),
    },
  };
}

function DeleteClassQuestion({ asked, onClose }: { asked: GymClass | null; onClose: () => void }) {
  const deleteClass = useDeleteClass();

  const onConfirm = () => {
    if (!asked) return;
    deleteClass.mutate(asked.id, {
      onSuccess: () => toast.success('Class deleted.'),
      onError: (err) => toast.error(apiErrorMessage(err, 'Failed to delete class.')),
    });
    onClose();
  };

  return (
    <ConfirmModal
      open={!!asked}
      onClose={onClose}
      onConfirm={onConfirm}
      title="Delete Class"
      description={asked ? `Delete "${asked.name}"? Enrolled members will be notified.` : ''}
      confirmLabel="Delete"
      variant="danger"
    />
  );
}

function AddButton({ label, className = '', onClick }: { label: string; className?: string; onClick: () => void }) {
  return (
    <button
      onClick={onClick}
      className={`${className} inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90`}
    >
      <Plus className="h-4 w-4" /> {label}
    </button>
  );
}

export default function ClassesPage() {
  const gymName = useGymName();
  const { data: classes = [], isLoading } = useClasses();
  const { openWith, shown } = useClassWindow();
  const [toDelete, setToDelete] = useState<GymClass | null>(null);
  const days = useMemo(() => groupByDay(classes), [classes]);
  const create = () => openWith(BLANK);

  return (
    <div className="space-y-6">
      <PageHeader
        title="Classes"
        description={`${classes.length} weekly classes at ${gymName}`}
        actions={<AddButton label="Create Class" onClick={create} />}
      />

      {isLoading && (
        <div className="rounded-xl border bg-card p-6 text-center text-sm text-muted-foreground">
          Loading classes…
        </div>
      )}

      {!isLoading && days.length === 0 && (
        <div className="rounded-xl border bg-card p-10 text-center">
          <p className="text-sm text-muted-foreground">No classes scheduled yet.</p>
          <AddButton label="Add your first class" className="mt-4" onClick={create} />
        </div>
      )}

      <div className="space-y-4">
        {days.map(({ day, classes: ofDay }) => (
          <ClassDay key={day} day={day} classes={ofDay} onEdit={(cls) => openWith(draftOf(cls))} onDelete={setToDelete} />
        ))}
      </div>

      <ClassWindow {...shown} />
      <DeleteClassQuestion asked={toDelete} onClose={() => setToDelete(null)} />
    </div>
  );
}
