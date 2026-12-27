'use client';

import { useDocumentLocale } from '@gym360/ui';
import { DatabaseBackup } from 'lucide-react';
import { backupWarning } from '@/lib/backup-text';
import { useBackupStatus } from '@/lib/hooks';

/** On every page of the super admin while a daily database copy is missing; nothing on a good day. */
export function BackupBanner() {
  const { data, isError } = useBackupStatus();
  const warning = backupWarning(isError ? 'unreadable' : data?.data, useDocumentLocale());
  if (!warning) return null;

  return (
    <div role="alert" className="mb-6 flex items-center gap-3 rounded-xl border border-red-200 bg-red-50 px-4 py-3 dark:border-red-800 dark:bg-red-950">
      <DatabaseBackup className="h-5 w-5 shrink-0 text-red-600" aria-hidden />
      <div className="text-sm text-red-800 dark:text-red-200">
        <p className="font-medium">{warning.title}</p>
        <p>{warning.detail}</p>
      </div>
    </div>
  );
}
