import type { Locale } from '@gym360/ui';
import type { BackupStatus } from './hooks/use-backup-status';

const TEXT = {
  en: {
    late: 'Today’s copy of the database was not taken',
    off: 'The daily copy of the database is switched off',
    last: (when: string) => `The last good copy is from ${when}.`,
    never: 'There is no copy yet.',
  },
  ar: {
    late: 'النسخة الاحتياطية بتاعة النهارده ما اتاخدتش',
    off: 'النسخة الاحتياطية اليومية مقفولة',
    last: (when: string) => `آخر نسخة سليمة يوم ${when}.`,
    never: 'مفيش ولا نسخة لحد دلوقتي.',
  },
};

const cairoTime = (at: string, locale: Locale) =>
  new Intl.DateTimeFormat(locale === 'ar' ? 'ar-EG' : 'en-GB', { dateStyle: 'medium', timeStyle: 'short', timeZone: 'Africa/Cairo' }).format(new Date(at));

/** What the super admin is told about the copies; null = all is well, or nothing is known. */
export function backupWarning(status: BackupStatus | undefined, locale: Locale) {
  if (!status || status.state === 'ok') return null;
  const t = locale === 'ar' ? TEXT.ar : TEXT.en;
  return {
    title: t[status.state],
    detail: status.lastGoodCopyAt ? t.last(cairoTime(status.lastGoodCopyAt, locale)) : t.never,
  };
}
