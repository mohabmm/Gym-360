'use client';

import type { ReactNode } from 'react';
import { useSession } from 'next-auth/react';
import { isReadOnly } from '@/lib/read-only';

export function useMayChange(): boolean {
  const { data: session } = useSession();
  return !isReadOnly(session?.user?.adminRole);
}

/** Buttons that change something: left out for accounts the server would refuse. */
export function ChangesOnly({ children }: { children: ReactNode }) {
  return useMayChange() ? <>{children}</> : null;
}
