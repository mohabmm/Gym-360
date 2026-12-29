'use client';

import { useRef, useState } from 'react';
import { useSession } from 'next-auth/react';
import { toast } from 'sonner';
import { PageHeader, StatusBadge, FeatureGate, FEATURE_CODES, formatDateTime } from '@gym360/ui';
import { Download, FileUp, FileSpreadsheet, AlertCircle, Loader2 } from 'lucide-react';
import { apiErrorMessage } from '@/lib/api-error';
import {
  useDataImportJobs,
  useStartDataImport,
  downloadImportTemplate,
  downloadImportErrors,
  type DataImportSource,
  type DataImportJob,
} from '@/lib/hooks/useDataImport';
import { useImportText } from '@/lib/import-text';

/** Without this a failed download is a button that does nothing. */
function useDownload() {
  const t = useImportText();
  return (download: Promise<void>) => void download.catch(() => toast.error(t.downloadFailed));
}

export default function DataImportPage() {
  const t = useImportText();
  return (
    <div className="space-y-6">
      <PageHeader
        title={t.title}
        description={t.description}
      />
      <FeatureGate featureCode={FEATURE_CODES.DATA_IMPORT} requiredPlan="Pro" name={t.title}>
        <DataImportContent />
      </FeatureGate>
    </div>
  );
}

function DataImportContent() {
  const { data: session } = useSession();
  const gymId = session?.user?.gymId;
  const { data: jobs, isLoading } = useDataImportJobs(gymId);

  return (
    <div className="space-y-6">
      <TemplateStep />
      <UploadStep gymId={gymId} />
      <JobsSection jobs={jobs} isLoading={isLoading} gymId={gymId!} />
    </div>
  );
}

function TemplateStep() {
  const t = useImportText();
  const orSayFailed = useDownload();
  return (
    <section className="rounded-xl border bg-card p-6">
      <h2 className="text-lg font-semibold mb-1">{t.step1}</h2>
      <p className="text-sm text-muted-foreground mb-4">{t.step1Hint}</p>
      <button
        type="button"
        onClick={() => orSayFailed(downloadImportTemplate())}
        className="inline-flex items-center gap-2 rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted"
      >
        <Download className="h-4 w-4" />
        {t.download}
      </button>
    </section>
  );
}

function UploadStep({ gymId }: { gymId: string | undefined }) {
  const t = useImportText();
  const startImport = useStartDataImport(gymId);
  const [source, setSource] = useState<DataImportSource>('Excel');
  const [file, setFile] = useState<File | null>(null);
  const fileInputRef = useRef<HTMLInputElement>(null);

  async function handleUpload() {
    if (!file) return;
    await startImport.mutateAsync({ file, source });
    setFile(null);
    if (fileInputRef.current) fileInputRef.current.value = '';
  }

  return (
    <section className="rounded-xl border bg-card p-6">
      <h2 className="text-lg font-semibold mb-1">{t.step2}</h2>
      <p className="text-sm text-muted-foreground mb-4">{t.step2Hint}</p>
      <div className="flex flex-wrap items-end gap-3">
        <label className="flex flex-col text-sm">
          <span className="mb-1 text-muted-foreground">{t.source}</span>
          <select
            value={source}
            onChange={(e) => setSource(e.target.value as DataImportSource)}
            className="rounded-lg border bg-background px-3 py-2"
          >
            {Object.entries(t.sources).map(([id, name]) => <option key={id} value={id}>{name}</option>)}
          </select>
        </label>
        <label className="flex flex-col text-sm flex-1 min-w-[240px]">
          <span className="mb-1 text-muted-foreground">{t.file}</span>
          <input
            ref={fileInputRef}
            type="file"
            accept=".xlsx"
            onChange={(e) => setFile(e.target.files?.[0] ?? null)}
            className="rounded-lg border bg-background px-3 py-2"
          />
        </label>
        <button
          type="button"
          onClick={handleUpload}
          disabled={!file || startImport.isPending}
          className="inline-flex items-center gap-2 rounded-lg bg-primary px-4 py-2 text-sm font-medium text-primary-foreground disabled:opacity-50"
        >
          {startImport.isPending ? <Loader2 className="h-4 w-4 animate-spin" /> : <FileUp className="h-4 w-4" />}
          {t.upload}
        </button>
      </div>
      {startImport.isError && (
        <p className="mt-3 flex items-center gap-2 text-sm text-destructive">
          <AlertCircle className="h-4 w-4" />
          {apiErrorMessage(startImport.error, t.uploadFailed)}
        </p>
      )}
    </section>
  );
}

interface JobsProps {
  jobs: DataImportJob[] | undefined;
  isLoading: boolean;
  gymId: string;
}

function JobList({ jobs, isLoading, gymId }: JobsProps) {
  const t = useImportText();
  if (isLoading) return <p className="px-6 py-8 text-sm text-muted-foreground">{t.loading}</p>;
  if (!jobs || jobs.length === 0) {
    return <p className="px-6 py-8 text-sm text-muted-foreground">{t.empty}</p>;
  }
  return (
    <>
      {jobs.map((job) => (
        <JobRow key={job.id} job={job} gymId={gymId} />
      ))}
    </>
  );
}

function JobsSection(props: JobsProps) {
  const t = useImportText();
  return (
    <section className="rounded-xl border bg-card">
      <div className="flex items-center justify-between border-b px-6 py-4">
        <h2 className="text-lg font-semibold">{t.jobs}</h2>
        <FileSpreadsheet className="h-5 w-5 text-muted-foreground" />
      </div>
      <div className="divide-y">
        <JobList {...props} />
      </div>
    </section>
  );
}

function JobRow({ job, gymId }: { job: DataImportJob; gymId: string }) {
  const t = useImportText();
  const orSayFailed = useDownload();
  return (
    <div className="flex flex-wrap items-center gap-4 px-6 py-4">
      <div className="flex-1 min-w-[220px]">
        <p className="font-medium">{job.originalFileName}</p>
        <p className="text-xs text-muted-foreground">
          {t.uploaded(job.source, (job.fileSizeBytes / 1024).toFixed(0), formatDateTime(job.createdAt))}
        </p>
      </div>
      <div className="flex items-center gap-3 text-sm">
        <StatusBadge variant={BADGES[job.status] ?? 'default'} label={t.states[job.status] ?? t.states.Pending} />
        <span className="text-muted-foreground">
          {t.counts(job.successCount, job.failureCount)}
        </span>
      </div>
      {job.hasErrorReport && (
        <button
          type="button"
          onClick={() => orSayFailed(downloadImportErrors(gymId, job.id))}
          className="inline-flex items-center gap-1 rounded-lg border px-3 py-1.5 text-xs font-medium hover:bg-muted"
        >
          <Download className="h-3.5 w-3.5" />
          {t.errors}
        </button>
      )}
    </div>
  );
}

const BADGES: Record<string, 'active' | 'warning' | 'suspended' | 'pro'> = { Completed: 'active', CompletedWithErrors: 'warning', Failed: 'suspended', Processing: 'pro' };
