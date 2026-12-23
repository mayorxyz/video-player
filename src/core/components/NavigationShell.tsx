import { Download, Film, FolderSearch, Music, Play, Plus, Settings } from 'lucide-react';
import type { NavTab } from '../types/media';

interface NavigationShellProps {
  activeTab: NavTab;
  onSelectTab: (tab: NavTab) => void;
  onOpenFiles: () => void;
  children: React.ReactNode;
  miniPlayer?: React.ReactNode;
  hasMiniPlayer?: boolean;
}

const NAV_ITEMS: { id: NavTab; label: string; icon: typeof Film }[] = [
  { id: 'video', label: 'Video', icon: Film },
  { id: 'audio', label: 'Audio', icon: Music },
  { id: 'downloads', label: 'Downloads', icon: Download },
  { id: 'browse', label: 'Browse', icon: FolderSearch },
  { id: 'settings', label: 'Settings', icon: Settings },
];

export function NavigationShell({
  activeTab,
  onSelectTab,
  onOpenFiles,
  children,
  miniPlayer,
  hasMiniPlayer = false,
}: NavigationShellProps) {
  return (
    <div className="flex h-dvh w-full overflow-hidden bg-surface-base text-on-surface">
      {/* Desktop sidebar (compact automatically on short landscape screens) */}
      <aside className="hidden md:flex md:w-56 lg:w-64 shrink-0 flex-col justify-between overflow-y-auto bg-surface-lowest px-4 py-6 border-r border-outline-variant/20 [@media(max-height:500px)]:py-3 [@media(max-height:500px)]:px-3">
        <div>
          <div className="flex items-center gap-3 px-2.5 mb-8 [@media(max-height:500px)]:mb-3">
            <div className="flex h-8 w-8 shrink-0 items-center justify-center rounded-xl bg-accent text-accent-on-container">
              <Play className="h-4 w-4 fill-current ml-0.5" />
            </div>
            <span className="font-display text-lg font-bold tracking-tight text-on-surface whitespace-nowrap [@media(max-height:500px)]:text-base">
              Kinetik Player
            </span>
          </div>

          <nav aria-label="Primary navigation" className="space-y-1 [@media(max-height:500px)]:space-y-0.5">
            {NAV_ITEMS.map(({ id, label, icon: Icon }) => {
              const active = activeTab === id;
              return (
                <button
                  key={id}
                  type="button"
                  onClick={() => onSelectTab(id)}
                  className={`flex w-full items-center gap-3 rounded-2xl px-3.5 py-3 text-sm font-semibold transition-colors duration-100 cursor-pointer whitespace-nowrap [@media(max-height:500px)]:py-2 [@media(max-height:500px)]:text-xs ${
                    active
                      ? 'bg-surface-high text-on-surface'
                      : 'text-on-surface-variant hover:bg-surface-low hover:text-on-surface'
                  }`}
                >
                  <Icon
                    className={`h-[18px] w-[18px] shrink-0 ${active ? 'text-accent' : 'text-outline'}`}
                    strokeWidth={active ? 2.2 : 1.75}
                  />
                  <span>{label}</span>
                </button>
              );
            })}
          </nav>
        </div>

        <div className="mt-4 pt-4 border-t border-outline-variant/20 [@media(max-height:500px)]:mt-2 [@media(max-height:500px)]:pt-2.5">
          <button
            type="button"
            onClick={onOpenFiles}
            className="flex w-full items-center justify-center gap-2 rounded-full bg-surface-high px-4 py-2.5 text-sm font-semibold text-on-surface transition-colors duration-100 hover:bg-surface-highest cursor-pointer whitespace-nowrap [@media(max-height:500px)]:py-2 [@media(max-height:500px)]:text-xs"
          >
            <Plus className="h-4 w-4 text-accent" />
            <span>Open media</span>
          </button>
        </div>
      </aside>

      {/* Main content area */}
      <div className="relative flex min-w-0 flex-1 flex-col overflow-hidden">
        <main
          className={`flex-1 overflow-y-auto ${
            hasMiniPlayer
              ? 'pb-36 md:pb-24 [@media(max-height:460px)]:pb-28'
              : 'pb-20 md:pb-8 [@media(max-height:460px)]:pb-16'
          }`}
        >
          <div className="mx-auto w-full max-w-[1160px] px-4 pt-5 md:px-8 md:pt-8 [@media(max-height:460px)]:pt-4">
            {children}
          </div>
        </main>

        {/* Mini audio player dock */}
        {miniPlayer && (
          <div className="fixed bottom-16 left-0 right-0 z-30 px-3 pb-2 md:bottom-4 md:left-56 lg:left-64 md:right-4 md:px-4 md:pb-0 [@media(max-height:460px)]:bottom-12 [@media(max-height:460px)]:pb-1.5 md:[@media(max-height:460px)]:bottom-2.5 pointer-events-none">
            <div className="mx-auto max-w-[1120px] pointer-events-auto">{miniPlayer}</div>
          </div>
        )}

        {/* Mobile bottom navigation bar */}
        <nav
          aria-label="Mobile navigation"
          className="fixed bottom-0 left-0 right-0 z-40 grid h-16 grid-cols-5 items-center bg-obsidian/95 px-1.5 pb-safe backdrop-blur-md border-t border-outline-variant/20 md:hidden [@media(max-height:460px)]:h-12"
        >
          {NAV_ITEMS.map(({ id, label, icon: Icon }) => {
            const active = activeTab === id;
            return (
              <button
                key={id}
                type="button"
                onClick={() => onSelectTab(id)}
                className="flex min-h-[40px] min-w-0 flex-col items-center justify-center gap-0.5 px-0.5 cursor-pointer"
              >
                <Icon
                  className={`h-5 w-5 shrink-0 transition-colors [@media(max-height:460px)]:h-4 [@media(max-height:460px)]:w-4 ${
                    active ? 'text-accent' : 'text-outline'
                  }`}
                  strokeWidth={active ? 2.2 : 1.75}
                />
                <span
                  className={`max-w-full truncate text-[10px] font-semibold tracking-tight sm:text-[11px] ${
                    active ? 'text-on-surface' : 'text-outline'
                  }`}
                >
                  {label}
                </span>
              </button>
            );
          })}
        </nav>
      </div>
    </div>
  );
}
