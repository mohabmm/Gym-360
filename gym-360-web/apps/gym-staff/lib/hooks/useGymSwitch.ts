import { useRouter } from 'next/navigation';
import { useSession } from 'next-auth/react';
import { toast } from 'sonner';
import type { GymOption } from '@gym360/ui';
import { changeSession } from '@gym360/ui/lib/session-now';
import type { OwnedGym } from '@/lib/auth';
import { openGym } from '@/lib/select-gym';

interface Person { role: string; gymId: string; gymName: string; ownedGyms?: OwnedGym[] }

const option = (id: string, name: string, role: string): GymOption => ({ id, name, nameAr: name, role, city: '' });

/** An owner may open any gym they own; everybody else has the one they work at. */
export function gymsOf(person: Person | undefined): GymOption[] {
  if (person?.role === 'gym_owner') return (person.ownedGyms ?? []).map((g) => option(g.gymId, g.name, 'Owner'));
  return person?.gymId ? [option(person.gymId, person.gymName ?? '', 'Staff')] : [];
}

/** The gym on screen; an owner who has not opened one yet is shown the first of theirs. */
const onScreen = (person: Person | undefined, gyms: GymOption[]) => ({
  gymId: person?.gymId ?? '', gymName: person?.gymName || (gyms[0]?.name ?? ''),
});

/** The gym on screen, the ones to choose from, and opening another one. */
export function useGymSwitch() {
  const router = useRouter();
  const { data: session, update } = useSession();
  const person = session?.user;
  const gyms = gymsOf(person);

  const openAnother = async (gymId: string) => {
    if (person?.role !== 'gym_owner') return;

    try {
      const opened = await openGym(gymId);
      await changeSession(() => update({ ...opened }));
      document.cookie = `x-gym-id=${opened.gymId}; path=/; SameSite=Lax`;
      // The page on screen may be about a member or coach of the gym just left.
      router.push('/');
      router.refresh();
    } catch (e) {
      toast.error((e as Error).message);
    }
  };

  return { gyms, ...onScreen(person, gyms), openAnother };
}
