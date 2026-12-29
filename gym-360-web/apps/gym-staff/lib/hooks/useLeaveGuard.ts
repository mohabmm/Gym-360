import { useCallback, useEffect, useRef } from 'react';

type Click = Pick<MouseEvent, 'button' | 'ctrlKey' | 'metaKey' | 'shiftKey' | 'target'>;

/** Whether a click follows a link in this tab: a new tab leaves the page where it is. */
export function followsLink({ button, ctrlKey, metaKey, shiftKey, target }: Click): boolean {
  const elsewhere = [button !== 0, ctrlKey, metaKey, shiftKey].some(Boolean);
  if (elsewhere) return false;
  const link = (target as Element | null)?.closest?.('a[href]') as HTMLAnchorElement | null | undefined;
  return !!link && link.target !== '_blank';
}

/**
 * While `dirty`, leaving the page (a menu line, a link, closing the tab) asks first: what was typed would be lost.
 * Gives back a way to leave without the question, for after a save.
 */
export function useLeaveGuard(dirty: boolean, question: string) {
  const mayLeave = useRef(false);

  useEffect(() => {
    if (!dirty) return;
    const onClick = (event: MouseEvent) => {
      if (mayLeave.current || !followsLink(event)) return;
      mayLeave.current = window.confirm(question);
      if (mayLeave.current) return;
      event.preventDefault();
      event.stopPropagation();
    };
    const onClose = (event: BeforeUnloadEvent) => {
      if (!mayLeave.current) event.preventDefault();
    };
    // Before Next's own links act on the click.
    document.addEventListener('click', onClick, true);
    window.addEventListener('beforeunload', onClose);
    return () => {
      document.removeEventListener('click', onClick, true);
      window.removeEventListener('beforeunload', onClose);
    };
  }, [dirty, question]);

  return useCallback(() => {
    mayLeave.current = true;
  }, []);
}
