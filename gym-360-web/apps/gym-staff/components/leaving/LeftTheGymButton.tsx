import { UserMinus } from 'lucide-react';
import { useLeavingText } from '@/lib/leaving-text';

export function LeftTheGymButton({ onClick }: { onClick: () => void }) {
  const t = useLeavingText();
  return (
    <button onClick={onClick} className="inline-flex items-center gap-2 rounded-lg border px-3 py-2 text-sm font-medium text-destructive hover:bg-destructive/10">
      <UserMinus className="h-4 w-4" /> {t.left}
    </button>
  );
}
