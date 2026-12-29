'use client';

import { useState } from 'react';
import { toast } from 'sonner';
import { PageHeader, ConfirmModal } from '@gym360/ui';
import type { Announcement } from '@gym360/ui';
import { Plus, Megaphone } from 'lucide-react';
import { apiErrorMessage } from '@/lib/api-error';
import { useAnnouncements, useCreateAnnouncement, useUpdateAnnouncement, useDeleteAnnouncement } from '@/lib/hooks/useAnnouncements';
import { AnnouncementCard } from '@/components/announcements/AnnouncementCard';
import { AnnouncementFormModal, blankDraft, type Draft } from '@/components/announcements/AnnouncementFormModal';
import { useAnnouncementText } from '@/lib/announcements-text';
import { useSiteText } from '@/lib/site-text';

export default function AnnouncementsPage() {
  const t = useAnnouncementText();
  const site = useSiteText();
  const { data: serverAnnouncements = [] } = useAnnouncements();
  const createAnn = useCreateAnnouncement();
  const updateAnn = useUpdateAnnouncement();
  const deleteAnn = useDeleteAnnouncement();

  const [modalOpen, setModalOpen] = useState(false);
  const [draft, setDraft] = useState<Draft>(blankDraft());
  const [confirmDelete, setConfirmDelete] = useState<Announcement | null>(null);

  function openCreate() {
    setDraft(blankDraft());
    setModalOpen(true);
  }

  function openEdit(a: Announcement) {
    setDraft({ id: a.id, title: a.title, body: a.body, targetAudience: a.targetAudience, isActive: a.isActive });
    setModalOpen(true);
  }

  function showSaveError(err: unknown) {
    toast.error(apiErrorMessage(err, t.saveFailed));
  }

  function save(publish: boolean) {
    if (draft.id) {
      updateAnn.mutate(
        // "Save as draft" on one that is out takes it back from the members, as the button says.
        { ...draft, id: draft.id, isActive: publish },
        { onSuccess: () => setModalOpen(false), onError: showSaveError },
      );
    } else {
      createAnn.mutate(
        { ...draft, isActive: publish },
        { onSuccess: () => setModalOpen(false), onError: showSaveError },
      );
    }
  }

  function togglePublish(a: Announcement) {
    updateAnn.mutate({ id: a.id, isActive: !a.isActive }, { onError: showSaveError });
  }

  function remove(id: string) {
    deleteAnn.mutate(id, {
      onSuccess: () => setConfirmDelete(null),
      onError: (err) => toast.error(apiErrorMessage(err, t.deleteFailed)),
    });
  }

  return (
    <div className="space-y-6">
      <PageHeader
        title={t.title}
        description={t.description}
        actions={
          <button
            onClick={openCreate}
            className="inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90"
          >
            <Plus className="h-4 w-4" /> {t.create}
          </button>
        }
      />

      {serverAnnouncements.length === 0 ? (
        <div className="rounded-xl border bg-card p-10 text-center">
          <Megaphone className="mx-auto h-8 w-8 text-muted-foreground" />
          <p className="mt-3 text-sm text-muted-foreground">{t.empty}</p>
        </div>
      ) : (
        <div className="space-y-4">
          {serverAnnouncements.map((ann) => (
            <AnnouncementCard
              key={ann.id}
              ann={ann}
              onTogglePublish={() => togglePublish(ann)}
              onEdit={() => openEdit(ann)}
              onDelete={() => setConfirmDelete(ann)}
            />
          ))}
        </div>
      )}

      <AnnouncementFormModal
        open={modalOpen}
        onClose={() => setModalOpen(false)}
        draft={draft}
        onChange={setDraft}
        onSave={save}
        pending={createAnn.isPending || updateAnn.isPending}
      />

      <ConfirmModal
        open={!!confirmDelete}
        onClose={() => setConfirmDelete(null)}
        onConfirm={() => confirmDelete && remove(confirmDelete.id)}
        title={t.deleteTitle}
        description={confirmDelete ? t.deleteQuestion(confirmDelete.title) : ''}
        confirmLabel={site.delete}
        variant="danger"
      />
    </div>
  );
}
