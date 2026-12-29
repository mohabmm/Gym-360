'use client';

import { useState, useEffect, type ReactNode } from 'react';
import {
  useReactTable,
  getCoreRowModel,
  getSortedRowModel,
  getFilteredRowModel,
  getPaginationRowModel,
  type ColumnDef,
  type SortingState,
  type ColumnFiltersState,
  type PaginationState,
} from '@tanstack/react-table';
import { uiText } from '../lib/ui-text';
import { cn } from '../lib/utils';
import { DataTablePagination, DataTableToolbar, DesktopTable, MobileCards } from './data-table-parts';
import { displayedRowCount, exportRowsToCsv, searchBinding, serverPageCount } from './data-table-utils';

interface DataTableProps<TData> {
  data: TData[];
  columns: ColumnDef<TData, unknown>[];
  searchPlaceholder?: string;
  searchColumn?: string;
  pageSize?: number;
  enableExport?: boolean;
  /** Where the list is longer than this page: how the whole of it is saved, and what the button says. */
  onExport?: () => void;
  exportLabel?: string;
  onRowClick?: (row: TData) => void;
  emptyMessage?: string;
  className?: string;
  toolbar?: ReactNode;
  isLoading?: boolean;
  totalCount?: number;
  serverSidePagination?: boolean;
  onPageChange?: (page: number) => void;
  /**
   * Server-side search. When provided, the search box becomes controlled and
   * reports the term to the parent (which fetches + debounces) instead of
   * filtering the loaded rows client-side. Pair with `serverSidePagination`
   * + `totalCount` so search spans the whole dataset, not just one page.
   */
  onSearchChange?: (term: string) => void;
  searchValue?: string;
  /**
   * Controlled current page (1-based) for `serverSidePagination`. Lets the parent
   * own paging so changing search/filters can reset to page 1 without remounting.
   */
  page?: number;
}

interface TableStateOptions<TData> {
  data: TData[];
  columns: ColumnDef<TData, unknown>[];
  pageSize: number;
  totalCount?: number;
  serverSidePagination: boolean;
  onPageChange?: (page: number) => void;
  page?: number;
}

/** In server mode the parent owns the current page (so a search/filter change can jump back to page 1). */
function useControlledPageIndex(
  serverSidePagination: boolean,
  page: number | undefined,
  pagination: PaginationState,
  setPagination: (updater: (prev: PaginationState) => PaginationState) => void,
) {
  // Mirror the parent's page into the table's internal pagination state.
  const controlledPageIndex = serverSidePagination && page ? page - 1 : undefined;
  useEffect(() => {
    if (controlledPageIndex !== undefined && controlledPageIndex !== pagination.pageIndex) {
      setPagination((prev) => ({ ...prev, pageIndex: controlledPageIndex }));
    }
  }, [controlledPageIndex, pagination.pageIndex]);
}

function useDataTableState<TData>({
  data,
  columns,
  pageSize,
  totalCount,
  serverSidePagination,
  onPageChange,
  page,
}: TableStateOptions<TData>) {
  const [sorting, setSorting] = useState<SortingState>([]);
  const [columnFilters, setColumnFilters] = useState<ColumnFiltersState>([]);
  const [pagination, setPagination] = useState<PaginationState>({ pageIndex: 0, pageSize });
  const [globalFilter, setGlobalFilter] = useState('');

  useControlledPageIndex(serverSidePagination, page, pagination, setPagination);

  const clientModel = <T,>(model: T) => (serverSidePagination ? undefined : model);

  const table = useReactTable({
    data,
    columns,
    state: {
      sorting,
      columnFilters,
      pagination,
      globalFilter,
    },
    // One page of a longer list cannot be sorted here, so its headings do not offer to.
    enableSorting: !serverSidePagination,
    onSortingChange: setSorting,
    onColumnFiltersChange: setColumnFilters,
    onPaginationChange: (updater) => {
      setPagination(updater);
      if (onPageChange && typeof updater === 'function') {
        onPageChange(updater(pagination).pageIndex + 1);
      }
    },
    onGlobalFilterChange: setGlobalFilter,
    getCoreRowModel: getCoreRowModel(),
    getSortedRowModel: clientModel(getSortedRowModel()),
    getFilteredRowModel: clientModel(getFilteredRowModel()),
    getPaginationRowModel: clientModel(getPaginationRowModel()),
    manualPagination: serverSidePagination,
    pageCount: serverPageCount(serverSidePagination, totalCount, pageSize),
  });

  return { table, columnFilters, setColumnFilters, globalFilter, setGlobalFilter };
}

export function DataTable<TData>({
  data,
  columns,
  searchPlaceholder,
  searchColumn,
  pageSize = 10,
  enableExport = false,
  onExport,
  exportLabel,
  onRowClick,
  emptyMessage,
  className,
  toolbar,
  isLoading = false,
  totalCount,
  serverSidePagination = false,
  onPageChange,
  onSearchChange,
  searchValue,
  page,
}: DataTableProps<TData>) {
  const t = uiText.use();
  const { table, ...filters } = useDataTableState({
    data,
    columns,
    pageSize,
    totalCount,
    serverSidePagination,
    onPageChange,
    page,
  });
  const rows = table.getRowModel().rows;
  const search = searchBinding({ onSearchChange, searchValue, searchColumn, ...filters });
  const bodyProps = { rows, isLoading, pageSize, emptyMessage: emptyMessage ?? t.noData, onRowClick };

  return (
    <div className={cn('space-y-4', className)}>
      {/* Toolbar */}
      <DataTableToolbar
        table={table}
        searchPlaceholder={searchPlaceholder ?? t.search}
        search={search}
        toolbar={toolbar}
        enableExport={enableExport}
        exportLabel={exportLabel ?? (serverSidePagination ? t.exportPage : t.exportAll)}
        onExport={onExport ?? (() => exportRowsToCsv(table))}
      />

      <DesktopTable table={table} columnCount={columns.length} {...bodyProps} />

      <MobileCards table={table} {...bodyProps} />

      {/* Pagination */}
      <DataTablePagination
        table={table}
        shown={rows.length}
        total={displayedRowCount(table, serverSidePagination, totalCount, data.length)}
      />
    </div>
  );
}
