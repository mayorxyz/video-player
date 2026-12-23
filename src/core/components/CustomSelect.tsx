import { useCallback, useEffect, useLayoutEffect, useRef, useState } from 'react';
import { createPortal } from 'react-dom';
import { Check, ChevronDown } from 'lucide-react';

export interface SelectOption<T extends string | number = string> {
  value: T;
  label: string;
  description?: string;
}

interface CustomSelectProps<T extends string | number = string> {
  value: T;
  options: SelectOption<T>[];
  onChange: (value: T) => void;
  ariaLabel?: string;
  placeholder?: string;
  align?: 'left' | 'right';
  size?: 'sm' | 'md';
  mono?: boolean;
  icon?: React.ReactNode;
  className?: string;
  menuClassName?: string;
}

const VIEWPORT_MARGIN = 12;

export function CustomSelect<T extends string | number = string>({
  value,
  options,
  onChange,
  ariaLabel,
  placeholder = 'Select…',
  align = 'right',
  size = 'sm',
  mono = false,
  icon,
  className = '',
  menuClassName = '',
}: CustomSelectProps<T>) {
  const [open, setOpen] = useState(false);
  const [activeIndex, setActiveIndex] = useState<number>(() =>
    Math.max(0, options.findIndex((o) => o.value === value))
  );
  const [menuStyle, setMenuStyle] = useState<React.CSSProperties>({
    position: 'fixed',
    top: -9999,
    left: -9999,
    visibility: 'hidden',
  });
  const triggerRef = useRef<HTMLButtonElement>(null);
  const menuRef = useRef<HTMLDivElement>(null);

  const selected = options.find((o) => o.value === value);

  const reposition = useCallback(() => {
    const trigger = triggerRef.current;
    const menu = menuRef.current;
    if (!trigger || !menu) return;

    const triggerRect = trigger.getBoundingClientRect();
    const vw = window.innerWidth;
    const vh = window.innerHeight;
    const maxW = vw - VIEWPORT_MARGIN * 2;
    const maxH = Math.min(280, vh - VIEWPORT_MARGIN * 2);

    const measuredW = Math.max(menu.offsetWidth, triggerRect.width, 168);
    const menuW = Math.min(measuredW, maxW);
    const menuH = Math.min(menu.scrollHeight || 180, maxH);

    let left = align === 'right' ? triggerRect.right - menuW : triggerRect.left;
    if (left < VIEWPORT_MARGIN) left = VIEWPORT_MARGIN;
    if (left + menuW > vw - VIEWPORT_MARGIN) {
      left = Math.max(VIEWPORT_MARGIN, vw - VIEWPORT_MARGIN - menuW);
    }

    const spaceBelow = vh - triggerRect.bottom - VIEWPORT_MARGIN;
    const spaceAbove = triggerRect.top - VIEWPORT_MARGIN;
    let top: number;
    if (spaceBelow >= menuH + 8 || spaceBelow >= spaceAbove) {
      top = Math.min(triggerRect.bottom + 8, vh - VIEWPORT_MARGIN - menuH);
    } else {
      top = Math.max(VIEWPORT_MARGIN, triggerRect.top - 8 - menuH);
    }
    top = Math.max(VIEWPORT_MARGIN, top);

    setMenuStyle({
      position: 'fixed',
      top,
      left,
      minWidth: Math.min(triggerRect.width, maxW),
      maxWidth: maxW,
      maxHeight: maxH,
      visibility: 'visible',
    });
  }, [align]);

  useLayoutEffect(() => {
    if (!open) return;
    reposition();
  }, [open, options.length, reposition]);

  useEffect(() => {
    if (!open) return;
    setActiveIndex(Math.max(0, options.findIndex((o) => o.value === value)));

    const onPointerDown = (e: PointerEvent) => {
      const target = e.target as Node;
      if (
        !triggerRef.current?.contains(target) &&
        !menuRef.current?.contains(target)
      ) {
        setOpen(false);
      }
    };
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        e.stopPropagation();
        setOpen(false);
      } else if (e.key === 'ArrowDown') {
        e.preventDefault();
        setActiveIndex((i) => (i + 1) % options.length);
      } else if (e.key === 'ArrowUp') {
        e.preventDefault();
        setActiveIndex((i) => (i - 1 + options.length) % options.length);
      } else if (e.key === 'Enter' || e.key === ' ') {
        e.preventDefault();
        const opt = options[activeIndex];
        if (opt) {
          onChange(opt.value);
          setOpen(false);
        }
      }
    };
    const onViewportChange = () => reposition();

    window.addEventListener('pointerdown', onPointerDown);
    window.addEventListener('keydown', onKeyDown);
    window.addEventListener('resize', onViewportChange);
    window.addEventListener('scroll', onViewportChange, true);
    return () => {
      window.removeEventListener('pointerdown', onPointerDown);
      window.removeEventListener('keydown', onKeyDown);
      window.removeEventListener('resize', onViewportChange);
      window.removeEventListener('scroll', onViewportChange, true);
    };
  }, [open, options, value, activeIndex, onChange, reposition]);

  const sizeClasses = size === 'md' ? 'h-10 px-4 text-sm' : 'h-9 px-3.5 text-xs';

  return (
    <div className={`relative inline-block ${className}`}>
      <button
        ref={triggerRef}
        type="button"
        aria-label={ariaLabel}
        aria-haspopup="listbox"
        aria-expanded={open}
        onClick={() => setOpen((v) => !v)}
        className={`inline-flex w-full items-center justify-between gap-2 rounded-full bg-surface-low font-semibold text-on-surface ring-1 ring-white/8 transition-colors duration-150 hover:bg-surface-high focus:outline-none focus:ring-1 focus:ring-accent cursor-pointer whitespace-nowrap ${sizeClasses} ${
          open ? 'bg-surface-high ring-accent/60' : ''
        } ${mono ? 'font-mono tabular-nums' : ''}`}
      >
        <span className="inline-flex min-w-0 items-center gap-2 truncate">
          {icon && <span className="shrink-0 text-outline">{icon}</span>}
          <span className={`truncate ${selected ? 'text-on-surface' : 'text-outline'}`}>
            {selected ? selected.label : placeholder}
          </span>
        </span>
        <ChevronDown
          className={`h-3.5 w-3.5 shrink-0 text-outline transition-transform duration-150 ${
            open ? 'rotate-180 text-accent' : ''
          }`}
          strokeWidth={2}
        />
      </button>

      {open &&
        createPortal(
          <div
            ref={menuRef}
            role="listbox"
            aria-label={ariaLabel}
            style={menuStyle}
            className={`animate-kinetik-enter z-[70] min-w-[168px] overflow-y-auto rounded-2xl bg-surface-container/98 p-1.5 shadow-2xl shadow-black/60 ring-1 ring-white/10 backdrop-blur-xl ${menuClassName}`}
          >
            {options.map((opt, idx) => {
              const isSelected = opt.value === value;
              const isHighlighted = idx === activeIndex;
              return (
                <button
                  key={String(opt.value)}
                  type="button"
                  role="option"
                  aria-selected={isSelected}
                  onMouseEnter={() => setActiveIndex(idx)}
                  onClick={() => {
                    onChange(opt.value);
                    setOpen(false);
                  }}
                  className={`flex w-full items-center justify-between gap-3 rounded-xl px-3 py-2 text-left transition-colors duration-100 cursor-pointer ${
                    isSelected
                      ? 'bg-accent/15 text-on-surface'
                      : isHighlighted
                      ? 'bg-surface-high text-on-surface'
                      : 'text-on-surface-variant hover:bg-surface-high hover:text-on-surface'
                  }`}
                >
                  <span className="min-w-0">
                    <span
                      className={`block truncate text-xs font-semibold ${
                        mono ? 'font-mono tabular-nums' : ''
                      } ${isSelected ? 'text-accent' : ''}`}
                    >
                      {opt.label}
                    </span>
                    {opt.description && (
                      <span className="mt-0.5 block truncate text-[11px] text-outline">
                        {opt.description}
                      </span>
                    )}
                  </span>
                  {isSelected && (
                    <Check className="h-3.5 w-3.5 shrink-0 text-accent" strokeWidth={2.5} />
                  )}
                </button>
              );
            })}
          </div>,
          document.body
        )}
    </div>
  );
}
