import { ChevronLeft, ChevronRight } from 'lucide-react';
import { uiText } from '@gym360/ui';

/** The part of a long list that is on screen. */
export interface PageOf<T> {
  rows: T[];
  page: number;
  pages: number;
  total: number;
}

/** `page` of the list; one past its end (the list became shorter) is its last page. */
export function pageOf<T>(list: T[], { page, size }: { page: number; size: number }): PageOf<T> {
  const pages = Math.max(1, Math.ceil(list.length / size));
  const now = Math.min(page, pages);
  return { rows: list.slice((now - 1) * size, now * size), page: now, pages, total: list.length };
}

const TURN = 'inline-flex h-9 w-9 items-center justify-center rounded-lg border bg-background hover:bg-accent disabled:opacity-50';

/** Turns the pages of a list; nothing under one that fits on a single page. */
export function Pages({ of: { rows, page, pages, total }, onTurn }: { of: PageOf<unknown>; onTurn: (page: number) => void }) {
  const t = uiText.use();
  if (pages === 1) return null;
  return (
    <div className="mt-3 flex flex-wrap items-center justify-between gap-2 text-sm text-muted-foreground">
      <p>{t.showing(rows.length, total)}</p>
      <div className="flex items-center gap-2">
        <button type="button" aria-label={t.previousPage} className={TURN} disabled={page === 1} onClick={() => onTurn(page - 1)}>
          <ChevronLeft className="h-4 w-4 rtl:rotate-180" />
        </button>
        <span className="font-medium">{t.pageOf(page, pages)}</span>
        <button type="button" aria-label={t.nextPage} className={TURN} disabled={page === pages} onClick={() => onTurn(page + 1)}>
          <ChevronRight className="h-4 w-4 rtl:rotate-180" />
        </button>
      </div>
    </div>
  );
}
