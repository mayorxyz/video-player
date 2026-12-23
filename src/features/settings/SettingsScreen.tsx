import { useState } from 'react';
import {
  ChevronRight,
  FolderPlus,
  Keyboard,
  RefreshCw,
  Shield,
  SlidersHorizontal,
  Trash2,
  X,
} from 'lucide-react';
import type { AppSettings } from '../../core/types/media';
import { formatBytes } from '../../core/utils/format';
import { EQ_FREQUENCIES } from '../../services/audioEngine';
import { EQUALISER_PRESETS } from '../../services/sampleLibrary';
import { CustomSelect } from '../../core/components/CustomSelect';

interface SettingsScreenProps {
  settings: AppSettings;
  cacheBytes: number;
  historyCount: number;
  onUpdateSettings: (patch: Partial<AppSettings>) => void;
  onRescan: () => void;
  onClearHistory: () => void;
  onClearCache: () => void;
  onAddScanFolder: () => void;
  onResetLibrary: () => void;
}

function Toggle({
  checked,
  onChange,
  label,
}: {
  checked: boolean;
  onChange: (value: boolean) => void;
  label: string;
}) {
  return (
    <button
      type="button"
      role="switch"
      aria-checked={checked}
      aria-label={label}
      onClick={() => onChange(!checked)}
      className={`relative h-6 w-11 shrink-0 rounded-full transition-colors duration-150 cursor-pointer ${
        checked ? 'bg-accent' : 'bg-surface-highest'
      }`}
    >
      <span
        className={`block h-5 w-5 rounded-full bg-on-surface shadow transition-transform duration-150 ${
          checked ? 'translate-x-[22px]' : 'translate-x-0.5'
        }`}
      />
    </button>
  );
}

function SettingRow({
  title,
  description,
  control,
}: {
  title: string;
  description?: string;
  control: React.ReactNode;
}) {
  return (
    <div className="flex items-center justify-between gap-4 py-3.5">
      <div className="min-w-0 flex-1">
        <p className="text-sm font-semibold text-on-surface">{title}</p>
        {description && (
          <p className="mt-0.5 text-xs text-on-surface-variant">{description}</p>
        )}
      </div>
      <div className="shrink-0">{control}</div>
    </div>
  );
}

const SHORTCUTS: [string, string][] = [
  ['Space / K', 'Play or pause'],
  ['← / →', 'Seek backward / forward'],
  ['↑ / ↓', 'Volume up / down'],
  ['M', 'Mute / unmute'],
  ['F', 'Toggle fullscreen'],
  ['C', 'Toggle subtitles'],
  ['S', 'Capture screenshot'],
  ['[ / ]', 'Decrease / increase speed'],
  ['P', 'Picture-in-picture'],
  ['Esc', 'Exit player or dialog'],
];

const LICENCES = [
  ['React', 'MIT License — UI runtime'],
  ['Tailwind CSS', 'MIT License — Utility styling'],
  ['Lucide Icons', 'ISC License — Iconography'],
  ['Mulish / Instrument Sans / Spline Sans Mono', 'SIL Open Font License 1.1'],
];

