import type { PlanChangeLog } from '@gym360/ui';

type Named = { id: string; name: string };

/** What the ids in the log stand for. */
export interface Names {
  gyms: Named[];
  plans: Named[];
  features: Named[];
  people: Named[];
}

export interface PlanChangeLine {
  id: string;
  gym: string;
  what: string;
  from: string;
  to: string;
  by: string;
  reason: string;
  changedAt: string;
}

/** The name behind an id. One that was deleted since keeps its id, so the line still says something. */
const nameIn = (list: Named[], id: string | null) => (id ? list.find((entry) => entry.id === id)?.name ?? id : '—');

/** One line of the change log in words: the server keeps ids only. */
export function planChangeLine(log: PlanChangeLog, { gyms, plans, features, people }: Names): PlanChangeLine {
  const line = {
    id: log.id,
    gym: log.gymId ? nameIn(gyms, log.gymId) : 'All gyms',
    by: nameIn(people, log.changedBy),
    reason: log.reason ?? '—',
    changedAt: log.changedAt,
  };
  if (log.changeType === 'PlanChanged') return { ...line, what: 'Plan', from: nameIn(plans, log.oldValue), to: nameIn(plans, log.newValue) };
  if (log.changeType === 'FeatureOverrideSet') return { ...line, what: nameIn(features, log.entityId), from: '—', to: log.newValue === 'True' ? 'Force ON' : 'Force OFF' };
  return { ...line, what: log.changeType, from: log.oldValue ?? '—', to: log.newValue ?? '—' };
}
