import { useState } from 'react';
import { toast } from 'sonner';
import { ConfirmModal } from '@gym360/ui';
import { apiErrorMessage } from '@/lib/api-error';
import { useStaffLeaves } from '@/lib/hooks/useLeaving';
import { useLeavingText } from '@/lib/leaving-text';
import { LeftTheGymButton } from './LeftTheGymButton';

/** A receptionist or a manager no longer works here. Asks once, and says what happens. */
export function StaffLeaves({ userId, name }: { userId: string; name: string }) {
  const t = useLeavingText();
  const leaves = useStaffLeaves();
  const [asking, setAsking] = useState(false);

  const confirm = async () => {
    try {
      await leaves.mutateAsync(userId);
      toast.success(t.gone(name));
      setAsking(false);
    } catch (e) {
      toast.error(apiErrorMessage(e, t.failed));
    }
  };

  return (
    <>
      <LeftTheGymButton onClick={() => setAsking(true)} />
      <ConfirmModal
        open={asking}
        onClose={() => !leaves.isPending && setAsking(false)}
        onConfirm={confirm}
        title={t.leftQuestion(name)}
        description={t.whatHappens}
        confirmLabel={t.left}
        isLoading={leaves.isPending}
      />
    </>
  );
}
