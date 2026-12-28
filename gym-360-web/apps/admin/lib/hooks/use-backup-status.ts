import { ADMIN, useApiQuery } from '@gym360/ui';

export interface BackupStatus {
  state: 'ok' | 'late' | 'off';
  /** When the last copy that was read back was taken; null = never. */
  lastGoodCopyAt: string | null;
}

/** The daily copy of the database. Asked again every half hour, as often as the server tries. */
export function useBackupStatus() {
  return useApiQuery<BackupStatus>(['backup-status'], ADMIN.BACKUP_STATUS, undefined, { refetchInterval: 30 * 60_000 });
}
