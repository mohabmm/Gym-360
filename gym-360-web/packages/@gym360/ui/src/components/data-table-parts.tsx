'use client';

import type { ReactNode } from 'react';
import { flexRender, type Cell, type Header, type Row, type Table } from '@tanstack/react-table';
import { uiText } from '../lib/ui-text';
import { cn } from '../lib/utils';
import { ChevronUp, ChevronDown, ChevronsUpDown, ChevronLeft, ChevronRight, Download } from 'lucide-react';

const TOOLBAR_BUTTON = 'inline-flex items-center gap-1.5 rounded-lg border bg-background px-3 py-1.5 text-xs font-medium hover:bg-accent';
const PAGE_BUTTON = 'inline-flex h-8 w-8 items-center justify-center rounded-lg border bg-background hover:bg-accent disabled:opacity-50';

/** The column of a row's buttons: a wide table slides under it, so they are always in sight. */
const ACTIONS = 'actions';
const ALWAYS_IN_SIGHT = 'sticky end-0 z-10 bg-card shadow-[0_0_8px_rgba(0,0,0,0.08)]';

interface DataTableToolbarProps<TData> {
  table: Table<TData>;
  searchPlaceholder: string;
  search: { value: string; onChange: (value: string) => void };
  toolbar?: ReactNode;
  enableExport: boolean;
  exportLabel: string;
  onExport: () => void;
}

export function DataTableToolbar<TData>({
  table,
  searchPlaceholder,
  search,
  toolbar,
  enableExport,
  exportLabel,
  onExport,
}: DataTableToolbarProps<TData>) {
  return (
    <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between sm:gap-4">
      <div className="flex flex-1 items-center gap-2">
        <input
          type="text"
          placeholder={searchPlaceholder}
          value={search.value}
          onChange={(e) => search.onChange(e.target.value)}
          className="h-9 w-full max-w-sm rounded-lg border border-input bg-background px-3 py-1 text-sm shadow-sm placeholder:text-muted-foreground focus-visible:outline-none focus-visible:ring-1 focus-visible:ring-ring"
        />
        {toolbar}
      </div>
      <div className="flex items-center gap-2">
        {enableExport && (
          <button className={TOOLBAR_BUTTON} onClick={onExport}>
            <Download className="h-3.5 w-3.5" />
            {exportLabel}
          </button>
        )}
      </div>
    </div>
  );
}

function SortIcon({ direction }: { direction: false | 'asc' | 'desc' }) {
  if (direction === 'asc') return <ChevronUp className="h-3.5 w-3.5" />;
  if (direction === 'desc') return <ChevronDown className="h-3.5 w-3.5" />;
  return <ChevronsUpDown className="h-3.5 w-3.5" />;
}

function HeaderCell<TData>({ header }: { header: Header<TData, unknown> }) {
  const canSort = header.column.getCanSort();
  return (
    <th
      className={cn(
        'h-10 px-4 text-start font-semibold text-muted-foreground whitespace-nowrap',
        canSort && 'cursor-pointer select-none hover:text-foreground',
        header.column.id === ACTIONS && ALWAYS_IN_SIGHT
      )}
      onClick={header.column.getToggleSortingHandler()}
    >
      <div className="flex items-center gap-1.5">
        {header.isPlaceholder ? null : flexRender(header.column.columnDef.header, header.getContext())}
        {canSort && (
          <span className="text-muted-foreground/60">
            <SortIcon direction={header.column.getIsSorted()} />
          </span>
        )}
      </div>
    </th>
  );
}

interface BodyStateProps<TData> {
  rows: Row<TData>[];
  isLoading: boolean;
  pageSize: number;
  columnCount: number;
  emptyMessage: string;
  onRowClick?: (row: TData) => void;
}

function DesktopBody<TData>({ rows, isLoading, pageSize, columnCount, emptyMessage, onRowClick }: BodyStateProps<TData>) {
  if (isLoading) {
    return (
      <>
        {Array.from({ length: pageSize }).map((_, i) => (
          <tr key={`skeleton-${i}`} className="border-b">
            {Array.from({ length: columnCount }).map((_, j) => (
              <td key={`skeleton-${i}-${j}`} className="px-4 py-3">
                <div className="h-4 w-full animate-pulse rounded bg-muted" />
              </td>
            ))}
          </tr>
        ))}
      </>
    );
  }
  if (rows.length === 0) {
    return (
      <tr>
        <td colSpan={columnCount} className="h-32 text-center text-muted-foreground">
          {emptyMessage}
        </td>
      </tr>
    );
  }
  return (
    <>
      {rows.map((row, index) => (
        <tr
          key={row.id}
          className={cn(
            'border-b transition-colors',
            index % 2 === 1 && 'bg-muted/20',
            onRowClick && 'cursor-pointer hover:bg-muted/50'
          )}
          onClick={() => onRowClick?.(row.original)}
        >
          {row.getVisibleCells().map((cell) => (
            <td key={cell.id} className={cn('px-4 py-3 whitespace-nowrap', cell.column.id === ACTIONS && ALWAYS_IN_SIGHT)}>
              {flexRender(cell.column.columnDef.cell, cell.getContext())}
            </td>
          ))}
        </tr>
      ))}
    </>
  );
}

