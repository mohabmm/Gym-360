import type { Count, Name, When } from '@gym360/ui/lib/said';
import { words } from '@gym360/ui/lib/words';

/** Bringing a gym's old data in from a workbook. */
export const importWords = words(
  {
    title: 'Data Import',
    description: 'Import members, payments, packages and InBody records from Odoo, Daftra, or Excel.',
    downloadFailed: 'The file could not be downloaded. Try again in a moment.',
    step1: 'Step 1 — Download the template',
    step1Hint: 'The workbook has four tabs: Members, Payments, Sessions, InBody. Every tab uses the gym\'s member number as the shared key. Imported members have no password yet: give each one theirs from their page (“New password”).',
    download: 'Download Excel template',
    step2: 'Step 2 — Upload',
    step2Hint: 'Export your data from Odoo or Daftra to Excel (or fill in the template) and upload a single .xlsx file (max 10 MB).',
    source: 'Source',
    sources: { Excel: 'Excel (template)', Odoo: 'Odoo export', Daftra: 'Daftra export' },
    file: 'File',
    upload: 'Upload & start import',
    uploadFailed: 'Upload failed.',
    loading: 'Loading…',
    empty: 'No imports yet. Upload your first workbook above.',
    jobs: 'Recent import jobs',
    uploaded: (source: Name, kb: Name, when: When) => `${source} · ${kb} KB · uploaded ${when}`,
    counts: (ok: Count, failed: Count) => `${ok} OK · ${failed} failed`,
    errors: 'errors.csv',
    states: { Completed: 'Completed', CompletedWithErrors: 'Completed with errors', Failed: 'Failed', Processing: 'Processing', Pending: 'Pending' } as Record<string, string>,
  },
  {
    title: 'استيراد البيانات',
    description: 'هات الأعضاء والمدفوعات والباقات وقياسات InBody من Odoo أو دفترة أو Excel.',
    downloadFailed: 'الملف ما نزلش. جرّب تاني كمان شوية.',
    step1: 'الخطوة 1: نزّل الملف الجاهز',
    step1Hint: 'الملف فيه أربع صفحات: الأعضاء والمدفوعات والحصص وInBody، ورقم العضوية هو اللي بيربطهم ببعض. الأعضاء اللي بيتضافوا كده لسه من غير كلمة مرور: ادّي كل واحد كلمة مروره من صفحته («كلمة مرور جديدة»).',
    download: 'نزّل ملف Excel',
    step2: 'الخطوة 2: ارفع الملف',
    step2Hint: 'طلّع بياناتك من Odoo أو دفترة على Excel (أو املا الملف الجاهز) وارفع ملف xlsx واحد (لحد 10 ميجا).',
    source: 'المصدر',
    sources: { Excel: 'Excel (الملف الجاهز)', Odoo: 'من Odoo', Daftra: 'من دفترة' },
    file: 'الملف',
    upload: 'ارفع وابدأ',
    uploadFailed: 'الملف ما اترفعش. جرّب تاني.',
    loading: 'لحظة…',
    empty: 'لسه ما اترفعش أي ملف.',
    jobs: 'الملفات اللي اترفعت',
    uploaded: (source: Name, kb: Name, when: When) => `${source} · ${kb} كيلوبايت · اترفع ${when}`,
    counts: (ok: Count, failed: Count) => `${ok} تمام · ${failed} فيهم مشكلة`,
    errors: 'ملف المشاكل',
    states: { Completed: 'خلص', CompletedWithErrors: 'خلص وفيه مشاكل', Failed: 'ما تمّش', Processing: 'شغال', Pending: 'في الانتظار' } as Record<string, string>,
  },
);

export const useImportText = importWords.use;
