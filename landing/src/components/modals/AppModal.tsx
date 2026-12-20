'use client';

import { useEffect, useRef } from 'react';
import { createPortal } from 'react-dom';
import type { LucideIcon } from 'lucide-react';

interface AppModalProps {
  isOpen: boolean;
  onClose: () => void;
  title?: string;
  icon?: LucideIcon;
  children?: React.ReactNode;
  labelledBy?: string;
  size?: 'md' | 'lg';
  maxWidth?: string;
  contentClassName?: string;
  panelClassName?: string;
  headerClassName?: string;
}

export function AppModal({
  isOpen,
  onClose,
  title,
  icon: Icon,
  children,
  labelledBy = 'app-modal-title',
  size = 'md',
  maxWidth,
  contentClassName = '',
  panelClassName = 'border-neutral-200 bg-white text-neutral-900',
  headerClassName = 'bg-white/95 text-neutral-950',
}: AppModalProps) {
  const dialogRef = useRef<HTMLDialogElement>(null);

  useEffect(() => {
    const dialog = dialogRef.current;
    if (!isOpen || !dialog) return;
    const opener = document.activeElement instanceof HTMLElement ? document.activeElement : null;
    dialog.showModal();
    return () => {
      dialog.close();
      opener?.focus({ preventScroll: true });
    };
  }, [isOpen]);

  if (!isOpen || typeof document === 'undefined') return null;

  return createPortal(
    <dialog
      ref={dialogRef}
      aria-labelledby={title ? labelledBy : undefined}
      aria-label={title ? undefined : 'JourneySync dialog'}
      data-clarity-mask="true"
      className={`app-modal-shell m-auto overflow-hidden rounded-2xl border ${panelClassName}`}
      style={{ maxWidth: maxWidth ?? (size === 'lg' ? '48rem' : '28rem') }}
      onCancel={(event) => { event.preventDefault(); onClose(); }}
      onClick={(event) => {
        if (event.target !== event.currentTarget) return;
        const bounds = event.currentTarget.getBoundingClientRect();
        if (event.clientX < bounds.left || event.clientX > bounds.right ||
            event.clientY < bounds.top || event.clientY > bounds.bottom) onClose();
      }}
    >
      <div className="flex min-h-0 max-h-[inherit] flex-col">
        <header className={`flex shrink-0 items-center gap-3 border-b px-5 py-4 sm:px-6 ${headerClassName}`}>
          {Icon && <Icon size={20} aria-hidden="true" />}
          {title && <h2 id={labelledBy} className="min-w-0 font-display text-xl font-bold">{title}</h2>}
          <button type="button" onClick={onClose} aria-label="Close modal"
            className="ml-auto grid size-11 shrink-0 place-items-center rounded-full border border-white/15 bg-white/5">
            <span className="material-symbols-outlined" aria-hidden="true">close</span>
          </button>
        </header>
        <div className={`app-modal-scroll min-h-0 overflow-y-auto p-5 sm:p-6 ${contentClassName}`}>
          {children}
        </div>
      </div>
    </dialog>,
    document.body,
  );
}