/** Desktop table (md and up) — rendered first so .first() locator matches visible row */
export function DesktopTable<TData>({ table, ...bodyProps }: BodyStateProps<TData> & { table: Table<TData> }) {
  return (
    <div className="hidden md:block rounded-xl border bg-card shadow-sm overflow-hidden">
      <div className="overflow-x-auto">
        <table className="w-full text-sm">
          <thead>
            {table.getHeaderGroups().map((headerGroup) => (
              <tr key={headerGroup.id} className="border-b bg-muted/50">
                {headerGroup.headers.map((header) => (
                  <HeaderCell key={header.id} header={header} />
                ))}
              </tr>
            ))}
          </thead>
          <tbody>
            <DesktopBody {...bodyProps} />
          </tbody>
        </table>
      </div>
    </div>
  );
}

function headerLabel<TData>(table: Table<TData>, columnId: string): ReactNode {
  const h = table
    .getHeaderGroups()
    .flatMap((g) => g.headers)
    .find((hh) => hh.column.id === columnId);
  if (!h || h.isPlaceholder) return columnId;
  return flexRender(h.column.columnDef.header, h.getContext());
}

interface MobileRowProps<TData> {
  table: Table<TData>;
  row: Row<TData>;
  onRowClick?: (row: TData) => void;
}

function MobileValue<TData>({ table, cell }: { table: Table<TData>; cell: Cell<TData, unknown> }) {
  const value = flexRender(cell.column.columnDef.cell, cell.getContext());
  if (cell.column.id === ACTIONS) return <div className="col-span-2 flex flex-wrap pt-1">{value}</div>;
  return (
    <div className="min-w-0">
      <dt className="truncate font-medium uppercase tracking-wide text-muted-foreground">
        {headerLabel(table, cell.column.id)}
      </dt>
      <dd className="mt-0.5 truncate text-foreground">{value}</dd>
    </div>
  );
}

/** Default mobile layout: first visible cell as title, remaining cells as label/value pairs, the buttons on a line of their own. */
function DefaultMobileCard<TData>({ table, row, onRowClick }: MobileRowProps<TData>) {
  const [primary, ...rest] = row.getVisibleCells();
  return (
    <div
      role={onRowClick ? 'button' : undefined}
      tabIndex={onRowClick ? 0 : undefined}
      onClick={() => onRowClick?.(row.original)}
      className={cn(
        'rounded-xl border bg-card p-4 shadow-sm transition-colors',
        onRowClick && 'cursor-pointer hover:bg-muted/40',
      )}
    >
      {primary && (
        <div className="text-sm font-semibold text-foreground">
          {flexRender(primary.column.columnDef.cell, primary.getContext())}
        </div>
      )}
      {rest.length > 0 && (
        <dl className="mt-3 grid grid-cols-2 gap-x-4 gap-y-2 text-xs">
          {rest.map((cell) => <MobileValue key={cell.id} table={table} cell={cell} />)}
        </dl>
      )}
    </div>
  );
}

function MobileSkeletons({ count }: { count: number }) {
  return (
    <>
      {Array.from({ length: count }).map((_, i) => (
        <div key={`m-skel-${i}`} className="rounded-xl border bg-card p-4 shadow-sm">
          <div className="h-4 w-2/3 animate-pulse rounded bg-muted" />
          <div className="mt-3 space-y-2">
            <div className="h-3 w-full animate-pulse rounded bg-muted" />
            <div className="h-3 w-5/6 animate-pulse rounded bg-muted" />
          </div>
        </div>
      ))}
    </>
  );
}

interface MobileCardsProps<TData> extends Omit<BodyStateProps<TData>, 'columnCount'> {
  table: Table<TData>;
}

/** Mobile: stacked cards (shown below md) */
export function MobileCards<TData>(props: MobileCardsProps<TData>) {
  const { table, rows, isLoading, pageSize, emptyMessage, onRowClick } = props;
  if (isLoading) {
    return (
      <div className="md:hidden space-y-2">
        <MobileSkeletons count={Math.min(pageSize, 6)} />
      </div>
    );
  }
  if (rows.length === 0) {
    return (
      <div className="md:hidden space-y-2">
        <div className="rounded-xl border bg-card p-8 text-center text-sm text-muted-foreground shadow-sm">
          {emptyMessage}
        </div>
      </div>
    );
  }
  return (
    <div className="md:hidden space-y-2">
      {rows.map((row) => <DefaultMobileCard key={row.id} table={table} row={row} onRowClick={onRowClick} />)}
    </div>
  );
}

export function DataTablePagination<TData>({ table, shown, total }: { table: Table<TData>; shown: number; total: number }) {
  const t = uiText.use();
  return (
    <div className="flex flex-col items-start justify-between gap-2 text-sm text-muted-foreground sm:flex-row sm:items-center">
      <p>
        {t.showing(shown, total)}
      </p>
      <div className="flex items-center gap-2">
        <button aria-label={t.previousPage} className={PAGE_BUTTON} onClick={() => table.previousPage()} disabled={!table.getCanPreviousPage()}>
          <ChevronLeft className="h-4 w-4 rtl:rotate-180" />
        </button>
        <span className="text-sm font-medium">
          {t.pageOf(table.getState().pagination.pageIndex + 1, Math.max(table.getPageCount(), 1))}
        </span>
        <button aria-label={t.nextPage} className={PAGE_BUTTON} onClick={() => table.nextPage()} disabled={!table.getCanNextPage()}>
          <ChevronRight className="h-4 w-4 rtl:rotate-180" />
        </button>
      </div>
    </div>
  );
}
