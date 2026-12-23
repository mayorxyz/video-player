import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import type {
  AppSettings,
  DownloadJob,
  LoopMode,
  MediaItem,
  NavTab,
  PlaybackHistoryEntry,
  Playlist,
  SavedStream,
  SubtitleTrack,
} from './core/types/media';
import { NavigationShell } from './core/components/NavigationShell';
import {
  ConfirmDialog,
  CreatePlaylistDialog,
  MediaInfoDialog,
  NetworkUrlDialog,
  RenameDialog,
} from './core/components/Dialogs';
import { VideoScreen } from './features/video/VideoScreen';
import { AudioScreen } from './features/audio/AudioScreen';
import { DownloadsScreen } from './features/downloads/DownloadsScreen';
import { BrowseScreen } from './features/browse/BrowseScreen';
import { SettingsScreen } from './features/settings/SettingsScreen';
import { VideoPlayerScreen } from './player_ui/video/VideoPlayerScreen';
import {
  FullAudioPlayer,
  MiniAudioPlayer,
} from './player_ui/audio/AudioPlayerComponents';
import {
  clearAllBlobs,
  deleteFileBlob,
  estimateCacheBytes,
  loadDownloadJobs,
  loadFileBlob,
  loadHistory,
  loadLibraryItems,
  loadPlaylists,
  loadRecentOpenedIds,
  loadSavedStreams,
  loadSettings,
  saveDownloadJobs,
  saveHistory,
  saveLibraryItems,
  savePlaylists,
  saveRecentOpenedIds,
  saveSavedStreams,
  saveSettings,
} from './services/storage';
import {
  createNetworkMediaItem,
  ingestLocalFiles,
  pickFolderWithPermission,
} from './services/mediaScanner';
import { INITIAL_HISTORY, INITIAL_MEDIA_ITEMS } from './services/sampleLibrary';
import { audioEngine } from './services/audioEngine';
import { clamp } from './core/utils/format';

