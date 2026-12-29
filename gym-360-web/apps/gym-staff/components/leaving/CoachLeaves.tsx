import { useState } from 'react';
import { useRouter } from 'next/navigation';
import { toast } from 'sonner';
import { Modal, type TrainerListItem } from '@gym360/ui';
import { apiErrorMessage } from '@/lib/api-error';
import { useCoachClients, useCoachLeaves } from '@/lib/hooks/useLeaving';
import { useTrainers } from '@/lib/hooks/useTrainers';
import { everyoneHasACoach, handover, otherCoaches, type NewCoaches } from '@/lib/leaving';
import { useLeavingText, type LeavingText } from '@/lib/leaving-text';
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

interface WindowProps {
  coach: Coach;
  /** They left before; only their clients still wait. */
  hasLeft?: boolean;
  onClose: () => void;
}

function wordsOf(t: LeavingText, name: string, hasLeft: boolean) {
  return hasLeft
    ? { title: t.withoutCoach, confirm: t.handOver, done: t.handedOver, colour: 'bg-primary hover:bg-primary/90' }
    : { title: t.leftQuestion(name), confirm: t.left, done: t.gone(name), colour: 'bg-red-600 hover:bg-red-700' };
}

/** The coach's clients, who can go on with them, and who was picked. */
function useHandover({ coach, hasLeft }: WindowProps) {
  const clients = useCoachClients(coach.id);
  const coaches = useTrainers();
  const [picked, setPicked] = useState<NewCoaches>({ everybody: '', own: {} });
  const others = otherCoaches(coaches.data ?? [], coach.id);
  const nobodyElse = others.length === 0;
  const known = clients.data && coaches.data ? clients.data : undefined;
  const allPicked = nobodyElse ? !hasLeft : everyoneHasACoach(picked, known ?? []);
  return { clients: known, failed: clients.isError || coaches.isError, others, picked, setPicked, ready: !!known && allPicked, answer: () => handover(picked, nobodyElse) };
}

type Handover = ReturnType<typeof useHandover>;

function WhoGoesOn({ handover: { clients, failed, others, picked, setPicked } }: { handover: Handover }) {
  const t = useLeavingText();
  if (clients) return <ClientsGoOn clients={clients} coaches={others} picked={picked} onPick={setPicked} />;
  return <p className="text-muted-foreground">{failed ? t.loadFailed : t.loading}</p>;
}

export function CoachLeavesWindow(props: WindowProps) {
  const { coach, hasLeft = false, onClose } = props;
  const t = useLeavingText();
  const say = wordsOf(t, coach.name, hasLeft);
  const site = useSiteText();
  const router = useRouter();
  const leaves = useCoachLeaves(coach.id);
  const goOn = useHandover(props);

  const confirm = async () => {
    try {
      await leaves.mutateAsync(goOn.answer());
      // Pressed twice or refused twice, it is said once.
      toast.success(say.done, { id: coach.id });
      onClose();
      router.push('/trainers');
    } catch (e) {
      toast.error(apiErrorMessage(e, t.failed), { id: coach.id });
    }
  };

  return (
    <Modal
      open
      onClose={() => !leaves.isPending && onClose()}
      title={say.title}
      footer={
        <>
          <button onClick={onClose} disabled={leaves.isPending} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted disabled:opacity-50">{site.cancel}</button>
          <button onClick={confirm} disabled={!goOn.ready || leaves.isPending} className={`rounded-lg px-4 py-2 text-sm font-medium text-white disabled:opacity-50 ${say.colour}`}>{say.confirm}</button>
        </>
      }
    >
      <div className="space-y-4 text-sm">
        {!hasLeft && <p>{t.whatHappens}</p>}
        <WhoGoesOn handover={goOn} />
      </div>
    </Modal>
  );
}
