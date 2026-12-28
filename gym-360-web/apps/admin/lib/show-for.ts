import type { Dispatch, SetStateAction } from 'react';

/** Shows a message for a while. Only this message goes away then, not a newer one that took its place. */
export function showFor<T extends object>(set: Dispatch<SetStateAction<T | null>>, message: T, ms: number) {
  set(message);
  setTimeout(() => set((now) => (now === message ? null : now)), ms);
}
