import { useState } from 'react';
import { Modal } from '@gym360/ui';
import { useCheckInText } from '@/lib/check-in-text';
import { useSiteText } from '@/lib/site-text';

const KEY = 'h-14 rounded-xl border border-border bg-background';
const DIGIT = `${KEY} text-xl font-semibold hover:bg-muted active:bg-muted/70 transition-colors`;
const HELPER = `${KEY} text-sm font-medium text-muted-foreground hover:bg-muted`;

interface Props {
  busy: boolean;
  onClose: () => void;
  /** Records the visit; answers why it was refused, or null. */
  onCheckIn: (memberNumber: string) => Promise<string | null>;
}

/** The number on the member's card, typed on big keys. Opened fresh each time. */
export function NumpadModal({ busy, onClose, onCheckIn }: Props) {
  const t = useCheckInText();
  const site = useSiteText();
  const [value, setValue] = useState('');
  const [error, setError] = useState<string | null>(null);

  const change = (next: (v: string) => string) => {
    setError(null);
    setValue(next);
  };
  const digit = (d: string) => (
    <button key={d} onClick={() => change((v) => (v + d).slice(0, 6))} className={DIGIT}>{d}</button>
  );

  return (
    <Modal
      open
      onClose={onClose}
      title={t.enterNumber}
      size="sm"
      footer={
        <>
          <button onClick={onClose} className="rounded-lg border px-4 py-2 text-sm font-medium hover:bg-muted">{site.cancel}</button>
          <button
            onClick={async () => setError(await onCheckIn(value))}
            disabled={!value || busy}
            className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90 disabled:opacity-50"
          >
            {busy ? t.checking : t.checkIn}
          </button>
        </>
      }
    >
      <div>
        <div className="rounded-xl bg-muted/40 border border-border p-4 text-center mb-4">
          <p className="text-xs text-muted-foreground uppercase tracking-wide mb-2">{t.memberNumber}</p>
          <p className="text-4xl font-mono font-bold tabular-nums h-10" data-testid="member-number">
            {value || <span className="text-muted-foreground/40">••••</span>}
          </p>
        </div>
        {error && (
          <p className="text-xs text-red-600 bg-red-50 border border-red-200 rounded-lg px-3 py-2 mb-3">{error}</p>
        )}
        <div className="grid grid-cols-3 gap-2" dir="ltr">
          {['1', '2', '3', '4', '5', '6', '7', '8', '9'].map(digit)}
          <button onClick={() => change(() => '')} className={HELPER}>{t.clear}</button>
          {digit('0')}
          <button onClick={() => change((v) => v.slice(0, -1))} className={HELPER} aria-label={t.deleteLast}>⌫</button>
        </div>
      </div>
    </Modal>
  );
}
