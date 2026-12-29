import { useState } from 'react';
import { useRouter } from 'next/navigation';
import { toast } from 'sonner';
import { Modal, type TrainerListItem } from '@gym360/ui';
import { apiErrorMessage } from '@/lib/api-error';
import { useCoachClients, useCoachLeaves } from '@/lib/hooks/useLeaving';
import { useTrainers } from '@/lib/hooks/useTrainers';
import { everyoneHasACoach, handover, otherCoaches, type NewCoaches } from '@/lib/leaving';
import { useLeavingText } from '@/lib/leaving-text';
import { useSiteText } from '@/lib/site-text';
import { ClientsGoOn } from './ClientsGoOn';
import { LeftTheGymButton } from './LeftTheGymButton';

type Coach = Pick<TrainerListItem, 'id' | 'name'>;

/** A coach no longer works here: says what happens, and asks who goes on with each client. */
export function CoachLeaves({ coach }: { coach: Coach }) {
  const [asking, setAsking] = useState(false);
  return (
    <>
      <LeftTheGymButton onClick={() => setAsking(true)} />
      {asking && <CoachLeavesWindow coach={coach} onClose={() => setAsking(false)} />}
    </>
  );
}

export function CoachLeavesWindow({ coach, onClose }: { coach: Coach; onClose: () => void }) {
  const t = useLeavingText();
  const site = useSiteText();
  const router = useRouter();
  const clients = useCoachClients(coach.id);
  const coaches = useTrainers();
  const leaves = useCoachLeaves(coach.id);
  const [picked, setPicked] = useState<NewCoaches>({ everybody: '', own: {} });
  const others = otherCoaches(coaches.data ?? [], coach.id);
  const known = !!clients.data && !!coaches.data;
  const ready = known && (others.length === 0 || everyoneHasACoach(picked, clients.data));

  const confirm = async () => {
    try {
      await leaves.mutateAsync(handover(picked, others.length === 0));
      toast.success(t.gone(coach.name));
      router.push('/trainers');
    } catch (e) {
      toast.error(apiErrorMessage(e, t.failed));
    }
  };

  return (
    <Modal
      open
      onClose={() => !leaves.isPending && onClose()}
      title={t.leftQuestion(coach.name)}
      footer={
        <>
          <button onClick={onClose} disabled={leaves.isPending} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted disabled:opacity-50">{site.cancel}</button>
          <button onClick={confirm} disabled={!ready || leaves.isPending} className="rounded-lg bg-red-600 px-4 py-2 text-sm font-medium text-white hover:bg-red-700 disabled:opacity-50">{t.left}</button>
        </>
      }
    >
      <div className="space-y-4 text-sm">
        <p>{t.whatHappens}</p>
        {known && <ClientsGoOn clients={clients.data} coaches={others} picked={picked} onPick={setPicked} />}
        {!known && <p className="text-muted-foreground">{clients.isError || coaches.isError ? t.loadFailed : t.loading}</p>}
      </div>
    </Modal>
  );
}
