import { StatusBadge } from '@gym360/ui';
import { planNameIn, useAdminText } from '@/lib/admin-text';

/** The plan a gym is on, said in words when it is on none. */
export function PlanBadge({ name, className }: { name: string; className?: string }) {
  return <StatusBadge variant={name.toLowerCase() || 'inactive'} label={planNameIn(name, useAdminText())} className={className} />;
}
