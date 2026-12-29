'use client';

import { useEffect, useState } from 'react';
import { useSession } from 'next-auth/react';
import { PageHeader, ConfirmModal, westernDigits } from '@gym360/ui';
import { Lock, AlertTriangle, Trash2 } from 'lucide-react';
import { toast } from 'sonner';
import { apiClient } from '@/lib/api-client';
import { apiErrorMessage } from '@/lib/api-error';
import { type KioskText, useKioskText } from '@/lib/check-in-text';

type KioskPinInfo = { isSet: boolean; hash: string | null };

/** What an Arabic keyboard types counts too. */
const digitsOf = (typed: string) => westernDigits(typed).replace(/\D/g, '');

const PIN_RE = /^\d{4,8}$/;

// First validation error for the save form, or null when it can be submitted.
function validatePinForm(f: { current: string; next: string; confirmPin: string; isSet: boolean }, t: KioskText): string | null {
  if (!PIN_RE.test(f.next)) return t.digits;
  if (f.next !== f.confirmPin) return t.notSame;
  if (f.isSet && !PIN_RE.test(f.current)) return t.enterCurrent;
  return null;
}

export default function KioskPinPage() {
  const t = useKioskText();
  const { loadFailed } = t;
  const { data: session } = useSession();
  const gymId = session?.user?.gymId;

  const [loading, setLoading] = useState(true);
  const [isSet, setIsSet] = useState(false);
  const [saving, setSaving] = useState(false);
  const [removing, setRemoving] = useState(false);
  const [current, setCurrent] = useState('');
  const [next, setNext] = useState('');
  const [confirmPin, setConfirmPin] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [showRemoveConfirm, setShowRemoveConfirm] = useState(false);

  useEffect(() => {
    if (!gymId) return;
    (async () => {
      try {
        const res = await apiClient.get(`/gyms/${gymId}/kiosk-pin`);
        const info = (res.data?.data ?? res.data) as KioskPinInfo;
        setIsSet(info.isSet);
      } catch (e: unknown) {
        toast.error(apiErrorMessage(e, loadFailed));
      } finally {
        setLoading(false);
      }
    })();
  }, [gymId, loadFailed]);

  const resetForm = () => {
    setCurrent('');
    setNext('');
    setConfirmPin('');
    setError(null);
  };

  const handleSave = async () => {
    const validationError = validatePinForm({ current, next, confirmPin, isSet }, t);
    setError(validationError);
    if (validationError) return;
    setSaving(true);
    try {
      await apiClient.put(`/gyms/${gymId}/kiosk-pin`, {
        newPin: next,
        currentPin: isSet ? current : undefined,
      });
      setIsSet(true);
      resetForm();
      toast.success(t.saved);
    } catch (e: unknown) {
      setError(apiErrorMessage(e, t.saveFailed));
    } finally {
      setSaving(false);
    }
  };

  const handleRemove = async () => {
    setError(null);
    if (!PIN_RE.test(current)) {
      setError(t.enterToRemove);
      return;
    }
    setShowRemoveConfirm(true);
  };

  const confirmRemove = async () => {
    setShowRemoveConfirm(false);
    setRemoving(true);
    try {
      await apiClient.delete(`/gyms/${gymId}/kiosk-pin`, {
        data: { currentPin: current },
      });
      setIsSet(false);
      resetForm();
      toast.success(t.removed);
    } catch (e: unknown) {
      setError(apiErrorMessage(e, t.removeFailed));
    } finally {
      setRemoving(false);
    }
  };

  if (!gymId) {
    return (
      <div className="space-y-6">
        <PageHeader title={t.title} description={t.description} />
        <p className="text-sm text-muted-foreground">{t.gymFirst}</p>
      </div>
    );
  }

  return (
    <div className="space-y-6">
      <PageHeader
        title={t.title}
        description={t.description}
      />

      <div className="rounded-xl border border-border bg-card p-6 shadow-sm">
        <div className="flex items-start gap-3">
          <Lock size={18} className="mt-0.5 text-primary" />
          <div>
            {loading ? (
              <p className="text-sm text-muted-foreground">{t.loading}</p>
            ) : isSet ? (
              <p className="text-sm">{t.isSet}</p>
            ) : (
              <div className="flex items-start gap-2">
                <AlertTriangle size={16} className="mt-0.5 text-amber-500" />
                <p className="text-sm">
                  {t.notSet}
                </p>
              </div>
            )}
          </div>
        </div>
      </div>

      <div className="rounded-xl border border-border bg-card p-6 shadow-sm">
        <h3 className="font-heading font-semibold text-base mb-4">
          {isSet ? t.change : t.set}
        </h3>

        <div className="space-y-4 max-w-md">
          {isSet && (
            <div>
              <label className="block text-sm font-medium mb-1.5">{t.current}</label>
              <input
                type="password"
                inputMode="numeric"
                maxLength={8}
                value={current}
                onChange={(e) => setCurrent(digitsOf(e.target.value))}
                className="w-full h-10 px-3 rounded-xl border border-border bg-background text-sm focus:outline-none focus:ring-2 focus:ring-primary/30"
              />
            </div>
          )}
          <div>
            <label className="block text-sm font-medium mb-1.5">{t.next}</label>
            <input
              type="password"
              inputMode="numeric"
              maxLength={8}
              value={next}
              onChange={(e) => setNext(digitsOf(e.target.value))}
              className="w-full h-10 px-3 rounded-xl border border-border bg-background text-sm focus:outline-none focus:ring-2 focus:ring-primary/30"
            />
          </div>
          <div>
            <label className="block text-sm font-medium mb-1.5">{t.confirm}</label>
            <input
              type="password"
              inputMode="numeric"
              maxLength={8}
              value={confirmPin}
              onChange={(e) => setConfirmPin(digitsOf(e.target.value))}
              className="w-full h-10 px-3 rounded-xl border border-border bg-background text-sm focus:outline-none focus:ring-2 focus:ring-primary/30"
            />
          </div>

          {error && <p className="text-sm text-destructive">{error}</p>}

          <button
            type="button"
            disabled={saving || loading || !next || !PIN_RE.test(next) || next !== confirmPin}
            onClick={handleSave}
            className="inline-flex items-center gap-2 h-10 px-5 rounded-xl bg-primary text-primary-foreground font-medium text-sm hover:bg-primary/90 transition-colors disabled:opacity-50"
          >
            {saving ? t.saving : t.save}
          </button>
        </div>
      </div>

      {isSet && (
        <div className="rounded-xl border border-destructive/30 bg-destructive/5 p-6 shadow-sm">
          <h3 className="font-heading font-semibold text-base mb-2 flex items-center gap-2 text-destructive">
            <Trash2 size={16} /> {t.remove}
          </h3>
          <p className="text-sm text-muted-foreground mb-4">
            {t.removeHint}
          </p>
          <button
            type="button"
            disabled={removing || !current}
            onClick={handleRemove}
            className="inline-flex items-center gap-2 h-10 px-5 rounded-xl border border-destructive text-destructive font-medium text-sm hover:bg-destructive/10 transition-colors disabled:opacity-50"
          >
            {removing ? t.removing : t.remove}
          </button>
        </div>
      )}

      <ConfirmModal
        open={showRemoveConfirm}
        onClose={() => setShowRemoveConfirm(false)}
        onConfirm={confirmRemove}
        title={t.removeTitle}
        description={t.removeQuestion}
        confirmLabel={t.yesRemove}
        variant="danger"
      />
    </div>
  );
}
