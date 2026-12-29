import type { ReactNode } from 'react';
import { Check } from 'lucide-react';

export const INPUT_CLASS =
  'w-full min-w-0 h-10 px-3 rounded-xl border border-border bg-background text-sm focus:outline-none focus:ring-2 focus:ring-primary/30';

/** A settings section: bordered card with an optional standard heading. */
export function SettingsCard({ title, children }: { title?: string; children: ReactNode }) {
  return (
    <div className="rounded-xl border border-border bg-card p-4 shadow-sm sm:p-6">
      {title && <h3 className="font-heading font-semibold text-base mb-4">{title}</h3>}
      {children}
    </div>
  );
}

/** Each card saves itself, so nobody wonders which button keeps what. */
export function SaveButton({ onClick, disabled, children }: { onClick: () => void; disabled?: boolean; children: ReactNode }) {
  return (
    <button
      onClick={onClick}
      disabled={disabled}
      className="mt-4 inline-flex items-center gap-2 h-10 px-5 rounded-xl bg-primary text-primary-foreground font-medium text-sm hover:bg-primary/90 transition-colors disabled:opacity-50"
    >
      <Check size={16} /> {children}
    </button>
  );
}

/** A labelled form control. */
export function Field({ label, className, children }: { label: string; className?: string; children: ReactNode }) {
  return (
    <div className={`min-w-0 ${className ?? ''}`}>
      <label className="block text-sm font-medium mb-1.5">{label}</label>
      {children}
    </div>
  );
}
