import { Modal } from '@gym360/ui';
import type { Announcement } from '@gym360/ui';
import { useAnnouncementText } from '@/lib/announcements-text';
import { useSiteText } from '@/lib/site-text';

/** What the server keeps: one title and one text, in the language the gym writes in. */
export type Draft = Pick<Announcement, 'title' | 'body' | 'targetAudience' | 'isActive'> & { id?: string };

export function blankDraft(): Draft {
  return { title: '', body: '', targetAudience: 'all', isActive: true };
}

const isDraftComplete = (d: Draft) => !!(d.title ?? '').trim() && !!(d.body ?? '').trim();

interface Props {
  open: boolean;
  onClose: () => void;
  draft: Draft;
  onChange: (draft: Draft) => void;
  onSave: (publish: boolean) => void;
  pending: boolean;
}

export function AnnouncementFormModal({ open, onClose, draft, onChange, onSave, pending }: Props) {
  const t = useAnnouncementText();
  const site = useSiteText();
  const disabled = !isDraftComplete(draft) || pending;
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
            onClick={() => onSave(false)}
            disabled={disabled}
            className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted disabled:opacity-50"
          >
            {t.saveDraft}
          </button>
          <button
            onClick={() => onSave(true)}
            disabled={disabled}
            className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50"
          >
            {draft.id ? t.saveAndPublish : t.publish}
          </button>
        </>
      }
    >
      <div className="space-y-4">
        <label className="block">
          <span className="text-sm font-medium">{t.heading}</span>
          <input
            type="text"
            dir="auto"
            value={draft.title}
            onChange={(e) => onChange({ ...draft, title: e.target.value })}
            className="mt-1 w-full h-9 rounded-lg border px-3 text-sm"
            placeholder="مواعيد رمضان"
          />
        </label>
        <label className="block">
          <span className="text-sm font-medium">{t.text}</span>
          <textarea
            rows={3}
            dir="auto"
            value={draft.body}
            onChange={(e) => onChange({ ...draft, body: e.target.value })}
            className="mt-1 w-full rounded-lg border px-3 py-2 text-sm resize-none"
          />
        </label>
        <label className="block">
          <span className="text-sm font-medium">{t.audience}</span>
          <select
            value={draft.targetAudience}
            onChange={(e) => onChange({ ...draft, targetAudience: e.target.value as Announcement['targetAudience'] })}
            className="mt-1 w-full h-9 rounded-lg border px-3 text-sm"
          >
            {Object.entries(t.audiences).map(([who, name]) => <option key={who} value={who}>{name}</option>)}
          </select>
        </label>
      </div>
    </Modal>
  );
}
