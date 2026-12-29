'use client';

import { useState } from 'react';
import { toast } from 'sonner';
import { FEATURE_FLAG_KEYS as K, Modal, StatusBadge } from '@gym360/ui';
import { Package, Plus } from 'lucide-react';
import { apiErrorMessage, apiErrorStatus } from '@/lib/api-error';
import { useStaffFlags } from '@/lib/feature-flags';
import {
  type SessionPackageTemplate, useCreatePackageTemplate, useDeletePackageTemplate, useUpdatePackageTemplate,
} from '@/lib/hooks/useBilling';
import { priceText } from '@/lib/package-money';
import { type PackageText, usePackageText } from '@/lib/package-text';
import { type TemplateForm, formOf, templateBody, templateProblem } from '@/lib/package-template';
import { Amount, Field, INPUT, PLAIN, PRIMARY, Problem } from './Fields';

const SMALL = 'rounded-md border px-2 py-1.5 text-xs hover:bg-accent disabled:opacity-50';

/** Whether packages end by date in this gym: until they do, no days are asked for or promised. */
const useDaysCount = () => useStaffFlags().isEnabled(K.PT_AUTO_EXPIRY);

function useSaveTemplate(form: TemplateForm, onDone: () => void) {
  const t = usePackageText();
  const daysCount = useDaysCount();
  const create = useCreatePackageTemplate();
  const update = useUpdatePackageTemplate();
  const [problem, setProblem] = useState<string | null>(null);
  const callbacks = {
    onSuccess: () => {
      toast.success(t.templateSaved);
      onDone();
    },
    onError: (err: unknown) => setProblem(apiErrorMessage(err, t.templateFailed)),
  };

  function save() {
    const wrong = templateProblem(form, t);
    setProblem(wrong);
    if (wrong) return;
    const body = templateBody(form, daysCount);
    if (form.id) update.mutate({ id: form.id, ...body }, callbacks);
    else create.mutate(body, callbacks);
  }
  return { save, problem, saving: create.isPending || update.isPending };
}

function TemplateModal({ start, onClose }: { start: TemplateForm; onClose: () => void }) {
  const t = usePackageText();
  const daysCount = useDaysCount();
  const [form, setForm] = useState(start);
  const { save, problem, saving } = useSaveTemplate(form, onClose);
  const set = (part: Partial<TemplateForm>) => setForm({ ...form, ...part });
  const each = Number(form.totalPrice) / Number(form.sessionCount);
  return (
    <Modal
      open
      onClose={() => !saving && onClose()}
      title={form.id ? t.editTemplate : t.newTemplate}
      size="md"
      footer={
        <>
          <button onClick={onClose} disabled={saving} className={PLAIN}>{t.cancel}</button>
          <button onClick={save} disabled={saving} className={PRIMARY}>{form.id ? t.edit : t.newTemplate}</button>
        </>
      }
    >
      <div className="space-y-3">
        <Field label={t.name}><input value={form.name} onChange={(e) => set({ name: e.target.value })} className={INPUT} /></Field>
        <div className="grid grid-cols-2 gap-3">
          <Field label={t.sessions}><input type="number" min={1} value={form.sessionCount} onChange={(e) => set({ sessionCount: e.target.value })} className={INPUT} /></Field>
          <Amount label={t.totalPrice} value={form.totalPrice} onChange={(totalPrice) => set({ totalPrice })} />
          {daysCount && (
            <Field label={t.valid}><input type="number" min={1} max={730} placeholder={t.noLimit} value={form.validityDays} onChange={(e) => set({ validityDays: e.target.value })} className={INPUT} /></Field>
          )}
        </div>
        {each > 0 && Number.isFinite(each) && <p className="text-sm text-muted-foreground">{t.perSession}: {priceText(each)}</p>}
        <Problem text={problem} />
      </div>
    </Modal>
  );
}

function facts(template: SessionPackageTemplate, t: PackageText, daysCount: boolean) {
  const all: Record<string, string> = {
    [t.sessions]: String(template.sessionCount),
    [t.perSession]: priceText(template.pricePerSession),
    [t.total]: priceText(template.totalPrice),
  };
  if (daysCount) all[t.valid] = template.validityDays ? t.validDays(template.validityDays) : t.noLimit;
  return Object.entries(all);
}

function TemplateCard({ template, onEdit }: { template: SessionPackageTemplate; onEdit: () => void }) {
  const t = usePackageText();
  const daysCount = useDaysCount();
  const update = useUpdatePackageTemplate();
  const remove = useDeletePackageTemplate();
  const onError = (err: unknown) => toast.error(apiErrorStatus(err) === 409 ? t.alreadySold : apiErrorMessage(err, t.templateFailed));

  const toggle = () => update.mutate({ id: template.id, isActive: !template.isActive }, { onSuccess: () => toast.success(t.templateSaved), onError });
  function askAndRemove() {
    if (confirm(t.removeQuestion(template.name))) remove.mutate(template.id, { onSuccess: () => toast.success(t.removed), onError });
  }

  return (
    <div className={`rounded-xl border bg-card p-4 shadow-sm ${template.isActive ? '' : 'opacity-60'}`}>
      <div className="flex items-center gap-2 mb-2">
        <Package className="h-4 w-4 text-primary" />
        <h4 className="text-sm font-semibold flex-1">{template.name}</h4>
        {!template.isActive && <StatusBadge variant="inactive" label={t.hidden} />}
      </div>
      <dl className="grid grid-cols-2 gap-2 text-xs mb-3">
        {facts(template, t, daysCount).map(([label, value]) => (
          <div key={label}>
            <dt className="text-muted-foreground">{label}</dt>
            <dd className="font-semibold">{value}</dd>
          </div>
        ))}
      </dl>
      <div className="flex items-center gap-2">
        <button onClick={onEdit} className={`flex-1 ${SMALL}`}>{t.edit}</button>
        <button onClick={toggle} disabled={update.isPending} className={SMALL}>{template.isActive ? t.hide : t.show}</button>
        <button onClick={askAndRemove} disabled={remove.isPending} className={`text-red-700 dark:text-red-300 ${SMALL}`}>{t.remove}</button>
      </div>
    </div>
  );
}

/** The gym's prices: what members see and what the desk sells. */
export function PackageTemplates({ templates }: { templates: SessionPackageTemplate[] }) {
  const t = usePackageText();
  const [form, setForm] = useState<TemplateForm | null>(null);
  return (
    <section>
      <div className="flex items-center justify-between mb-3">
        <h3 className="text-sm font-semibold">{t.templates(templates.length)}</h3>
        <button onClick={() => setForm(formOf())} className="inline-flex items-center gap-2 rounded-lg bg-primary px-3 py-1.5 text-xs font-medium text-white hover:bg-primary/90">
          <Plus className="h-3.5 w-3.5" /> {t.newTemplate}
        </button>
      </div>
      <div className="grid grid-cols-1 md:grid-cols-3 gap-3">
        {templates.map((template) => <TemplateCard key={template.id} template={template} onEdit={() => setForm(formOf(template))} />)}
      </div>
      {form && <TemplateModal start={form} onClose={() => setForm(null)} />}
    </section>
  );
}
