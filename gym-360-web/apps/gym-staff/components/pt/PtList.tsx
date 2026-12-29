import type { ReactNode } from 'react';
import { PtState, PtTable } from './PtTable';

/** What a list says while it is read, when it could not be, and when nobody is on it. */
export interface ListWords {
  failed: string;
  empty: string;
}

interface Read {
  isLoading: boolean;
  isLoadingError: boolean;
}

interface Props<T> {
  read: Read;
  items: T[];
  words: ListWords;
  head: string[];
  children: (item: T) => ReactNode;
}

function stateOf({ isLoading, isLoadingError }: Read, count: number, { failed, empty }: ListWords): string | null {
  if (isLoading) return '…';
  if (isLoadingError) return failed;
  return count === 0 ? empty : null;
}

/** One of the desk's lists: its rows, or in words why there are none. */
export function PtList<T>({ read, items, words, head, children }: Props<T>) {
  const state = stateOf(read, items.length, words);
  return state ? <PtState text={state} /> : <PtTable head={head}>{items.map(children)}</PtTable>;
}
