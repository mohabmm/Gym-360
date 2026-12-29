import type { Name, When } from '@gym360/ui/lib/said';
import type { Locale } from '@gym360/ui';
import type { BackupStatus } from './hooks/use-backup-status';

const TEXT = {
  en: {
    late: 'Today’s copy of the database was not taken',
    off: 'The daily copy of the database is switched off',
    last: (when: When) => `The last good copy is from ${when}.`,
    never: 'There is no copy yet.',
    unknown: 'The state of the daily database copy could not be read',
    unknownDetail: 'Refresh the page. If this stays, check the server.',
  },
  ar: {
    late: 'النسخة الاحتياطية بتاعة النهارده ما اتاخدتش',
    off: 'النسخة الاحتياطية اليومية مقفولة',
    last: (when: When) => `آخر نسخة سليمة يوم ${when}.`,
    never: 'مفيش ولا نسخة لحد دلوقتي.',
    unknown: 'مش قادرين نعرف حالة النسخة الاحتياطية',
    unknownDetail: 'حدّث الصفحة. لو فضلت كده، بص على السيرفر.',
  },
};

const cairoTime = (at: Name, locale: Locale) =>
  new Intl.DateTimeFormat(locale === 'ar' ? 'ar-EG' : 'en-GB', { dateStyle: 'medium', timeStyle: 'short', timeZone: 'Africa/Cairo' }).format(new Date(at));

/** What the super admin is told about the copies; null = all is well, or the answer is on its way. */
export function backupWarning(status: BackupStatus | 'unreadable' | undefined, locale: Locale) {
  const t = locale === 'ar' ? TEXT.ar : TEXT.en;
  if (status === 'unreadable') return { title: t.unknown, detail: t.unknownDetail };
  if (!status || status.state === 'ok') return null;
  return {
    title: t[status.state],
    detail: status.lastGoodCopyAt ? t.last(cairoTime(status.lastGoodCopyAt, locale)) : t.never,
  };
}
