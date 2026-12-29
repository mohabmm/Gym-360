'use client';

import type { ReactNode } from 'react';
import { MessageCircle, PauseCircle, RefreshCw } from 'lucide-react';
import { useGym, useGymStanding } from '@/lib/hooks/useGym';
import { useSiteText } from '@/lib/site-text';

/** Where a gym reaches the Gym 360 team. */
const TEAM_PHONE = '+201156039209';

const BUTTON = 'inline-flex items-center gap-2 rounded-lg px-4 py-2 text-sm font-medium';

/** The whole page of a gym that is switched off: what happened, that nothing is lost, and who to call. */
export function SuspendedGym({ gymName, closed }: { gymName: string; closed: boolean }) {
  const t = useSiteText();
  const { refetch, isFetching } = useGym();
  const chat = `https://wa.me/${TEAM_PHONE.slice(1)}?text=${encodeURIComponent(t.suspendedMessage(gymName))}`;
  return (
    <section role="alert" className="mx-auto mt-10 max-w-lg rounded-2xl border bg-card p-8 text-center shadow-sm">
      <PauseCircle className="mx-auto h-14 w-14 text-red-600" aria-hidden />
      <h1 className="mt-4 text-2xl font-bold">{closed ? t.closedTitle : t.suspendedTitle}</h1>
      <p className="mt-1 text-sm font-medium text-muted-foreground" dir="auto">{gymName}</p>
      <p className="mt-4 text-sm">{t.suspendedBody}</p>
      <p className="mt-6 text-sm font-medium">{t.suspendedCall}</p>
      <a href={`tel:${TEAM_PHONE}`} dir="ltr" className="mt-1 block text-lg font-semibold text-primary hover:underline">{TEAM_PHONE}</a>
      <div className="mt-5 flex flex-wrap justify-center gap-3">
        <a href={chat} target="_blank" rel="noreferrer" className={`${BUTTON} bg-emerald-600 text-white hover:bg-emerald-700`}>
          <MessageCircle className="h-4 w-4" /> {t.suspendedWhatsApp}
        </a>
        <button type="button" onClick={() => void refetch()} disabled={isFetching} className={`${BUTTON} border hover:bg-muted disabled:opacity-50`}>
          <RefreshCw className="h-4 w-4" /> {t.suspendedLook}
        </button>
      </div>
    </section>
  );
}

/** Nothing of a suspended gym opens; its own notice takes the place of every page, also after a reload. */
export function WhileGymRuns({ gymName, children }: { gymName: string; children: ReactNode }) {
  const standing = useGymStanding();
  if (standing === 'running') return <>{children}</>;
  return <SuspendedGym gymName={gymName} closed={standing === 'closed'} />;
}
