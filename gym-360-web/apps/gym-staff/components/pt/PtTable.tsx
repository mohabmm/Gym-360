import { Children, createContext, useContext, type ReactNode } from 'react';
import { cn } from '@gym360/ui';

const Heads = createContext<string[]>([]);
/** The heading of the column a cell stands in, given by its row. */
const Head = createContext<string | undefined>(undefined);

/** A list in the dashboard card style. On a phone every row is a card with its buttons in it: nothing hides beside the screen. */
export function PtTable({ head, children }: { head: string[]; children: ReactNode }) {
  return (
    <Heads.Provider value={head}>
      <div className="rounded-xl border bg-card shadow-sm md:overflow-x-auto">
        <table role="table" className="block w-full text-sm md:table">
          <thead className="hidden border-b bg-muted/40 text-muted-foreground md:table-header-group">
            <tr>
              {head.map((h, i) => (
                <th key={i} className="px-4 py-3 text-start font-medium">{h}</th>
              ))}
            </tr>
          </thead>
          <tbody role="rowgroup" className="block divide-y md:table-row-group">{children}</tbody>
        </table>
      </div>
    </Heads.Provider>
  );
}

/** One row; on a phone its first cell is the card's title and the others say their heading. */
export function PtRow({ children }: { children: ReactNode }) {
  const [, ...heads] = useContext(Heads);
  const [title, ...cells] = Children.toArray(children);
  return (
    <tr role="row" className="block space-y-2 p-4 hover:bg-muted/50 md:table-row">
      {title}
      {cells.map((cell, i) => <Head.Provider key={i} value={heads[i] || undefined}>{cell}</Head.Provider>)}
    </tr>
  );
}

interface PtCellProps {
  children: ReactNode;
  className?: string;
}

const LABEL = 'before:w-28 before:shrink-0 before:text-xs before:text-muted-foreground before:content-[attr(data-label)] md:before:hidden';

export function PtCell({ children, className }: PtCellProps) {
  const label = useContext(Head);
  return (
    <td role="cell" data-label={label} className={cn('flex flex-wrap items-baseline gap-x-2 md:table-cell md:px-4 md:py-3', label && LABEL, className)}>
      {children}
    </td>
  );
}

/** The last cell of a row: what can be done, side by side, and never outside the screen. */
export function PtActions({ children, className }: PtCellProps) {
  return (
    <PtCell className={className}>
      <div className="flex flex-wrap items-center gap-x-4 gap-y-2 md:justify-end">{children}</div>
    </PtCell>
  );
}

/** Who the row is about: their name and, under it, their phone. */
export function PtPerson({ name, phone }: { name: ReactNode; phone?: string | null }) {
  return (
    <PtCell className="font-medium">
      {name}
      {phone && <span className="block w-full text-xs font-normal text-muted-foreground"><bdi dir="ltr">{phone}</bdi></span>}
    </PtCell>
  );
}

export function PtState({ text }: { text: string }) {
  return (
    <div className="rounded-xl border bg-card p-8 text-center shadow-sm">
      <p className="text-sm text-muted-foreground">{text}</p>
    </div>
  );
}
