import { StatusBadge } from '@gym360/ui';

/** Whether a class still has places, in words. */
export function ClassBadge({ status, className }: { status: string; className?: string }) {
  return <StatusBadge variant={status} className={status === 'full' ? `bg-amber-100 text-amber-700 dark:bg-amber-900/30 dark:text-amber-400 ${className ?? ''}` : className} />;
}
