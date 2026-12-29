import { DAY_NAMES, Modal, type TrainerListItem } from '@gym360/ui';
import type { ClassMutationInput } from '@/lib/hooks/useClasses';
import { useClassText } from '@/lib/classes-text';
import { useSiteText } from '@/lib/site-text';

export type ClassDraft = ClassMutationInput & { id?: string };

const FIELD = 'mt-1 w-full h-9 rounded-lg border px-3 text-sm';

interface FieldsProps {
  /** With the coach the list shows, also before one is picked. */
  draft: ClassDraft;
  onChange: (change: Partial<ClassDraft>) => void;
}

function CoachAndPlaces({ draft, onChange, trainers }: FieldsProps & { trainers: TrainerListItem[] }) {
  const t = useClassText();
  return (
    <div className="grid grid-cols-2 gap-3">
      <div className="block">
        <span className="text-sm font-medium">{t.trainer}</span>
        <select value={draft.trainerId} onChange={(e) => onChange({ trainerId: e.target.value })} className={FIELD}>
          {trainers.filter((coach) => coach.status === 'active').map((coach) => (
            <option key={coach.id} value={coach.id}>{coach.name}</option>
          ))}
        </select>
      </div>
      <div className="block">
        <span className="text-sm font-medium">{t.capacity}</span>
        <input type="number" min={1} value={draft.capacity} onChange={(e) => onChange({ capacity: Number(e.target.value) })} className={FIELD} />
      </div>
    </div>
  );
}

function DayAndTime({ draft, onChange }: FieldsProps) {
  const t = useClassText();
  return (
    <div className="grid grid-cols-3 gap-3">
      <div className="block">
        <span className="text-sm font-medium">{t.day}</span>
        <div className="mt-1 grid grid-cols-7 gap-0.5">
          {DAY_NAMES.map((d, i) => (
            <button
              key={d}
              type="button"
              onClick={() => onChange({ dayOfWeek: i })}
              className={`h-9 rounded-md border text-[10px] font-medium ${draft.dayOfWeek === i ? 'bg-primary text-white border-primary' : 'hover:bg-muted'}`}
            >
              {t.shortDays[i]}
            </button>
          ))}
        </div>
      </div>
      <div className="block">
        <span className="text-sm font-medium">{t.start}</span>
        <input type="time" value={draft.startTime} onChange={(e) => onChange({ startTime: e.target.value })} className={FIELD} />
      </div>
      <div className="block">
        <span className="text-sm font-medium">{t.end}</span>
        <input type="time" value={draft.endTime} onChange={(e) => onChange({ endTime: e.target.value })} className={FIELD} />
      </div>
    </div>
  );
}

interface ClassWindowProps extends FieldsProps {
  open: boolean;
  trainers: TrainerListItem[];
  saving: boolean;
  onClose: () => void;
  onSave: () => void;
}

/** Creates or edits a class. The server keeps no Arabic name, floor or colour for one: asking for them threw the answers away. */
export function ClassWindow({ open, draft, onChange, trainers, saving, onClose, onSave }: ClassWindowProps) {
  const t = useClassText();
  const site = useSiteText();
  const complete = !!draft.name.trim() && !!draft.trainerId;
  return (
    <Modal
      open={open}
      onClose={onClose}
      title={draft.id ? t.edit : t.create}
      size="lg"
      footer={
        <>
          <button onClick={onClose} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted">{site.cancel}</button>
          <button
            onClick={onSave}
            disabled={!complete || saving}
            className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50"
          >
            {saving ? site.saving : site.save}
          </button>
        </>
      }
    >
      <div className="space-y-4">
        <label className="block">
          <span className="text-sm font-medium">{t.name}</span>
          <input value={draft.name} onChange={(e) => onChange({ name: e.target.value })} className={FIELD} placeholder={t.nameHint} dir="auto" />
        </label>
        <CoachAndPlaces draft={draft} onChange={onChange} trainers={trainers} />
        <DayAndTime draft={draft} onChange={onChange} />
        <label className="flex items-center gap-2 text-sm">
          <input type="checkbox" checked={draft.isRecurring} onChange={(e) => onChange({ isRecurring: e.target.checked })} />
          {t.weekly}
        </label>
      </div>
    </Modal>
  );
}