export function SettingsScreen({
  settings,
  cacheBytes,
  historyCount,
  onUpdateSettings,
  onRescan,
  onClearHistory,
  onClearCache,
  onAddScanFolder,
  onResetLibrary,
}: SettingsScreenProps) {
  const [showLicences, setShowLicences] = useState(false);

  const handleBandChange = (index: number, value: number) => {
    const next = [...settings.eqBands] as [number, number, number, number, number];
    next[index] = value;
    onUpdateSettings({ eqBands: next, eqPresetId: 'custom', eqEnabled: true });
  };

  return (
    <div className="animate-kinetik-enter space-y-8 pb-8">
      <header>
        <h1 className="font-display text-[28px] leading-[34px] font-bold tracking-tight text-on-surface md:text-[36px] md:leading-[42px]">
          Settings
        </h1>
        <p className="mt-1 text-sm text-on-surface-variant">
          Playback, subtitles, equaliser, library indexing, and preferences
        </p>
      </header>

      <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
        {/* Playback */}
        <section className="rounded-3xl bg-surface-low p-4 sm:p-6">
          <h2 className="mb-2 font-display text-lg font-bold text-on-surface">
            Playback
          </h2>
          <div className="divide-y divide-outline-variant/20">
            <SettingRow
              title="Default speed"
              description="Starting rate for new video and audio items"
              control={
                <CustomSelect<number>
                  ariaLabel="Default playback speed"
                  value={settings.defaultSpeed}
                  mono
                  options={[0.5, 0.75, 1, 1.25, 1.5, 2].map((r) => ({
                    value: r,
                    label: `${r}×`,
                  }))}
                  onChange={(v) => onUpdateSettings({ defaultSpeed: v })}
                  menuClassName="min-w-[120px]"
                />
              }
            />
            <SettingRow
              title="Auto-resume position"
              description="Return to the saved timestamp when reopening"
              control={
                <Toggle
                  label="Auto-resume position"
                  checked={settings.autoResume}
                  onChange={(v) => onUpdateSettings({ autoResume: v })}
                />
              }
            />
            <SettingRow
              title="Auto-play next item"
              description="Advance through the queue automatically"
              control={
                <Toggle
                  label="Auto-play next item"
                  checked={settings.autoPlayNext}
                  onChange={(v) => onUpdateSettings({ autoPlayNext: v })}
                />
              }
            />
            <SettingRow
              title="Skip interval"
              description="Step size for skip buttons and arrow keys"
              control={
                <CustomSelect<number>
                  ariaLabel="Skip interval"
                  value={settings.skipSeconds}
                  mono
                  options={[5, 10, 15, 30].map((s) => ({
                    value: s,
                    label: `${s}s`,
                  }))}
                  onChange={(v) => onUpdateSettings({ skipSeconds: v })}
                  menuClassName="min-w-[120px]"
                />
              }
            />
            <SettingRow
              title="Hardware decoding"
              description="Prefer GPU video decoding where available"
              control={
                <Toggle
                  label="Hardware decoding"
                  checked={settings.hardwareAcceleration}
                  onChange={(v) => onUpdateSettings({ hardwareAcceleration: v })}
                />
              }
            />
          </div>
        </section>

        {/* Subtitles */}
        <section className="rounded-3xl bg-surface-low p-4 sm:p-6">
          <h2 className="mb-2 font-display text-lg font-bold text-on-surface">
            Subtitles
          </h2>
          <div className="divide-y divide-outline-variant/20">
            <SettingRow
              title="Show subtitles by default"
              control={
                <Toggle
                  label="Show subtitles by default"
                  checked={settings.subtitleEnabled}
                  onChange={(v) => onUpdateSettings({ subtitleEnabled: v })}
                />
              }
            />
            <SettingRow
              title="Text size"
              control={
                <CustomSelect<AppSettings['subtitleSize']>
                  ariaLabel="Subtitle text size"
                  value={settings.subtitleSize}
                  options={[
                    { value: 'small', label: 'Small' },
                    { value: 'medium', label: 'Medium' },
                    { value: 'large', label: 'Large' },
                  ]}
                  onChange={(v) => onUpdateSettings({ subtitleSize: v })}
                  menuClassName="min-w-[132px]"
                />
              }
            />
            <SettingRow
              title="Default delay"
              description="Positive delays subtitles later"
              control={
                <div className="flex items-center gap-2 font-mono text-xs tabular-nums">
                  <button
                    type="button"
                    onClick={() =>
                      onUpdateSettings({
                        subtitleDelaySec: Number(
                          (settings.subtitleDelaySec - 0.25).toFixed(2)
                        ),
                      })
                    }
                    className="h-7 w-7 rounded-full bg-surface-high text-on-surface hover:bg-surface-highest cursor-pointer"
                  >
                    −
                  </button>
                  <span className="w-12 text-center">
                    {settings.subtitleDelaySec > 0 ? '+' : ''}
                    {settings.subtitleDelaySec.toFixed(2)}s
                  </span>
                  <button
                    type="button"
                    onClick={() =>
                      onUpdateSettings({
                        subtitleDelaySec: Number(
                          (settings.subtitleDelaySec + 0.25).toFixed(2)
                        ),
                      })
                    }
                    className="h-7 w-7 rounded-full bg-surface-high text-on-surface hover:bg-surface-highest cursor-pointer"
                  >
                    +
                  </button>
                </div>
              }
            />
            <SettingRow
              title="Text colour"
              control={
                <div className="flex items-center gap-2">
                  {(['#E2E2E3', '#F95D1E', '#FFE082'] as const).map((hex) => (
                    <button
                      key={hex}
                      type="button"
                      aria-label={`Subtitle color ${hex}`}
                      onClick={() => onUpdateSettings({ subtitleColor: hex })}
                      className={`h-6 w-6 rounded-full cursor-pointer transition-transform ${
                        settings.subtitleColor === hex
                          ? 'ring-2 ring-accent ring-offset-2 ring-offset-surface-low scale-110'
                          : ''
                      }`}
                      style={{ backgroundColor: hex }}
                    />
                  ))}
                </div>
              }
            />
            <SettingRow
              title="Background opacity"
              control={
                <span className="font-mono text-xs text-on-surface-variant tabular-nums">
                  {Math.round(settings.subtitleBackgroundOpacity * 100)}%
                </span>
              }
            />
          </div>
          <input
            type="range"
            min={0}
            max={1}
            step={0.05}
            value={settings.subtitleBackgroundOpacity}
            onChange={(e) =>
              onUpdateSettings({
                subtitleBackgroundOpacity: Number(e.target.value),
              })
            }
            className="kinetik-slider mt-1 w-full"
          />
        </section>

        {/* Audio & Equaliser (full width) */}
        <section className="rounded-3xl bg-surface-low p-4 sm:p-6 lg:col-span-2">
          <div className="flex flex-wrap items-center justify-between gap-4 mb-5">
            <div className="flex items-center gap-3">
              <SlidersHorizontal className="h-5 w-5 text-accent" />
              <div>
                <h2 className="font-display text-lg font-bold text-on-surface">
                  Audio &amp; equaliser
                </h2>
                <p className="text-xs text-on-surface-variant">
                  5-band live Web Audio biquad equaliser
                </p>
              </div>
            </div>
            <Toggle
              label="Enable equaliser"
              checked={settings.eqEnabled}
              onChange={(v) => onUpdateSettings({ eqEnabled: v })}
            />
          </div>

          <div className="mb-6 flex flex-wrap gap-2">
            {EQUALISER_PRESETS.map((preset) => {
              const active = settings.eqPresetId === preset.id;
              return (
                <button
                  key={preset.id}
                  type="button"
                  onClick={() =>
                    onUpdateSettings({
                      eqPresetId: preset.id,
                      eqBands: [...preset.bands] as [
                        number,
                        number,
                        number,
                        number,
                        number,
                      ],
                      eqEnabled: preset.id !== 'flat' ? true : settings.eqEnabled,
                    })
                  }
                  className={`rounded-full px-4 py-1.5 text-xs font-semibold transition-colors cursor-pointer ${
                    active
                      ? 'bg-accent text-accent-on-container'
                      : 'bg-surface-high text-on-surface-variant hover:text-on-surface'
                  }`}
                >
                  {preset.name}
                </button>
              );
            })}
          </div>

          <div
            className={`grid grid-cols-5 gap-1 rounded-2xl bg-surface-container px-1.5 py-4 transition-opacity sm:gap-3 sm:px-4 sm:py-6 ${
              settings.eqEnabled ? 'opacity-100' : 'opacity-50'
            }`}
          >
            {EQ_FREQUENCIES.map((freq, idx) => (
              <div key={freq} className="flex min-w-0 flex-col items-center gap-2">
                <span className="whitespace-nowrap font-mono text-[10px] text-on-surface-variant tabular-nums sm:text-[11px]">
                  {settings.eqBands[idx] > 0 ? '+' : ''}
                  {settings.eqBands[idx].toFixed(1)}
                  <span className="hidden sm:inline"> dB</span>
                </span>
                <input
                  type="range"
                  min={-12}
                  max={12}
                  step={0.5}
                  value={settings.eqBands[idx]}
                  onChange={(e) => handleBandChange(idx, Number(e.target.value))}
                  aria-label={`${freq} Hz band`}
                  className="kinetik-eq-slider"
                />
                <span className="font-mono text-[11px] text-outline">
                  {freq >= 1000 ? `${freq / 1000}k` : `${freq}`}
                </span>
              </div>
            ))}
          </div>
        </section>

        {/* Library */}
        <section className="rounded-3xl bg-surface-low p-4 sm:p-6">
          <div className="mb-3 flex items-center justify-between">
            <h2 className="font-display text-lg font-bold text-on-surface">
              Library
            </h2>
            <button
              type="button"
              onClick={onRescan}
              className="inline-flex items-center gap-1.5 rounded-full bg-surface-high px-3 py-1.5 text-xs font-semibold text-on-surface hover:bg-surface-highest cursor-pointer"
            >
              <RefreshCw className="h-3.5 w-3.5" />
              <span>Rescan</span>
            </button>
          </div>
          <div className="divide-y divide-outline-variant/20">
            <SettingRow
              title="Show hidden files"
              description="Include dot-prefixed folders and files"
              control={
                <Toggle
                  label="Show hidden files"
                  checked={settings.showHiddenFiles}
                  onChange={(v) => onUpdateSettings({ showHiddenFiles: v })}
                />
              }
            />
            <SettingRow
              title="Auto-scan on launch"
              control={
                <Toggle
                  label="Auto-scan on launch"
                  checked={settings.autoScanOnStart}
                  onChange={(v) => onUpdateSettings({ autoScanOnStart: v })}
                />
              }
            />
          </div>

          <div className="mt-4">
            <div className="mb-2 flex items-center justify-between">
              <p className="text-xs font-semibold text-on-surface-variant">
                Watched folders
              </p>
              <button
                type="button"
                onClick={onAddScanFolder}
                className="inline-flex items-center gap-1 text-xs font-semibold text-accent hover:text-accent-hover cursor-pointer"
              >
                <FolderPlus className="h-3.5 w-3.5" />
                <span>Add folder</span>
              </button>
            </div>
            <div className="space-y-1.5">
              {settings.scanFolders.map((folder) => (
                <div
                  key={folder}
                  className="flex items-center justify-between gap-2 rounded-xl bg-surface-container px-3 py-2 text-xs text-on-surface-variant"
                >
                  <span className="min-w-0 truncate font-mono">{folder}</span>
                  <button
                    type="button"
                    aria-label={`Remove ${folder}`}
                    onClick={() =>
                      onUpdateSettings({
                        scanFolders: settings.scanFolders.filter((f) => f !== folder),
                      })
                    }
                    className="shrink-0 text-outline hover:text-error cursor-pointer"
                  >
                    <X className="h-3.5 w-3.5" />
                  </button>
                </div>
              ))}
            </div>
          </div>
        </section>

        {/* Appearance & Gestures */}
        <section className="rounded-3xl bg-surface-low p-4 sm:p-6">
          <h2 className="mb-2 font-display text-lg font-bold text-on-surface">
            Gestures &amp; appearance
          </h2>
          <div className="divide-y divide-outline-variant/20">
            <SettingRow
              title="Touch gestures"
              description="Swipe for brightness, volume, and seek"
              control={
                <Toggle
                  label="Touch gestures"
                  checked={settings.touchGesturesEnabled}
                  onChange={(v) => onUpdateSettings({ touchGesturesEnabled: v })}
                />
              }
            />
            <SettingRow
              title="Compact list rows"
              control={
                <Toggle
                  label="Compact list rows"
                  checked={settings.compactListRows}
                  onChange={(v) => onUpdateSettings({ compactListRows: v })}
                />
              }
            />
            <SettingRow
              title="Show thumbnails in list"
              control={
                <Toggle
                  label="Show thumbnails in list"
                  checked={settings.showThumbnailsInList}
                  onChange={(v) => onUpdateSettings({ showThumbnailsInList: v })}
                />
              }
            />
            <SettingRow
              title="Mouse wheel volume step"
              control={
                <span className="font-mono text-xs text-on-surface-variant tabular-nums">
                  {settings.mouseWheelVolumeStep}%
                </span>
              }
            />
          </div>
          <div className="mt-4 rounded-2xl bg-surface-container p-4">
            <div className="mb-2 flex items-center gap-2 text-xs font-semibold text-on-surface">
              <Keyboard className="h-3.5 w-3.5 text-accent" />
              <span>Keyboard shortcuts</span>
            </div>
            <div className="grid grid-cols-1 gap-1.5 sm:grid-cols-2">
              {SHORTCUTS.map(([key, action]) => (
                <div key={key} className="flex min-w-0 items-center justify-between gap-2 text-xs">
                  <span className="shrink-0 font-mono text-on-surface">{key}</span>
                  <span className="min-w-0 truncate text-right text-on-surface-variant">{action}</span>
                </div>
              ))}
            </div>
          </div>
        </section>

        {/* History, cache & permissions */}
        <section className="rounded-3xl bg-surface-low p-4 sm:p-6">
          <h2 className="mb-2 font-display text-lg font-bold text-on-surface">
            History, cache &amp; permissions
          </h2>
          <div className="divide-y divide-outline-variant/20">
            <SettingRow
              title="Storage access"
              description={`Current state: ${settings.storagePermissionState}`}
              control={
                <button
                  type="button"
                  onClick={() =>
                    onUpdateSettings({
                      storagePermissionState:
                        settings.storagePermissionState === 'denied'
                          ? 'granted'
                          : 'denied',
                    })
                  }
                  className="inline-flex items-center gap-1.5 rounded-full bg-surface-high px-3 py-1.5 text-xs font-semibold text-on-surface hover:bg-surface-highest cursor-pointer"
                >
                  <Shield className="h-3.5 w-3.5 text-accent" />
                  <span>
                    {settings.storagePermissionState === 'denied' ? 'Allow' : 'Revoke'}
                  </span>
                </button>
              }
            />
            <SettingRow
              title="Playback history"
              description={`${historyCount} saved resume positions`}
              control={
                <button
                  type="button"
                  onClick={onClearHistory}
                  className="rounded-full bg-surface-high px-3 py-1.5 text-xs font-semibold text-on-surface hover:bg-surface-highest cursor-pointer"
                >
                  Clear
                </button>
              }
            />
            <SettingRow
              title="Thumbnail &amp; metadata cache"
              description={formatBytes(cacheBytes)}
              control={
                <button
                  type="button"
                  onClick={onClearCache}
                  className="inline-flex items-center gap-1 rounded-full bg-surface-high px-3 py-1.5 text-xs font-semibold text-on-surface hover:bg-surface-highest cursor-pointer"
                >
                  <Trash2 className="h-3.5 w-3.5" />
                  <span>Clear cache</span>
                </button>
              }
            />
            <SettingRow
              title="Sample library"
              description="Restore starter video and audio reels"
              control={
                <button
                  type="button"
                  onClick={onResetLibrary}
                  className="rounded-full bg-surface-high px-3 py-1.5 text-xs font-semibold text-on-surface hover:bg-surface-highest cursor-pointer"
                >
                  Restore
                </button>
              }
            />
          </div>
        </section>

        {/* About */}
        <section className="rounded-3xl bg-surface-low p-4 sm:p-6">
          <h2 className="mb-2 font-display text-lg font-bold text-on-surface">
            About
          </h2>
          <div className="divide-y divide-outline-variant/20">
            <SettingRow
              title="Kinetik Player"
              description="Version 1.0.0 · Dark obsidian edition"
              control={
                <span className="font-mono text-xs text-outline">Web preview</span>
              }
            />
            <SettingRow
              title="Playback engine"
              description="HTML5 Media + Web Audio API 5-band EQ"
              control={null}
            />
            <button
              type="button"
              onClick={() => setShowLicences((v) => !v)}
              className="flex w-full items-center justify-between py-3.5 text-left cursor-pointer"
            >
              <span className="text-sm font-semibold text-on-surface">
                Open-source licences
              </span>
              <ChevronRight
                className={`h-4 w-4 text-outline transition-transform ${
                  showLicences ? 'rotate-90' : ''
                }`}
              />
            </button>
          </div>
          {showLicences && (
            <div className="mt-2 space-y-2 rounded-2xl bg-surface-container p-4">
              {LICENCES.map(([name, info]) => (
                <div key={name} className="text-xs">
                  <p className="font-semibold text-on-surface">{name}</p>
                  <p className="text-on-surface-variant">{info}</p>
                </div>
              ))}
            </div>
          )}
        </section>
      </div>
    </div>
  );
}
