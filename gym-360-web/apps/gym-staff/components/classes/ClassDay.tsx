import { type DAY_NAMES, formatTime, uiText, type GymClass } from '@gym360/ui';
import { CalendarDays, Edit, Trash2 } from 'lucide-react';
import { ClassBadge } from './ClassBadge';
import { useSiteText } from '@/lib/site-text';

interface ClassActions {
  onEdit: (cls: GymClass) => void;
  onDelete: (cls: GymClass) => void;
}

function PlacesTaken({ cls }: { cls: GymClass }) {
  return (
    <div className="text-end me-2">
      <p className="text-sm font-medium">{cls.enrolledCount}/{cls.capacity}</p>
      <div className="w-16 h-1.5 rounded-full bg-muted mt-1">
        <div
          className={`h-full rounded-full ${cls.enrolledCount >= cls.capacity ? 'bg-amber-500' : 'bg-emerald-500'}`}
          style={{ width: `${Math.min((cls.enrolledCount / cls.capacity) * 100, 100)}%` }}
        />
      </div>
    </div>
  );
}

function ClassRow({ cls, onEdit, onDelete }: ClassActions & { cls: GymClass }) {
  const site = useSiteText();
  return (
    <div className="flex items-center gap-4 py-2 px-3 rounded-lg hover:bg-muted/50 transition-colors">
      <div className="w-1.5 h-12 rounded-full bg-[#C41E3A]" />
      <div className="flex-1">
        <div className="flex items-center gap-2">
          <p className="font-medium">{cls.name}</p>
          <ClassBadge status={cls.status} />
        </div>
        <p className="text-sm text-muted-foreground">
          {formatTime(cls.startTime)} - {formatTime(cls.endTime)} · {cls.trainerName}
        </p>
      </div>
      <PlacesTaken cls={cls} />
      <div className="flex items-center gap-1">
        <button
          onClick={() => onEdit(cls)}
          className="rounded-md border p-1.5 hover:bg-accent"
          aria-label={site.edit}
        >
          <Edit className="h-3.5 w-3.5" />
        </button>
        <button
          onClick={() => onDelete(cls)}
          className="rounded-md border border-red-200 bg-red-50 p-1.5 text-red-600 hover:bg-red-100"
          aria-label={site.delete}
        >
          <Trash2 className="h-3.5 w-3.5" />
        </button>
      </div>
    </div>
  );
}

/** One day of the week with its classes. */
export function ClassDay({ day, classes, ...actions }: ClassActions & { day: (typeof DAY_NAMES)[number]; classes: GymClass[] }) {
  const t = uiText.use();
  return (
    <div className="rounded-xl border bg-card shadow-sm overflow-hidden">
      <div className="px-6 py-3 border-b bg-muted/30">
        <h3 className="font-semibold text-sm flex items-center gap-2">
          <CalendarDays className="h-4 w-4 text-primary" />
          {t.days[day]}
        </h3>
      </div>
      <div className="p-4 space-y-3">
        {classes.map((cls) => (
          <ClassRow key={cls.id} cls={cls} {...actions} />
        ))}
      </div>
    </div>
  );
}
