import { useCorrectionText } from '@/lib/corrections-text';
import { correctionLines, type CorrectablePackage } from '@/lib/package-corrections';

/** What was put right on a package, always on it: the cancelled rest or the corrected price. */
export function CorrectionLines({ pkg }: { pkg: CorrectablePackage }) {
  const lines = correctionLines(pkg, useCorrectionText());
  if (lines.length === 0) return null;
  return (
    <div className="mt-2 text-xs text-muted-foreground">
      {lines.map((text, i) => <p key={text} className={i === 0 ? 'font-semibold text-amber-700 dark:text-amber-300' : ''}>{text}</p>)}
    </div>
  );
}
