'use client';

import { useEffect, useRef, useState, type ReactNode } from 'react';
import { useQueryClient } from '@tanstack/react-query';
import { Cloud, CloudOff, Wifi, WifiOff } from 'lucide-react';
import { useNetStatus } from '../hooks/use-net-status';
import { pagesWaitForNet } from '../lib/net-navigation';
import { untilWorthTrying, watchPageNet } from '../lib/net-page';
import type { NetStatus } from '../lib/net-status';
import { netText } from '../lib/net-text';
import { cn } from '../lib/utils';

const GOOD_NEWS_STAYS = 3_000;

type Trouble = Exclude<NetStatus, 'online'>;

/** The trouble that ended a moment ago, while the line still says so. */
function useJustOver(status: NetStatus): Trouble | null {
  const before = useRef<NetStatus>('online');
  const [over, setOver] = useState<Trouble | null>(null);
  useEffect(() => {
    const was = before.current;
    before.current = status;
    if (status !== 'online' || was === 'online') return setOver(null);
    setOver(was);
    const done = setTimeout(() => setOver(null), GOOD_NEWS_STAYS);
    return () => clearTimeout(done);
  }, [status]);
  return over;
}

/** What is on screen is read again once Gym 360 can be reached. */
function useReadAgainWhenBack(status: NetStatus) {
  const client = useQueryClient();
  const before = useRef(status);
  useEffect(() => {
    if (status === 'online' && before.current !== 'online') void client.invalidateQueries();
    before.current = status;
  }, [status, client]);
}

/** Other parts that stick to the top of the page stand under the line: `--net-line` is its height. */
function useRoomForLine(shown: string | null) {
  const line = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const page = document.documentElement.style;
    const measure = () => page.setProperty('--net-line', `${line.current?.offsetHeight ?? 0}px`);
    measure();
    window.addEventListener('resize', measure);
    return () => {
      window.removeEventListener('resize', measure);
      page.removeProperty('--net-line');
    };
  }, [shown]);
  return line;
}

const TROUBLE_LOOK = 'bg-slate-900 dark:bg-slate-700';

function LineLook({ icon, look, children }: { icon: ReactNode; look: string; children: ReactNode }) {
  return (
    <div className={cn('flex items-center justify-center gap-2 px-4 py-2 text-sm font-medium text-white', look)}>
      <span className="shrink-0" aria-hidden>{icon}</span>
      <span>{children}</span>
    </div>
  );
}

const ICON = 'h-4 w-4';

function LineWords({ status, over }: { status: NetStatus; over: Trouble | null }) {
  const t = netText.use();
  if (status !== 'online') {
    const icon = status === 'serverDown' ? <CloudOff className={ICON} /> : <WifiOff className={ICON} />;
    return <LineLook icon={icon} look={TROUBLE_LOOK}>{t.trouble[status]}</LineLook>;
  }
  if (!over) return null;
  const serverWasDown = over === 'serverDown';
  const icon = serverWasDown ? <Cloud className={ICON} /> : <Wifi className={ICON} />;
  return <LineLook icon={icon} look="bg-green-800">{serverWasDown ? t.serverIsBack : t.netIsBack}</LineLook>;
}

/**
 * On top of every page of both sites, over its windows: while Gym 360 cannot be reached, one line says why and what
 * to do. The page moves down for it, so nothing is covered and nothing typed is lost; it goes by itself.
 */
export function NetStatusLine() {
  const status = useNetStatus();
  const over = useJustOver(status);
  const line = useRoomForLine(status === 'online' ? over && `after ${over}` : status);
  useReadAgainWhenBack(status);
  useEffect(() => {
    const real = window.fetch;
    window.fetch = pagesWaitForNet(real.bind(window), untilWorthTrying);
    const stop = watchPageNet();
    return () => {
      stop();
      window.fetch = real;
    };
  }, []);

  // Always there, so that a screen reader hears the words when they come.
  return (
    <div ref={line} role="status" aria-live="polite" className="sticky top-0 z-[60]">
      <LineWords status={status} over={over} />
    </div>
  );
}
