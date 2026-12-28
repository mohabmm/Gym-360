import { toast } from 'sonner';
import { Copy, MessageCircle } from 'lucide-react';
import { Modal } from '@gym360/ui';
import { appName, canGetAnother, loginMessage, loginWhatsApp, type LoginDetails } from '@/lib/login-details';

const ACTION = 'inline-flex items-center gap-2 rounded-lg border px-3 py-2 text-sm font-medium hover:bg-muted';

async function copy(details: LoginDetails) {
  try {
    await navigator.clipboard.writeText(loginMessage(details));
    toast.success('Login details copied.');
  } catch {
    // A browser may refuse the clipboard; the details are still on the screen.
    toast.error('Could not copy. Write the details down instead.');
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
  if (!details) return null;
  const whatsApp = loginWhatsApp(details);
  return (
    <Modal
      open
      onClose={onClose}
      closeOnBackdrop={false}
      title={title}
      size="sm"
      footer={<button onClick={onClose} className="rounded-lg bg-primary px-4 py-2 text-sm font-medium text-white hover:bg-primary/90">Done</button>}
    >
      <div className="space-y-3 text-sm">
        <p className="font-medium">{details.name}</p>
        <p>They sign in to the {appName(details.app)} with:</p>
        <Line label="Email" value={details.email} />
        {details.password ? (
          <>
            <Line label="Password" value={details.password} />
            <p className="font-medium text-amber-800">Copy it or send it now.{canGetAnother(details.app) && ' If it is lost, make a new one from their page.'}</p>
          </>
        ) : (
          <p>Their current password.{canGetAnother(details.app) && ' If they forgot it, use "New password" next to their name.'}</p>
        )}
        {details.memberNumber && <Line label="Member number" value={details.memberNumber} />}
        <div className="flex flex-wrap gap-2">
          <button onClick={() => copy(details)} className={ACTION}><Copy className="h-4 w-4" /> Copy</button>
          {whatsApp && (
            <a href={whatsApp} target="_blank" rel="noreferrer" className={ACTION}><MessageCircle className="h-4 w-4" /> Send on WhatsApp</a>
          )}
        </div>
      </div>
    </Modal>
  );
}
