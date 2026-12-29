import type { ReactNode } from 'react';

export const INPUT = 'mt-1 w-full h-9 rounded-lg border bg-background px-3 text-sm';
export const PRIMARY = 'rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50';
export const PLAIN = 'rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted disabled:opacity-50';

export function Field({ label, children }: { label: string; children: ReactNode }) {
  return (
    <label className="block">
      <span className="text-sm font-medium">{label}</span>
      {children}
    </label>
  );
}

interface AmountProps {
  label: string;
  value: string;
  onChange: (typed: string) => void;
  placeholder?: string;
}

/** A sum of money, to the piaster. */
export function Amount({ label, value, onChange, placeholder }: AmountProps) {
  return (
    <Field label={label}>
      <input type="number" min="0" step="0.01" value={value} placeholder={placeholder} onChange={(e) => onChange(e.target.value)} className={INPUT} />
    </Field>
  );
}

export interface Option {
  id: string;
  name: string;
}

interface PickProps {
  label: string;
  value: string;
  options: readonly Option[];
  onPick: (id: string) => void;
  none?: string;
}

export function Pick({ label, value, options, onPick, none }: PickProps) {
  return (
    <Field label={label}>
      <select value={value} onChange={(e) => onPick(e.target.value)} className={INPUT}>
        {none !== undefined && <option value="">{none}</option>}
        {options.map((o) => <option key={o.id} value={o.id}>{o.name}</option>)}
      </select>
    </Field>
  );
}

/** Said inside the window, next to what it is about. */
export function Problem({ text }: { text: string | null }) {
  if (!text) return null;
  return <p role="alert" className="rounded-lg bg-amber-100 p-3 text-sm text-amber-900 dark:bg-amber-950 dark:text-amber-200">{text}</p>;
}