export default function App() {
  const [activeTab, setActiveTab] = useState<NavTab>('video');
  const [items, setItems] = useState<MediaItem[]>(() => loadLibraryItems());
  const [history, setHistory] = useState<Record<string, PlaybackHistoryEntry>>(() =>
    loadHistory()
  );
  const [playlists, setPlaylists] = useState<Playlist[]>(() => loadPlaylists());
  const [settings, setSettings] = useState<AppSettings>(() => loadSettings());
  const [recentOpenedIds, setRecentOpenedIds] = useState<string[]>(() =>
    loadRecentOpenedIds()
  );
  const [savedStreams, setSavedStreams] = useState<SavedStream[]>(() =>
    loadSavedStreams()
  );
  const [downloadJobs, setDownloadJobs] = useState<DownloadJob[]>(() =>
    loadDownloadJobs()
  );
  const [isScanning, setIsScanning] = useState(false);

  // Active Video Player state
  const [activeVideo, setActiveVideo] = useState<MediaItem | null>(null);
  const [videoQueue, setVideoQueue] = useState<MediaItem[]>([]);
  const [videoPlaying, setVideoPlaying] = useState(false);

  // Active Audio Player state (persists across tabs for background playback)
  const [activeAudio, setActiveAudio] = useState<MediaItem | null>(null);
  const [audioQueue, setAudioQueue] = useState<MediaItem[]>([]);
  const [audioPlaying, setAudioPlaying] = useState(false);
  const [audioExpanded, setAudioExpanded] = useState(false);
  const [audioTime, setAudioTime] = useState(0);
  const [audioDuration, setAudioDuration] = useState(0);
  const [audioVolume, setAudioVolume] = useState(0.8);
  const [audioMuted, setAudioMuted] = useState(false);
  const [audioShuffle, setAudioShuffle] = useState(false);
  const [audioLoop, setAudioLoop] = useState<LoopMode>('off');
  const audioElRef = useRef<HTMLAudioElement>(null);

  // Modal & toast states
  const [renameTarget, setRenameTarget] = useState<MediaItem | null>(null);
  const [infoTarget, setInfoTarget] = useState<MediaItem | null>(null);
  const [deleteTarget, setDeleteTarget] = useState<MediaItem | null>(null);
  const [showUrlDialog, setShowUrlDialog] = useState(false);
  const [showPlaylistDialog, setShowPlaylistDialog] = useState(false);
  const [toast, setToast] = useState<string | null>(null);

  // Hidden file inputs
  const fileInputRef = useRef<HTMLInputElement>(null);
  const folderInputRef = useRef<HTMLInputElement>(null);

  const notify = useCallback((message: string) => {
    setToast(message);
    window.setTimeout(() => {
      setToast((cur) => (cur === message ? null : cur));
    }, 2600);
  }, []);

  // Restore persisted IndexedDB blobs on first mount
  useEffect(() => {
    let active = true;
    const restore = async () => {
      const stored = loadLibraryItems();
      const restored = await Promise.all(
        stored.map(async (item) => {
          if (item.sourceType === 'local' && item.hasFileBlob && !item.src) {
            const blob = await loadFileBlob(item.id);
            if (blob) {
              return { ...item, src: URL.createObjectURL(blob) };
            }
          }
          return item;
        })
      );
      if (active) setItems(restored);
    };
    void restore();
    return () => {
      active = false;
    };
  }, []);

  // Persist changes
  useEffect(() => saveLibraryItems(items), [items]);
  useEffect(() => saveHistory(history), [history]);
  useEffect(() => savePlaylists(playlists), [playlists]);
  useEffect(() => saveSettings(settings), [settings]);
  useEffect(() => saveRecentOpenedIds(recentOpenedIds), [recentOpenedIds]);
  useEffect(() => saveSavedStreams(savedStreams), [savedStreams]);
  useEffect(() => saveDownloadJobs(downloadJobs), [downloadJobs]);

  // Sync EQ & volume to Web Audio engine
  useEffect(() => {
    audioEngine.setEq(settings.eqEnabled, settings.eqBands);
  }, [settings.eqEnabled, settings.eqBands]);

  useEffect(() => {
    if (!activeVideo) {
      audioEngine.setVolume(audioVolume, audioMuted);
    }
    if (audioElRef.current) {
      audioElRef.current.volume = audioVolume;
      audioElRef.current.muted = audioMuted;
    }
  }, [audioVolume, audioMuted, activeVideo]);

  // Audio playback clock & HTML5 element control
  useEffect(() => {
    if (!activeAudio) {
      if (!activeVideo) audioEngine.stopDemoAudio();
      return;
    }
    if (activeVideo) {
      audioElRef.current?.pause();
      return;
    }

    if (activeAudio.sourceType === 'demo') {
      if (audioPlaying) {
        audioEngine.startDemoAudio(activeAudio.demoScene || 'synth');
      } else {
        audioEngine.stopDemoAudio();
      }
      return;
    }

    const el = audioElRef.current;
    if (!el) return;
    if (audioPlaying) {
      audioEngine.connectMediaElement(el);
      void el.play().catch(() => {
        notify('Unable to play audio stream');
        setAudioPlaying(false);
      });
    } else {
      el.pause();
    }
  }, [activeAudio, audioPlaying, activeVideo, notify]);

  // Demo audio timer
  useEffect(() => {
    if (!activeAudio || activeAudio.sourceType !== 'demo' || !audioPlaying || activeVideo) {
      return;
    }
    const id = window.setInterval(() => {
      setAudioTime((prev) => {
        const next = prev + 0.25;
        if (audioDuration > 0 && next >= audioDuration) {
          if (audioLoop === 'one') return 0;
          handleAudioNext();
          return 0;
        }
        return next;
      });
    }, 250);
    return () => window.clearInterval(id);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [activeAudio, audioPlaying, audioDuration, audioLoop, activeVideo]);

  // Save audio resume position periodically
  useEffect(() => {
    if (!activeAudio || !audioDuration) return;
    const id = window.setInterval(() => {
      updateHistoryPosition(activeAudio.id, audioTime, audioDuration);
    }, 3000);
    return () => window.clearInterval(id);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [activeAudio, audioTime, audioDuration]);

  const updateHistoryPosition = useCallback(
    (mediaId: string, position: number, duration: number) => {
      if (duration <= 0) return;
      setHistory((prev) => ({
        ...prev,
        [mediaId]: {
          mediaId,
          position,
          duration,
          lastPlayedAt: Date.now(),
          completed: position / duration >= 0.96,
        },
      }));
    },
    []
  );

  const recordOpened = useCallback((id: string) => {
    setRecentOpenedIds((prev) => [id, ...prev.filter((x) => x !== id)].slice(0, 12));
  }, []);

  const handlePlayMedia = useCallback(
    (item: MediaItem, queueOverride?: MediaItem[]) => {
      recordOpened(item.id);
      if (item.kind === 'video') {
        setAudioPlaying(false);
        audioEngine.stopDemoAudio();
        const fallbackQueue = items.filter((i) => i.kind === 'video');
        setVideoQueue(queueOverride && queueOverride.length > 0 ? queueOverride : fallbackQueue);
        setActiveVideo(item);
        setVideoPlaying(true);
      } else {
        const fallbackQueue = items.filter((i) => i.kind === 'audio');
        setAudioQueue(queueOverride && queueOverride.length > 0 ? queueOverride : fallbackQueue);
        const savedPos = settings.autoResume ? history[item.id]?.position || 0 : 0;
        const startPos = item.duration > 0 && savedPos >= item.duration - 2 ? 0 : savedPos;
        setActiveAudio(item);
        setAudioDuration(item.duration || 0);
        setAudioTime(startPos);
        setAudioPlaying(true);
        if (item.sourceType !== 'demo' && audioElRef.current) {
          audioElRef.current.currentTime = startPos;
        }
      }
    },
    [items, history, settings.autoResume, recordOpened]
  );

  const handleAudioNext = useCallback(() => {
    if (!activeAudio || audioQueue.length === 0) return;
    if (audioShuffle && audioQueue.length > 1) {
      const others = audioQueue.filter((i) => i.id !== activeAudio.id);
      handlePlayMedia(others[Math.floor(Math.random() * others.length)], audioQueue);
      return;
    }
    const idx = audioQueue.findIndex((i) => i.id === activeAudio.id);
    if (idx + 1 < audioQueue.length) {
      handlePlayMedia(audioQueue[idx + 1], audioQueue);
    } else if (audioLoop === 'all') {
      handlePlayMedia(audioQueue[0], audioQueue);
    } else {
      setAudioPlaying(false);
    }
  }, [activeAudio, audioQueue, audioShuffle, audioLoop, handlePlayMedia]);

  const handleAudioPrev = useCallback(() => {
    if (!activeAudio) return;
    if (audioTime > 4) {
      setAudioTime(0);
      if (activeAudio.sourceType !== 'demo' && audioElRef.current) {
        audioElRef.current.currentTime = 0;
      }
      return;
    }
    const idx = audioQueue.findIndex((i) => i.id === activeAudio.id);
    if (idx > 0) handlePlayMedia(audioQueue[idx - 1], audioQueue);
    else if (audioQueue.length > 0) handlePlayMedia(audioQueue[audioQueue.length - 1], audioQueue);
  }, [activeAudio, audioQueue, audioTime, handlePlayMedia]);

  const handleIngestFiles = useCallback(
    async (fileList: FileList | File[], folderName?: string) => {
      setIsScanning(true);
      const added = await ingestLocalFiles(fileList, folderName);
      setIsScanning(false);
      if (added.length === 0) {
        notify('No supported video or audio files selected');
        return;
      }
      setItems((prev) => [...added, ...prev]);
      notify(`Added ${added.length} ${added.length === 1 ? 'file' : 'files'} to library`);
      if (added.length === 1) {
        handlePlayMedia(added[0], added);
      }
    },
    [notify, handlePlayMedia]
  );

  const handleOpenFolder = useCallback(async () => {
    const res = await pickFolderWithPermission();
    if (res.status === 'ok') {
      setSettings((s) => ({
        ...s,
        storagePermissionState: 'granted',
        scanFolders: s.scanFolders.includes(res.folderName)
          ? s.scanFolders
          : [...s.scanFolders, res.folderName],
      }));
      await handleIngestFiles(res.files, res.folderName);
    } else if (res.status === 'denied') {
      setSettings((s) => ({ ...s, storagePermissionState: 'denied' }));
      notify('Folder permission denied');
    } else if (res.status === 'unsupported') {
      folderInputRef.current?.click();
    }
  }, [handleIngestFiles, notify]);

  const handleShare = useCallback(
    async (item: MediaItem) => {
      const shareData = {
        title: item.title,
        text: `${item.title} — Kinetik Player`,
        url: item.sourceType === 'url' ? item.path : undefined,
      };
      if (navigator.share) {
        try {
          await navigator.share(shareData);
          return;
        } catch {
          // User cancelled share
        }
      }
      try {
        await navigator.clipboard.writeText(item.path);
        notify('Path copied to clipboard');
      } catch {
        notify('Sharing is unavailable on this browser');
      }
    },
    [notify]
  );

  const handleAddExternalSubtitle = useCallback(
    (mediaId: string, track: SubtitleTrack) => {
      setItems((prev) =>
        prev.map((item) =>
          item.id === mediaId
            ? { ...item, subtitles: [...(item.subtitles || []), track] }
            : item
        )
      );
      setActiveVideo((cur) =>
        cur && cur.id === mediaId
          ? { ...cur, subtitles: [...(cur.subtitles || []), track] }
          : cur
      );
    },
    []
  );

  const handleUpdateSettings = useCallback((patch: Partial<AppSettings>) => {
    setSettings((prev) => ({ ...prev, ...patch }));
  }, []);

  const handleMarkPlayed = useCallback(
    (item: MediaItem) => {
      const duration = item.duration > 0 ? item.duration : 1;
      setHistory((prev) => ({
        ...prev,
        [item.id]: {
          mediaId: item.id,
          position: duration,
          duration,
          lastPlayedAt: Date.now(),
          completed: true,
        },
      }));
      notify('Marked as played');
    },
    [notify]
  );

  const handleMarkUnplayed = useCallback(
    (item: MediaItem) => {
      setHistory((prev) => {
        if (!prev[item.id]) return prev;
        const next = { ...prev };
        delete next[item.id];
        return next;
      });
      notify('Marked as not played');
    },
    [notify]
  );

  const handleAddToQueue = useCallback(
    (item: MediaItem) => {
      if (item.kind === 'video') {
        if (videoQueue.some((q) => q.id === item.id)) {
          notify('Already in play queue');
          return;
        }
        setVideoQueue((prev) => [...prev, item]);
        notify(`Added "${item.title}" to play queue`);
      } else {
        if (audioQueue.some((q) => q.id === item.id)) {
          notify('Already in play queue');
          return;
        }
        setAudioQueue((prev) => [...prev, item]);
        notify(`Added "${item.title}" to play queue`);
      }
    },
    [videoQueue, audioQueue, notify]
  );

  const cacheBytes = useMemo(() => estimateCacheBytes(items), [items]);

  const videoInitialPosition = useMemo(() => {
    if (!activeVideo || !settings.autoResume) return 0;
    const saved = history[activeVideo.id];
    if (!saved || saved.completed) return 0;
    return saved.position;
  }, [activeVideo, history, settings.autoResume]);

  return (
    <div
      onDragOver={(e) => e.preventDefault()}
      onDrop={(e) => {
        if (activeVideo) return; // VideoPlayerScreen handles its own drop
        e.preventDefault();
        if (e.dataTransfer.files?.length) {
          void handleIngestFiles(e.dataTransfer.files);
        }
      }}
      className="h-dvh w-screen overflow-hidden bg-surface-base"
    >
      {/* Hidden native inputs */}
      <input
        ref={fileInputRef}
        type="file"
        multiple
        accept="video/*,audio/*,.mkv,.flac,.mov,.m4a,.opus,.ogg"
        className="hidden"
        onChange={(e) => {
          if (e.target.files?.length) void handleIngestFiles(e.target.files);
          e.target.value = '';
        }}
      />
      <input
        ref={folderInputRef}
        type="file"
        multiple
        webkitdirectory=""
        className="hidden"
        onChange={(e) => {
          if (e.target.files?.length) void handleIngestFiles(e.target.files);
          e.target.value = '';
        }}
      />

      {/* Persistent background audio element */}
      <audio
        ref={audioElRef}
        src={activeAudio && activeAudio.sourceType !== 'demo' ? activeAudio.src : undefined}
        onLoadedMetadata={(e) => {
          const d = e.currentTarget.duration;
          if (Number.isFinite(d)) setAudioDuration(d);
        }}
        onTimeUpdate={(e) => setAudioTime(e.currentTarget.currentTime)}
        onEnded={() => {
          if (audioLoop === 'one' && audioElRef.current) {
            audioElRef.current.currentTime = 0;
            void audioElRef.current.play();
          } else {
            handleAudioNext();
          }
        }}
      />

      {/* Main app shell */}
      <NavigationShell
        activeTab={activeTab}
        onSelectTab={setActiveTab}
        onOpenFiles={() => fileInputRef.current?.click()}
        hasMiniPlayer={Boolean(activeAudio && !audioExpanded && !activeVideo)}
        miniPlayer={
          activeAudio && !audioExpanded && !activeVideo ? (
            <MiniAudioPlayer
              item={activeAudio}
              isPlaying={audioPlaying}
              currentTime={audioTime}
              duration={audioDuration}
              onTogglePlay={() => setAudioPlaying((p) => !p)}
              onNext={handleAudioNext}
              onExpand={() => setAudioExpanded(true)}
              onClose={() => {
                setAudioPlaying(false);
                audioEngine.stopDemoAudio();
                setActiveAudio(null);
              }}
            />
          ) : undefined
        }
      >
        {activeTab === 'video' && (
          <VideoScreen
            items={items}
            history={history}
            playlists={playlists}
            settings={settings}
            isScanning={isScanning}
            onPlay={handlePlayMedia}
            onOpenFiles={() => fileInputRef.current?.click()}
            onAddToQueue={handleAddToQueue}
            onMarkPlayed={handleMarkPlayed}
            onMarkUnplayed={handleMarkUnplayed}
            onRename={setRenameTarget}
            onInfo={setInfoTarget}
            onDelete={setDeleteTarget}
            onShare={(i) => void handleShare(i)}
            onAddToPlaylist={(item, pid) => {
              setPlaylists((prev) =>
                prev.map((pl) =>
                  pl.id === pid && !pl.mediaIds.includes(item.id)
                    ? { ...pl, mediaIds: [...pl.mediaIds, item.id], updatedAt: Date.now() }
                    : pl
                )
              );
              notify('Added to playlist');
            }}
            onRestoreDemo={() => {
              setItems((prev) => [
                ...INITIAL_MEDIA_ITEMS.filter((d) => !prev.some((i) => i.id === d.id)),
                ...prev,
              ]);
              setHistory((prev) => ({ ...INITIAL_HISTORY, ...prev }));
              notify('Sample library restored');
            }}
          />
        )}

        {activeTab === 'audio' && (
          <AudioScreen
            items={items}
            history={history}
            playlists={playlists}
            settings={settings}
            currentMediaId={activeAudio?.id}
            isPlaying={audioPlaying}
            onPlay={handlePlayMedia}
            onOpenFiles={() => fileInputRef.current?.click()}
            onAddToQueue={handleAddToQueue}
            onMarkPlayed={handleMarkPlayed}
            onMarkUnplayed={handleMarkUnplayed}
            onRename={setRenameTarget}
            onInfo={setInfoTarget}
            onDelete={setDeleteTarget}
            onShare={(i) => void handleShare(i)}
            onAddToPlaylist={(item, pid) => {
              setPlaylists((prev) =>
                prev.map((pl) =>
                  pl.id === pid && !pl.mediaIds.includes(item.id)
                    ? { ...pl, mediaIds: [...pl.mediaIds, item.id], updatedAt: Date.now() }
                    : pl
                )
              );
              notify('Added to playlist');
            }}
            onCreatePlaylist={() => setShowPlaylistDialog(true)}
            onDeletePlaylist={(pid) => {
              setPlaylists((prev) => prev.filter((p) => p.id !== pid));
              notify('Playlist deleted');
            }}
            onRestoreDemo={() => {
              setItems((prev) => [
                ...INITIAL_MEDIA_ITEMS.filter((d) => !prev.some((i) => i.id === d.id)),
                ...prev,
              ]);
              notify('Sample library restored');
            }}
          />
        )}

        {activeTab === 'downloads' && (
          <DownloadsScreen
            libraryItems={items}
            savedStreams={savedStreams}
            downloadJobs={downloadJobs}
            onSaveStreams={setSavedStreams}
            onUpdateDownloadJobs={setDownloadJobs}
            onAddMediaItem={(newItem) =>
              setItems((prev) => [newItem, ...prev.filter((i) => i.id !== newItem.id)])
            }
            onPlayMedia={handlePlayMedia}
            onNotify={notify}
          />
        )}

        {activeTab === 'browse' && (
          <BrowseScreen
            items={items}
            recentOpenedIds={recentOpenedIds}
            settings={settings}
            onToggleHidden={() =>
              handleUpdateSettings({ showHiddenFiles: !settings.showHiddenFiles })
            }
            onOpenFiles={() => fileInputRef.current?.click()}
            onOpenFolder={() => void handleOpenFolder()}
            onOpenNetworkUrl={() => setShowUrlDialog(true)}
            onPlayMedia={(item) => handlePlayMedia(item)}
            onRequestStoragePermission={() => void handleOpenFolder()}
          />
        )}

        {activeTab === 'settings' && (
          <SettingsScreen
            settings={settings}
            cacheBytes={cacheBytes}
            historyCount={Object.keys(history).length}
            onUpdateSettings={handleUpdateSettings}
            onRescan={() => {
              setIsScanning(true);
              window.setTimeout(() => {
                setIsScanning(false);
                notify('Library scan complete');
              }, 700);
            }}
            onClearHistory={() => {
              setHistory({});
              setRecentOpenedIds([]);
              notify('Playback history cleared');
            }}
            onClearCache={() => {
              void clearAllBlobs();
              notify('Thumbnail and offline cache cleared');
            }}
            onAddScanFolder={() => void handleOpenFolder()}
            onResetLibrary={() => {
              setItems(INITIAL_MEDIA_ITEMS);
              setHistory(INITIAL_HISTORY);
              notify('Sample library restored');
            }}
          />
        )}
      </NavigationShell>

      {/* Edge-to-edge Video Player overlay */}
      {activeVideo && (
        <VideoPlayerScreen
          item={activeVideo}
          queue={videoQueue}
          initialPosition={videoInitialPosition}
          settings={settings}
          isPlaying={videoPlaying}
          onSetPlaying={setVideoPlaying}
          onUpdatePosition={updateHistoryPosition}
          onSelectMedia={(next) => {
            recordOpened(next.id);
            setActiveVideo(next);
            setVideoPlaying(true);
          }}
          onAddExternalSubtitle={handleAddExternalSubtitle}
          onUpdateSettings={handleUpdateSettings}
          onDropFiles={(files) => void handleIngestFiles(files)}
          onClose={() => {
            audioEngine.stopDemoAudio();
            setVideoPlaying(false);
            setActiveVideo(null);
          }}
          onNotify={notify}
        />
      )}

      {/* Full-screen Audio Player */}
      {activeAudio && audioExpanded && !activeVideo && (
        <FullAudioPlayer
          item={activeAudio}
          queue={audioQueue}
          isPlaying={audioPlaying}
          currentTime={audioTime}
          duration={audioDuration}
          shuffle={audioShuffle}
          loopMode={audioLoop}
          onTogglePlay={() => setAudioPlaying((p) => !p)}
          onSeek={(t) => {
            const clamped = clamp(t, 0, audioDuration || 0);
            setAudioTime(clamped);
            if (activeAudio.sourceType !== 'demo' && audioElRef.current) {
              audioElRef.current.currentTime = clamped;
            }
          }}
          onPrev={handleAudioPrev}
          onNext={handleAudioNext}
          onToggleShuffle={() => setAudioShuffle((s) => !s)}
          onCycleLoop={() =>
            setAudioLoop((l) => (l === 'off' ? 'all' : l === 'all' ? 'one' : 'off'))
          }
          onSelectTrack={(track) => handlePlayMedia(track, audioQueue)}
          onCollapse={() => setAudioExpanded(false)}
        />
      )}

      {/* Dialogs */}
      {renameTarget && (
        <RenameDialog
          initialValue={renameTarget.title}
          onSave={(title) => {
            setItems((prev) =>
              prev.map((i) => (i.id === renameTarget.id ? { ...i, title } : i))
            );
            setRenameTarget(null);
            notify('Item renamed');
          }}
          onCancel={() => setRenameTarget(null)}
        />
      )}

      {infoTarget && (
        <MediaInfoDialog item={infoTarget} onClose={() => setInfoTarget(null)} />
      )}

      {deleteTarget && (
        <ConfirmDialog
          title="Delete from library?"
          description={`Remove "${deleteTarget.title}" from Kinetik Player? Saved resume progress will also be cleared.`}
          confirmLabel="Delete"
          onConfirm={() => {
            if (deleteTarget.sourceType === 'local') {
              void deleteFileBlob(deleteTarget.id);
              if (deleteTarget.src) URL.revokeObjectURL(deleteTarget.src);
            }
            setItems((prev) => prev.filter((i) => i.id !== deleteTarget.id));
            setHistory((prev) => {
              const next = { ...prev };
              delete next[deleteTarget.id];
              return next;
            });
            if (activeAudio?.id === deleteTarget.id) {
              audioEngine.stopDemoAudio();
              setActiveAudio(null);
              setAudioPlaying(false);
            }
            setDeleteTarget(null);
            notify('Removed from library');
          }}
          onCancel={() => setDeleteTarget(null)}
        />
      )}

      {showUrlDialog && (
        <NetworkUrlDialog
          onOpenUrl={(url, title) => {
            const media = createNetworkMediaItem(url, title);
            if (!media) {
              notify('Enter a valid HTTP or HTTPS media URL');
              return;
            }
            setItems((prev) => [media, ...prev]);
            setShowUrlDialog(false);
            handlePlayMedia(media, [media, ...items.filter((i) => i.kind === media.kind)]);
          }}
          onCancel={() => setShowUrlDialog(false)}
        />
      )}

      {showPlaylistDialog && (
        <CreatePlaylistDialog
          onCreate={(name, description) => {
            const newPl: Playlist = {
              id: `pl-${Date.now()}`,
              name,
              description,
              mediaIds: [],
              createdAt: Date.now(),
              updatedAt: Date.now(),
            };
            setPlaylists((prev) => [newPl, ...prev]);
            setShowPlaylistDialog(false);
            notify(`Created "${name}"`);
          }}
          onCancel={() => setShowPlaylistDialog(false)}
        />
      )}

      {/* Subtle transient toast notification */}
      {toast && (
        <div
          role="status"
          aria-live="polite"
          className="animate-kinetik-enter fixed bottom-20 left-1/2 z-[80] max-w-[calc(100vw-24px)] -translate-x-1/2 truncate rounded-full bg-surface-highest px-5 py-2.5 text-center text-xs font-semibold text-on-surface shadow-dock md:bottom-6"
        >
          {toast}
        </div>
      )}
    </div>
  );
}
