type Cell = string | number | null | undefined;

/** Excel runs a cell that starts like this as a formula, even when it is somebody's name. A phone (+20 10…) is fine. */
const FORMULA = /^[=@\t\r]|^[+-](?![\d ().-]+$)/;

const quote = (cell: Cell) => {
  const raw = String(cell ?? '');
  const text = typeof cell === 'string' && FORMULA.test(raw) ? `'${raw}` : raw;
  return /[",\r\n]/.test(text) ? `"${text.replace(/"/g, '""')}"` : text;
};

/** Spreadsheet text. The leading mark makes Excel read Arabic names as Arabic. */
export function toCsv(rows: Cell[][]): string {
  return `\uFEFF${rows.map((row) => row.map(quote).join(',')).join('\n')}`;
}

export function downloadCsv(fileName: string, rows: Cell[][]): void {
  const url = URL.createObjectURL(new Blob([toCsv(rows)], { type: 'text/csv;charset=utf-8;' }));
  const a = document.createElement('a');
  a.href = url;
  a.download = fileName;
  a.click();
  URL.revokeObjectURL(url);
}
