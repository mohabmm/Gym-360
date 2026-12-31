'use client';

import { useEffect, useRef, type KeyboardEvent, type ReactNode, type RefObject } from 'react';
import { uiText } from '../lib/ui-text';
import { cn } from '../lib/utils';
import { X } from 'lucide-react';

interface ModalProps {
  open: boolean;
  onClose: () => void;
  title: string;
  description?: string;
  children: ReactNode;
  footer?: ReactNode;
  size?: 'sm' | 'md' | 'lg' | 'xl' | 'full';
  className?: string;
  /** False when a stray click beside the window, or Escape, must not lose what it shows. */
  closeOnBackdrop?: boolean;
}

const sizeClasses: Record<string, string> = {
  sm: 'max-w-md',
  md: 'max-w-lg',
  lg: 'max-w-2xl',
  xl: 'max-w-4xl',
  full: 'max-w-6xl',
};

const TYPED_IN = 'input:not([type=checkbox]):not([type=radio]):not([type=hidden]):not([disabled]), textarea:not([disabled])';

/** Enter in a box does what the window's own button does: the last of its footer, when that is not only a way out. */
export function pressMainButton(event: KeyboardEvent<HTMLElement>, footer: HTMLElement | null) {
  if (event.key !== 'Enter' || !(event.target as Element).matches('input:not([type=checkbox])')) return;
  if (event.nativeEvent.isComposing) return;
  const buttons = footer?.querySelectorAll('button') ?? [];
  if (buttons.length < 2) return;
  event.preventDefault();
  buttons[buttons.length - 1]?.click();
}

/**
 * Leaving by accident: a click beside the window, or Escape. With something typed it asks first; the window's own
 * buttons and its cross close at once.
 */
function useSafeClose(frame: RefObject<HTMLDivElement>, onClose: () => void, allowed: boolean) {
  const { loseTyped } = uiText.use();
  const typed = useRef(false);
  const nothingIsLost = () => !typed.current || window.confirm(loseTyped);
  const leave = () => {
    if (allowed && nothingIsLost()) onClose();
  };
  const latest = useRef(leave);
  latest.current = leave;

  useEffect(() => {
    const boxes = frame.current?.querySelectorAll<HTMLElement>(TYPED_IN);
    boxes?.[0]?.focus();
    const onKey = (event: globalThis.KeyboardEvent) => {
      if (event.key === 'Escape' && !event.defaultPrevented) latest.current();
    };
    document.addEventListener('keydown', onKey);
    return () => document.removeEventListener('keydown', onKey);
  }, [frame]);

  return { leave, somethingTyped: () => { typed.current = true; } };
}

function Header({ title, description, onClose }: Pick<ModalProps, 'title' | 'description' | 'onClose'>) {
  const t = uiText.use();
  return (
    <div className="flex items-start justify-between gap-3 p-4 sm:p-6 border-b shrink-0">
      <div>
        <h2 className="text-lg font-semibold">{title}</h2>
        {description && <p className="mt-1 text-sm text-muted-foreground">{description}</p>}
      </div>
      <button
        type="button"
        onClick={onClose}
        aria-label={t.close}
        className="rounded-lg p-1.5 text-muted-foreground hover:text-foreground hover:bg-muted transition-colors"
      >
        <X className="h-4 w-4" />
      </button>
    </div>
  );
}

function OpenModal({ onClose, title, description, children, footer, size = 'md', className, closeOnBackdrop = true }: Omit<ModalProps, 'open'>) {
  const frame = useRef<HTMLDivElement>(null);
  const foot = useRef<HTMLDivElement>(null);
  const { leave, somethingTyped } = useSafeClose(frame, onClose, closeOnBackdrop);

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center pt-[var(--net-line,0px)]">
      <div className="fixed inset-0 bg-black/50 backdrop-blur-sm" onClick={leave} />
      <div
        ref={frame}
        role="dialog"
        aria-modal="true"
        aria-label={title}
        className={cn(
          // Its words start where the page's do, wherever on the page the window was opened from.
          'relative z-50 w-full text-start whitespace-normal rounded-xl bg-card border shadow-2xl mx-4 max-h-[calc(90vh-var(--net-line,0px))] flex flex-col animate-in fade-in-0 zoom-in-95',
          sizeClasses[size],
          className
        )}
      >
        <Header title={title} description={description} onClose={onClose} />
        <div className="flex-1 overflow-y-auto p-4 sm:p-6" onInput={somethingTyped} onKeyDown={(event) => pressMainButton(event, foot.current)}>{children}</div>
        {footer && <div ref={foot} className="flex flex-wrap items-center justify-end gap-3 p-4 sm:p-6 border-t shrink-0">{footer}</div>}
      </div>
    </div>
  );
}

export function Modal({ open, ...window }: ModalProps) {
  return open ? <OpenModal {...window} /> : null;
}
