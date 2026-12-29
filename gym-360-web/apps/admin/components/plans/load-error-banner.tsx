import { AlertCircle } from 'lucide-react';
import { useAdminText } from '@/lib/admin-text';

/** Something could not be read from the server. Shown instead of the empty list or the zeros it would look like. */
export function LoadErrorBanner({ message, onRetry }: { message: string; onRetry?: () => void }) {
  const t = useAdminText();
  return (
    <div role="alert" className="flex items-center gap-3 rounded-xl border border-red-200 bg-red-50 px-4 py-4 dark:border-red-800 dark:bg-red-950/20">
      <AlertCircle className="h-5 w-5 text-red-500 shrink-0" />
      <p className="text-sm text-red-700 dark:text-red-400">{message}</p>
      {onRetry && (
        <button onClick={onRetry} className="ms-auto text-sm font-medium text-red-700 underline dark:text-red-400">
          {t.tryAgain}
        </button>
      )}
    </div>
  );
}
