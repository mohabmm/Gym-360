import type { TrainerListItem } from '@gym360/ui';
import type { CoachClient, NewCoaches } from '@/lib/leaving';
import { useLeavingText } from '@/lib/leaving-text';

interface PickerProps {
  label: string;
  value: string;
  coaches: TrainerListItem[];
  onPick: (coachId: string) => void;
}

function CoachPicker({ label, value, coaches, onPick }: PickerProps) {
  const t = useLeavingText();
  return (
    <select aria-label={label} value={value} onChange={(e) => onPick(e.target.value)} className="h-9 w-full rounded-lg border border-input bg-background px-3 text-sm">
      <option value="">{t.pickCoach}</option>
      {coaches.map((c) => <option key={c.id} value={c.id}>{c.name}</option>)}
    </select>
  );
}

interface Props {
  clients: CoachClient[];
  coaches: TrainerListItem[];
  picked: NewCoaches;
  onPick: (picked: NewCoaches) => void;
}

/** One coach for everybody, and another one for a client who wants so. */
export function ClientsGoOn({ clients, coaches, picked, onPick }: Props) {
  const t = useLeavingText();
  const sessions = clients.reduce((sum, c) => sum + c.sessionsLeft, 0);
  if (clients.length === 0) return null;
  return (
    <div className="space-y-3">
      <p>{t.onHand(clients.length, sessions)} {coaches.length ? t.notASale : t.nobodyElse}</p>
      {coaches.length > 0 && (
        <>
          <div className="space-y-1">
            <p className="font-medium">{t.whoGoesOn}</p>
            <CoachPicker label={t.whoGoesOn} value={picked.everybody} coaches={coaches} onPick={(everybody) => onPick({ ...picked, everybody })} />
          </div>
          <ul className="divide-y rounded-lg border">
            {clients.map((c) => (
              <li key={c.memberId} className="grid gap-2 p-3 sm:grid-cols-2 sm:items-center">
                <div>
                  <p className="font-medium">{c.name}</p>
                  <p className="text-xs text-muted-foreground">{t.sessionsLeft(c.sessionsLeft)}</p>
                </div>
                <CoachPicker
                  label={t.coachFor(c.name)}
                  value={picked.own[c.memberId] || picked.everybody}
                  coaches={coaches}
                  onPick={(coachId) => onPick({ ...picked, own: { ...picked.own, [c.memberId]: coachId } })}
                />
              </li>
            ))}
          </ul>
        </>
      )}
    </div>
  );
}
