import { toast } from 'sonner';
import { Copy, MessageCircle } from 'lucide-react';
import { Modal } from '@gym360/ui';
import { loginMessage, loginWhatsApp, whereToGetAnother, type LoginDetails } from '@/lib/login-details';
import { useLoginText, type LoginText } from '@/lib/login-text';

const ACTION = 'inline-flex items-center gap-2 rounded-lg border px-3 py-2 text-sm font-medium hover:bg-muted';

async function copy(details: LoginDetails, t: LoginText) {
  try {
    await navigator.clipboard.writeText(loginMessage(details));
    toast.success(t.copied);
  } catch {
    // A browser may refuse the clipboard; the details are still on the screen.
    toast.error(t.copyFailed);
  }
}

function Line({ label, value }: { label: string; value: string }) {
  return (
    <p>
      <span className="text-muted-foreground">{label}: </span>
      <span className="select-all font-mono font-semibold" dir="ltr">{value}</span>
    </p>
  );
}

/**
 * Somebody's login details, for the desk to copy or send. A click beside the window does not close
 * it: the password would be gone before it is passed on.
 */
export function LoginDetailsModal({ title, details, onClose }: { title: string; details: LoginDetails | null; onClose: () => void }) {
  const t = useLoginText();
  if (!details) return null;
  const whatsApp = loginWhatsApp(details);
  return (
    <Modal
      open
      onClose={onClose}
      closeOnBackdrop={false}
      title={title}
      size="sm"
      footer={<button onClick={onClose} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90">{t.done}</button>}
    >
      <div className="space-y-3 text-sm">
        <p className="font-medium" dir="auto">{details.name}</p>
        <p>{t.theySignIn(t.apps[details.app])}</p>
        <Line label={t.emailShort} value={details.email} />
        {details.password ? (
          <>
            <Line label={t.password} value={details.password} />
            <p className="font-medium text-amber-800">{t.lost(whereToGetAnother(details.app, t))}</p>
          </>
        ) : (
          <p>{t.current(whereToGetAnother(details.app, t))}</p>
        )}
        {details.memberNumber && <Line label={t.memberNumber} value={details.memberNumber} />}
        <div className="flex flex-wrap gap-2">
          <button onClick={() => copy(details, t)} className={ACTION}><Copy className="h-4 w-4" /> {t.copy}</button>
          {whatsApp && (
            <a href={whatsApp} target="_blank" rel="noreferrer" className={ACTION}><MessageCircle className="h-4 w-4" /> {t.sendWhatsApp}</a>
          )}
        </div>
      </div>
    </Modal>
  );
}
