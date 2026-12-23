import { useEffect, useMemo, useRef, useState } from 'react';
import Hls from 'hls.js';
import {
  ArrowLeft,
  Camera,
  ListVideo,
  Lock,
  Moon,
  PictureInPicture2,
  Shuffle,
  Smartphone,
  Sun,
  Unlock,
  Upload,
  X,
} from 'lucide-react';
import type {
  AppSettings,
  AspectRatioMode,
  LoopMode,
  MediaItem,
  SubtitleTrack,
} from '../../core/types/media';
import { clamp, formatTime } from '../../core/utils/format';
import { findActiveCue, parseSubtitleFile } from '../../services/subtitleParser';
import { audioEngine } from '../../services/audioEngine';
import { ErrorState } from '../../core/components/StateViews';
import { SideHudCapsule, VideoControlBar } from './controls';

interface VideoPlayerScreenProps {
  item: MediaItem;
  queue: MediaItem[];
  initialPosition: number;
  settings: AppSettings;
  isPlaying: boolean;
  onSetPlaying: (playing: boolean) => void;
  onUpdatePosition: (mediaId: string, position: number, duration: number) => void;
  onSelectMedia: (item: MediaItem) => void;
  onAddExternalSubtitle: (mediaId: string, track: SubtitleTrack) => void;
  onUpdateSettings: (patch: Partial<AppSettings>) => void;
  onDropFiles: (files: FileList) => void;
  onClose: () => void;
  onNotify: (message: string) => void;
}

const ASPECT_CLASS: Record<AspectRatioMode, string> = {
  fit: 'object-contain',
  fill: 'object-cover',
  '16:9': 'aspect-video object-cover',
  '4:3': 'aspect-[4/3] object-cover',
  '21:9': 'aspect-[21/9] object-cover',
};

const SPEED_OPTIONS = [0.5, 1, 1.25, 1.5, 2];

export function VideoPlayerScreen({
  item,
  queue,
  initialPosition,
  settings,
  isPlaying,
  onSetPlaying,
  onUpdatePosition,
  onSelectMedia,
  onAddExternalSubtitle,
  onUpdateSettings,
  onDropFiles,
  onClose,
  onNotify,
}: VideoPlayerScreenProps) {
  const containerRef = useRef<HTMLDivElement>(null);
  const videoRef = useRef<HTMLVideoElement>(null);
  const subInputRef = useRef<HTMLInputElement>(null);
  const hideTimerRef = useRef<number | null>(null);
  const lastTapRef = useRef<{ time: number; zone: 'left' | 'center' | 'right' } | null>(null);
  const gestureStartRef = useRef<{
    x: number;
    y: number;
    zone: 'brightness' | 'volume' | 'seek';
    startTime: number;
    startBrightness: number;
    startVolume: number;
    lockedAxis: null | 'horizontal' | 'vertical';
    pointerId: number;
  } | null>(null);
  const didDragRef = useRef(false);

  const [currentTime, setCurrentTime] = useState(initialPosition);
  const [duration, setDuration] = useState(item.duration || 0);
  const [volume, setVolume] = useState(0.8);
  const [muted, setMuted] = useState(false);
  const [brightness, setBrightness] = useState(1);
  const [speed, setSpeed] = useState(settings.defaultSpeed);
  const [loopMode, setLoopMode] = useState<LoopMode>('off');
  const [shuffle, setShuffle] = useState(false);
  const [aspectMode, setAspectMode] = useState<AspectRatioMode>('fit');
  const [activeSubId, setActiveSubId] = useState<string | null>(
    settings.subtitleEnabled && item.subtitles?.length ? item.subtitles[0].id : null
  );
  const [activeAudioTrackId, setActiveAudioTrackId] = useState<string | null>(
    item.audioTracks?.[0]?.id || null
  );
  const [subDelay, setSubDelay] = useState(settings.subtitleDelaySec);
  const [controlsVisible, setControlsVisible] = useState(true);
  const [locked, setLocked] = useState(false);
  const [isFullscreen, setIsFullscreen] = useState(false);
  const [rotated, setRotated] = useState(false);
  const [activePanel, setActivePanel] = useState<
    null | 'playlist' | 'subtitles' | 'tracks' | 'sleep'
  >(null);
  const [sleepRemainingSec, setSleepRemainingSec] = useState<number | null>(null);
  const [mediaError, setMediaError] = useState<string | null>(null);
  const [hudFeedback, setHudFeedback] = useState<{ label: string; value?: string } | null>(
    null
  );
  const [dragOver, setDragOver] = useState(false);
  const [volumeHudVisible, setVolumeHudVisible] = useState(false);
  const [brightnessHudVisible, setBrightnessHudVisible] = useState(false);
  const [doubleTapWave, setDoubleTapWave] = useState<{
    id: number;
    side: 'left' | 'right';
  } | null>(null);
  const [dragSeekHud, setDragSeekHud] = useState<{
    target: number;
    delta: number;
  } | null>(null);
  const volTimerRef = useRef<number | null>(null);
  const briTimerRef = useRef<number | null>(null);
  const rippleTimerRef = useRef<number | null>(null);

  const revealVolumeHud = () => {
    setVolumeHudVisible(true);
    if (volTimerRef.current) window.clearTimeout(volTimerRef.current);
    volTimerRef.current = window.setTimeout(() => setVolumeHudVisible(false), 1100);
  };

  const revealBrightnessHud = () => {
    setBrightnessHudVisible(true);
    if (briTimerRef.current) window.clearTimeout(briTimerRef.current);
    briTimerRef.current = window.setTimeout(() => setBrightnessHudVisible(false), 1100);
  };

  const isDemo = item.sourceType === 'demo';
  const isHlsStream = Boolean(
    !isDemo &&
      item.src &&
      /\.m3u8(\?.*)?$/i.test(item.src)
  );

  // Reset state when switching media
  useEffect(() => {
    setCurrentTime(initialPosition);
    setDuration(item.duration || 0);
    setMediaError(null);
    setActiveSubId(
      settings.subtitleEnabled && item.subtitles?.length ? item.subtitles[0].id : null
    );
    setActiveAudioTrackId(item.audioTracks?.[0]?.id || null);
  }, [item.id, item.duration, item.subtitles, item.audioTracks, initialPosition, settings.subtitleEnabled]);

  const showHud = (label: string, value?: string) => {
    setHudFeedback({ label, value });
    window.setTimeout(() => {
      setHudFeedback((cur) => (cur?.label === label && cur?.value === value ? null : cur));
    }, 900);
  };

  const resetAutoHide = () => {
    setControlsVisible(true);
    if (hideTimerRef.current) window.clearTimeout(hideTimerRef.current);
    if (isPlaying && !activePanel) {
      hideTimerRef.current = window.setTimeout(() => setControlsVisible(false), 3200);
    }
  };

  useEffect(() => {
    resetAutoHide();
    return () => {
      if (hideTimerRef.current) window.clearTimeout(hideTimerRef.current);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [isPlaying, activePanel]);

  // Apply EQ and volume to engine
  useEffect(() => {
    audioEngine.setEq(settings.eqEnabled, settings.eqBands);
  }, [settings.eqEnabled, settings.eqBands]);

  useEffect(() => {
    audioEngine.setVolume(volume, muted);
    const vid = videoRef.current;
    if (vid) {
      if (audioEngine.isConnected(vid)) {
        // When routed through Web Audio, keep HTMLMediaElement at unity (1.0) so GainNode controls 0%–200%
        vid.volume = 1;
      } else {
        vid.volume = clamp(volume, 0, 1);
      }
      vid.muted = muted;
    }
  }, [volume, muted]);

  // Attach HLS (.m3u8) live/VOD stream when applicable
  useEffect(() => {
    if (isDemo || !item.src) return;
    const vid = videoRef.current;
    if (!vid) return;

    if (isHlsStream) {
      if (vid.canPlayType('application/vnd.apple.mpegurl')) {
        vid.src = item.src;
        return;
      }
      if (Hls.isSupported()) {
        const hls = new Hls({ enableWorker: true, lowLatencyMode: true });
        hls.loadSource(item.src);
        hls.attachMedia(vid);
        hls.on(Hls.Events.ERROR, (_event, data) => {
          if (data.fatal) {
            if (data.type === Hls.ErrorTypes.NETWORK_ERROR) {
              setMediaError('Could not load live stream. Check the URL or server CORS policy.');
            } else if (data.type === Hls.ErrorTypes.MEDIA_ERROR) {
              hls.recoverMediaError();
            } else {
              hls.destroy();
              setMediaError('Live stream encountered a fatal playback error.');
            }
          }
        });
        return () => {
          hls.destroy();
        };
      }
      setMediaError('HLS live streaming is not supported in this browser.');
    }
  }, [isDemo, isHlsStream, item.src, item.id]);

  // Sync playback for real HTML5 video OR demo synth engine
  useEffect(() => {
    if (isDemo) {
      if (isPlaying) {
        audioEngine.startDemoAudio(item.demoScene || 'tokyo');
      } else {
        audioEngine.stopDemoAudio();
      }
      return () => audioEngine.stopDemoAudio();
    }

    const vid = videoRef.current;
    if (!vid) return;
    vid.playbackRate = speed;
    if (isPlaying) {
      const connected = audioEngine.connectMediaElement(vid);
      if (connected) {
        vid.volume = 1;
        audioEngine.setVolume(volume, muted);
      }
      void vid.play().catch(() => {
        setMediaError('Playback could not start. This format or remote stream may not be supported.');
        onSetPlaying(false);
      });
    } else {
      vid.pause();
    }
  }, [isDemo, isPlaying, item.id, item.demoScene, speed, onSetPlaying]);

  // Demo playback clock tick
  useEffect(() => {
    if (!isDemo || !isPlaying) return;
    const id = window.setInterval(() => {
      setCurrentTime((prev) => {
        const next = prev + 0.2 * speed;
        if (duration > 0 && next >= duration) {
          if (loopMode === 'one') return 0;
          handleNext();
          return 0;
        }
        return next;
      });
    }, 200);
    return () => window.clearInterval(id);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [isDemo, isPlaying, speed, duration, loopMode]);

  // Persist resume position periodically
  useEffect(() => {
    const id = window.setInterval(() => {
      if (duration > 0) {
        onUpdatePosition(item.id, currentTime, duration);
      }
    }, 2000);
    return () => window.clearInterval(id);
  }, [item.id, currentTime, duration, onUpdatePosition]);

  // Sleep timer countdown
  useEffect(() => {
    if (sleepRemainingSec === null) return;
    if (sleepRemainingSec <= 0) {
      onSetPlaying(false);
      setSleepRemainingSec(null);
      onNotify('Sleep timer paused playback');
      return;
    }
    const id = window.setTimeout(() => {
      setSleepRemainingSec((v) => (v !== null ? v - 1 : null));
    }, 1000);
    return () => window.clearTimeout(id);
  }, [sleepRemainingSec, onSetPlaying, onNotify]);

  // Fullscreen listener
  useEffect(() => {
    const onFsChange = () => {
      setIsFullscreen(Boolean(document.fullscreenElement));
    };
    document.addEventListener('fullscreenchange', onFsChange);
    return () => document.removeEventListener('fullscreenchange', onFsChange);
  }, []);

  const seekTo = (time: number) => {
    const target = clamp(time, 0, duration || 0);
    setCurrentTime(target);
    if (!isDemo && videoRef.current) {
      videoRef.current.currentTime = target;
    }
  };

  const skipBy = (delta: number) => {
    seekTo(currentTime + delta);
    showHud(delta > 0 ? `+${delta}s` : `${delta}s`, formatTime(clamp(currentTime + delta, 0, duration)));
  };

  const handleNext = () => {
    if (queue.length === 0) return;
    if (shuffle && queue.length > 1) {
      const others = queue.filter((i) => i.id !== item.id);
      const next = others[Math.floor(Math.random() * others.length)];
      onSelectMedia(next);
      return;
    }
    const idx = queue.findIndex((i) => i.id === item.id);
    if (idx === -1) return;
    if (idx + 1 < queue.length) {
      onSelectMedia(queue[idx + 1]);
    } else if (loopMode === 'all') {
      onSelectMedia(queue[0]);
    } else {
      onSetPlaying(false);
    }
  };

  const handlePrev = () => {
    if (currentTime > 4) {
      seekTo(0);
      return;
    }
    const idx = queue.findIndex((i) => i.id === item.id);
    if (idx > 0) {
      onSelectMedia(queue[idx - 1]);
    } else if (queue.length > 0) {
      onSelectMedia(queue[queue.length - 1]);
    }
  };

  const toggleFullscreen = async () => {
    try {
      if (!document.fullscreenElement) {
        await containerRef.current?.requestFullscreen();
      } else {
        await document.exitFullscreen();
      }
    } catch {
      onNotify('Fullscreen unavailable in this context');
    }
  };

  const togglePip = async () => {
    if (isDemo || !videoRef.current) {
      onNotify('Picture-in-picture works with local or streamed video files');
      return;
    }
    try {
      if (document.pictureInPictureElement) {
        await document.exitPictureInPicture();
      } else {
        await videoRef.current.requestPictureInPicture();
      }
    } catch {
      onNotify('Picture-in-picture not supported for this stream');
    }
  };

  const captureScreenshot = () => {
    try {
      const canvas = document.createElement('canvas');
      if (!isDemo && videoRef.current && videoRef.current.videoWidth > 0) {
        canvas.width = videoRef.current.videoWidth;
        canvas.height = videoRef.current.videoHeight;
        canvas.getContext('2d')?.drawImage(videoRef.current, 0, 0);
      } else {
        canvas.width = 1280;
        canvas.height = 720;
        const ctx = canvas.getContext('2d');
        if (ctx) {
          ctx.fillStyle = '#000000';
          ctx.fillRect(0, 0, 1280, 720);
          ctx.fillStyle = '#F95D1E';
          ctx.font = 'bold 28px sans-serif';
          ctx.fillText(`Kinetik Player · ${item.title} (${formatTime(currentTime)})`, 48, 660);
        }
      }
      const link = document.createElement('a');
      link.download = `${item.title.replace(/\s+/g, '_')}_${formatTime(currentTime).replace(/:/g, '-')}.png`;
      link.href = canvas.toDataURL('image/png');
      link.click();
      onNotify('Screenshot saved');
    } catch {
      onNotify('Unable to capture frame from this stream');
    }
  };

  const cycleAspect = () => {
    const order: AspectRatioMode[] = ['fit', 'fill', '16:9', '4:3', '21:9'];
    const next = order[(order.indexOf(aspectMode) + 1) % order.length];
    setAspectMode(next);
    showHud('Aspect ratio', next.toUpperCase());
  };

  const cycleLoop = () => {
    const order: LoopMode[] = ['off', 'all', 'one'];
    const next = order[(order.indexOf(loopMode) + 1) % order.length];
    setLoopMode(next);
    showHud('Loop', next === 'off' ? 'Off' : next === 'one' ? 'Single' : 'All');
  };

  const handleSubtitleFile = async (file: File | undefined) => {
    if (!file) return;
    const text = await file.text();
    const cues = parseSubtitleFile(text);
    if (cues.length === 0) {
      onNotify('No valid subtitle cues found in file');
      return;
    }
    const newTrack: SubtitleTrack = {
      id: `ext-${Date.now()}`,
      label: file.name,
      language: 'ext',
      cues,
      external: true,
    };
    onAddExternalSubtitle(item.id, newTrack);
    setActiveSubId(newTrack.id);
    onNotify(`Loaded ${cues.length} subtitle cues`);
  };

  // Keyboard shortcuts (Windows/desktop)
  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if (locked) return;
      if (e.target instanceof HTMLInputElement || e.target instanceof HTMLTextAreaElement) return;
      switch (e.key.toLowerCase()) {
        case ' ':
        case 'k':
          e.preventDefault();
          onSetPlaying(!isPlaying);
          showHud(isPlaying ? 'Paused' : 'Playing');
          break;
        case 'arrowleft':
          e.preventDefault();
          skipBy(-settings.skipSeconds);
          break;
        case 'arrowright':
          e.preventDefault();
          skipBy(settings.skipSeconds);
          break;
        case 'arrowup':
          e.preventDefault();
          setVolume((v) => clamp(v + 0.05, 0, 2));
          setMuted(false);
          revealVolumeHud();
          break;
        case 'arrowdown':
          e.preventDefault();
          setVolume((v) => clamp(v - 0.05, 0, 2));
          revealVolumeHud();
          break;
        case 'm':
          setMuted((m) => !m);
          revealVolumeHud();
          break;
        case 'f':
          void toggleFullscreen();
          break;
        case 'p':
          void togglePip();
          break;
        case 'c':
          setActiveSubId((cur) => {
            if (cur) {
              showHud('Subtitles', 'Off');
              return null;
            }
            const first = item.subtitles?.[0]?.id || null;
            showHud('Subtitles', first ? 'On' : 'None available');
            return first;
          });
          break;
        case 's':
          captureScreenshot();
          break;
        case '[':
          setSpeed((s) => {
            const next = clamp(Number((s - 0.25).toFixed(2)), 0.5, 2);
            showHud('Speed', `${next}×`);
            return next;
          });
          break;
        case ']':
          setSpeed((s) => {
            const next = clamp(Number((s + 0.25).toFixed(2)), 0.5, 2);
            showHud('Speed', `${next}×`);
            return next;
          });
          break;
        case 'escape':
          if (activePanel) setActivePanel(null);
          else onClose();
          break;
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  });

  // Mouse wheel volume control
  const handleWheel = (e: React.WheelEvent) => {
    if (locked || activePanel) return;
    const step = settings.mouseWheelVolumeStep / 100;
    const delta = e.deltaY < 0 ? step : -step;
    setMuted(false);
    setVolume((v) => clamp(v + delta, 0, 2));
    revealVolumeHud();
  };

  // Unified touch + PC pointer gestures:
  // Swipe/drag right side -> adjusts volume (capsule displays on LEFT)
  // Swipe/drag left side  -> adjusts brightness (capsule displays on RIGHT)
  // Swipe/drag horizontal -> seeks timeline
  const handlePointerDown = (e: React.PointerEvent<HTMLDivElement>) => {
    if (!settings.touchGesturesEnabled || locked || activePanel) return;
    if (e.pointerType === 'mouse' && e.button !== 0) return;
    didDragRef.current = false;
    const width = window.innerWidth;
    const zone =
      e.clientX < width * 0.35
        ? 'brightness'
        : e.clientX > width * 0.65
        ? 'volume'
        : 'seek';
    gestureStartRef.current = {
      x: e.clientX,
      y: e.clientY,
      zone,
      startTime: currentTime,
      startBrightness: brightness,
      startVolume: volume,
      lockedAxis: null,
      pointerId: e.pointerId,
    };
  };

  const handlePointerMove = (e: React.PointerEvent<HTMLDivElement>) => {
    const start = gestureStartRef.current;
    if (
      !start ||
      start.pointerId !== e.pointerId ||
      !settings.touchGesturesEnabled ||
      locked
    ) {
      return;
    }
    const dx = e.clientX - start.x;
    const dy = start.y - e.clientY;

    // Lock drag axis after small deadzone so horizontal seek & vertical volume/brightness never clash
    if (!start.lockedAxis && (Math.abs(dx) > 10 || Math.abs(dy) > 10)) {
      start.lockedAxis = Math.abs(dx) >= Math.abs(dy) ? 'horizontal' : 'vertical';
      try {
        e.currentTarget.setPointerCapture(e.pointerId);
      } catch {
        // Ignore if pointer capture is unavailable
      }
    }

    if (start.lockedAxis === 'horizontal') {
      didDragRef.current = true;
      const safeDuration = duration > 0 ? duration : 0;
      const span = Math.max(30, Math.min(safeDuration || 120, 180));
      const seekDelta = (dx / Math.max(1, window.innerWidth)) * span;
      const target =
        safeDuration > 0
          ? clamp(start.startTime + seekDelta, 0, safeDuration)
          : Math.max(0, start.startTime + seekDelta);
      seekTo(target);
      setDragSeekHud({
        target,
        delta: Math.round(target - start.startTime),
      });
    } else if (start.lockedAxis === 'vertical' && start.zone === 'brightness') {
      didDragRef.current = true;
      const next = clamp(start.startBrightness + dy / 240, 0.35, 1.35);
      setBrightness(next);
      revealBrightnessHud();
    } else if (start.lockedAxis === 'vertical' && start.zone === 'volume') {
      didDragRef.current = true;
      const next = clamp(start.startVolume + dy / 160, 0, 2);
      setMuted(false);
      setVolume(next);
      revealVolumeHud();
    }
  };

  const handlePointerUp = (e: React.PointerEvent<HTMLDivElement>) => {
    const start = gestureStartRef.current;
    if (start && start.pointerId === e.pointerId) {
      try {
        if (e.currentTarget.hasPointerCapture(e.pointerId)) {
          e.currentTarget.releasePointerCapture(e.pointerId);
        }
      } catch {
        // Ignore
      }
    }
    gestureStartRef.current = null;
    setDragSeekHud(null);
  };

  const handleStageTap = (e: React.MouseEvent<HTMLDivElement>) => {
    if (didDragRef.current) {
      didDragRef.current = false;
      return;
    }
    if (activePanel) {
      setActivePanel(null);
      return;
    }
    const rect = e.currentTarget.getBoundingClientRect();
    const relX = (e.clientX - rect.left) / (rect.width || 1);
    const zone: 'left' | 'center' | 'right' =
      relX < 0.3 ? 'left' : relX > 0.7 ? 'right' : 'center';

    const now = Date.now();
    const prev = lastTapRef.current;

    if (!locked && prev && prev.zone === zone && now - prev.time < 320) {
      if (zone === 'center') {
        const nextPlaying = !isPlaying;
        onSetPlaying(nextPlaying);
        showHud(nextPlaying ? 'Playing' : 'Paused');
      } else {
        const step = settings.doubleTapSkipSec || 10;
        seekTo(currentTime + (zone === 'right' ? step : -step));
        setDoubleTapWave({ id: now, side: zone });
        if (rippleTimerRef.current) window.clearTimeout(rippleTimerRef.current);
        rippleTimerRef.current = window.setTimeout(() => setDoubleTapWave(null), 420);
      }
      lastTapRef.current = null;
      return;
    }

    lastTapRef.current = { time: now, zone };
    if (controlsVisible) setControlsVisible(false);
    else resetAutoHide();
  };

  const activeSubtitleTrack = useMemo(
    () => item.subtitles?.find((s) => s.id === activeSubId) || null,
    [item.subtitles, activeSubId]
  );

  const activeCue = useMemo(
    () => findActiveCue(activeSubtitleTrack?.cues, currentTime, subDelay),
    [activeSubtitleTrack, currentTime, subDelay]
  );

  const subFontClass =
    settings.subtitleSize === 'small'
      ? 'text-sm md:text-base'
      : settings.subtitleSize === 'large'
      ? 'text-lg md:text-2xl'
      : 'text-base md:text-xl';

  const skipStep = settings.skipSeconds;

  return (
    <div
      ref={containerRef}
      onMouseMove={resetAutoHide}
      onWheel={handleWheel}
      onDragOver={(e) => {
        e.preventDefault();
        setDragOver(true);
      }}
      onDragLeave={() => setDragOver(false)}
      onDrop={(e) => {
        e.preventDefault();
        setDragOver(false);
        if (e.dataTransfer.files?.length) onDropFiles(e.dataTransfer.files);
      }}
      className="fixed inset-0 z-50 h-dvh w-screen overflow-hidden bg-player-black select-none"
    >
      {/* Hidden external subtitle picker */}
      <input
        ref={subInputRef}
        type="file"
        accept=".srt,.vtt"
        className="hidden"
        onChange={(e) => {
          void handleSubtitleFile(e.target.files?.[0]);
          e.target.value = '';
        }}
      />

      {/* Edge-to-edge video viewport */}
      <div
        onClick={handleStageTap}
        onPointerDown={handlePointerDown}
        onPointerMove={handlePointerMove}
        onPointerUp={handlePointerUp}
        onPointerCancel={handlePointerUp}
        className="relative flex h-full w-full items-center justify-center bg-player-black overflow-hidden touch-none"
        style={{
          filter: `brightness(${brightness})`,
          transform: rotated ? 'rotate(90deg) scale(1.25)' : 'none',
          transition: 'transform 220ms cubic-bezier(0.2, 0, 0, 1)',
        }}
      >
        {mediaError ? (
          <div onClick={(e) => e.stopPropagation()} className="z-20">
            <ErrorState
              title="Unplayable file"
              description={mediaError}
              actionLabel="Back to library"
              onAction={onClose}
            />
          </div>
        ) : isDemo ? (
          <div className="relative h-full w-full overflow-hidden">
            {item.thumbnailUrl && (
              <img
                src={item.thumbnailUrl}
                alt={item.title}
                referrerPolicy="no-referrer"
                className={`h-full w-full transition-transform duration-[12000ms] ease-linear ${
                  ASPECT_CLASS[aspectMode]
                } ${isPlaying ? 'scale-110' : 'scale-100'}`}
              />
            )}
            <div className="pointer-events-none absolute inset-0 bg-gradient-to-t from-player-black/40 via-transparent to-player-black/30" />
          </div>
        ) : (
          <video
            ref={videoRef}
            src={isHlsStream ? undefined : item.src}
            playsInline
            onLoadedMetadata={(e) => {
              const v = e.currentTarget;
              const d = Number.isFinite(v.duration) ? v.duration : item.duration;
              setDuration(d);
              if (initialPosition > 0 && initialPosition < d - 2) {
                v.currentTime = initialPosition;
              }
            }}
            onTimeUpdate={(e) => setCurrentTime(e.currentTarget.currentTime)}
            onEnded={() => {
              if (loopMode === 'one') {
                seekTo(0);
                void videoRef.current?.play();
              } else {
                handleNext();
              }
            }}
            onError={() =>
              setMediaError(
                'This browser cannot decode the video codec or the remote server blocked playback.'
              )
            }
            className={`h-full w-full ${ASPECT_CLASS[aspectMode]}`}
          />
        )}

        {/* Active subtitle cue */}
        {activeCue && !mediaError && (
          <div
            className={`pointer-events-none absolute inset-x-4 z-20 flex justify-center transition-all duration-150 sm:inset-x-6 ${
              controlsVisible
                ? 'bottom-28 md:bottom-24 [@media(max-height:460px)]:bottom-20'
                : 'bottom-8 md:bottom-10 [@media(max-height:460px)]:bottom-5'
            }`}
          >
            <div
              className={`max-w-3xl rounded-xl px-4 py-1.5 text-center font-medium leading-snug whitespace-pre-line ${subFontClass}`}
              style={{
                color: settings.subtitleColor,
                backgroundColor: `rgba(12, 14, 15, ${settings.subtitleBackgroundOpacity})`,
              }}
            >
              {activeCue.text}
            </div>
          </div>
        )}

        {/* Subtle monochrome VLC-style wave on double-tap skip */}
        {doubleTapWave && (
          <div
            key={doubleTapWave.id}
            className={`pointer-events-none absolute inset-y-0 z-30 w-[34%] max-w-[300px] overflow-hidden flex items-center ${
              doubleTapWave.side === 'left'
                ? 'left-0 justify-center'
                : 'right-0 justify-center'
            }`}
          >
            {/* Soft curved translucent veil (no color) */}
            <div
              className={`absolute inset-y-[-14%] w-full animate-kinetik-seek-veil ${
                doubleTapWave.side === 'left'
                  ? 'left-0 rounded-r-[100%] bg-gradient-to-r from-white/[0.11] via-white/[0.06] to-transparent'
                  : 'right-0 rounded-l-[100%] bg-gradient-to-l from-white/[0.11] via-white/[0.06] to-transparent'
              }`}
            />
            {/* Soft expanding monochrome ripple */}
            <div className="absolute h-48 w-48 rounded-full bg-white animate-kinetik-seek-ripple" />
            {/* Three cascading white chevrons forming a simple directional wave */}
            <div className="relative flex items-center gap-0.5 text-white drop-shadow-[0_1px_4px_rgba(0,0,0,0.45)]">
              {[0, 1, 2].map((idx) => {
                const order = doubleTapWave.side === 'right' ? idx : 2 - idx;
                return (
                  <svg
                    key={idx}
                    viewBox="0 0 12 20"
                    className="h-5 w-3.5 animate-kinetik-seek-chevron"
                    style={{ animationDelay: `${order * 55}ms` }}
                    fill="none"
                    stroke="currentColor"
                    strokeWidth="2.2"
                    strokeLinecap="round"
                    strokeLinejoin="round"
                    aria-hidden="true"
                  >
                    {doubleTapWave.side === 'right' ? (
                      <path d="M3 3l6 7-6 7" />
                    ) : (
                      <path d="M9 3l-6 7 6 7" />
                    )}
                  </svg>
                );
              })}
            </div>
          </div>
        )}

        {/* Live horizontal drag-to-seek preview */}
        {dragSeekHud && (
          <div className="pointer-events-none absolute top-1/2 left-1/2 z-30 max-w-[calc(100vw-32px)] -translate-x-1/2 -translate-y-1/2 flex flex-col items-center gap-2 rounded-2xl bg-obsidian/75 px-5 py-3 text-on-surface backdrop-blur-md ring-1 ring-white/15">
            <div className="flex items-baseline gap-2 font-mono tabular-nums">
              <span className="text-base font-bold text-on-surface">
                {formatTime(dragSeekHud.target)}
              </span>
              <span className="text-xs font-semibold text-accent">
                {dragSeekHud.delta >= 0 ? `+${dragSeekHud.delta}s` : `${dragSeekHud.delta}s`}
              </span>
            </div>
            {duration > 0 && (
              <div className="h-1 w-32 max-w-full overflow-hidden rounded-full bg-white/20">
                <div
                  className="h-full rounded-full bg-accent transition-[width] duration-75"
                  style={{ width: `${clamp((dragSeekHud.target / duration) * 100, 0, 100)}%` }}
                />
              </div>
            )}
          </div>
        )}

        {/* Transient gesture / shortcut HUD */}
        {hudFeedback && !dragSeekHud && (
          <div className="pointer-events-none absolute top-20 left-1/2 z-30 max-w-[calc(100vw-32px)] -translate-x-1/2 truncate rounded-full bg-obsidian/90 px-4 py-2 text-xs font-semibold text-on-surface backdrop-blur-md">
            <span>{hudFeedback.label}</span>
            {hudFeedback.value && (
              <span className="ml-2 font-mono text-accent tabular-nums">
                {hudFeedback.value}
              </span>
            )}
          </div>
        )}

        {/* Drag and drop overlay */}
        {dragOver && (
          <div className="pointer-events-none absolute inset-0 z-40 flex items-center justify-center bg-player-black/80">
            <div className="rounded-3xl border border-dashed border-accent px-8 py-6 text-center">
              <p className="font-display text-lg font-bold text-on-surface">
                Drop media to play
              </p>
              <p className="mt-1 text-xs text-on-surface-variant">
                Supports MP4, WebM, MOV, MP3, FLAC, and WAV
              </p>
            </div>
          </div>
        )}
      </div>

      {/* Lock overlay button (always visible when locked) */}
      {locked && (
        <button
          type="button"
          aria-label="Unlock controls"
          onClick={() => {
            setLocked(false);
            resetAutoHide();
          }}
          className="absolute left-5 top-1/2 z-40 -translate-y-1/2 flex h-12 w-12 items-center justify-center rounded-full bg-obsidian/90 text-accent shadow-dock cursor-pointer"
        >
          <Unlock className="h-5 w-5" />
        </button>
      )}

      {/* Floating chrome: top bar & bottom transport dock */}
      {!locked && !mediaError && (
        <>
          {/* Top gradient bar */}
          <div
            className={`absolute inset-x-0 top-0 z-30 flex items-center justify-between gap-1.5 bg-gradient-to-b from-player-black/85 via-player-black/45 to-transparent px-2.5 pt-3 pb-8 transition-opacity duration-200 sm:gap-3 sm:px-4 sm:pt-4 sm:pb-10 md:px-6 [@media(max-height:460px)]:px-4 [@media(max-height:460px)]:pt-2.5 [@media(max-height:460px)]:pb-5 ${
              controlsVisible ? 'opacity-100' : 'opacity-0 pointer-events-none'
            }`}
          >
            <div className="flex min-w-0 items-center gap-1.5 sm:gap-3">
              <button
                type="button"
                aria-label="Back to library"
                onClick={onClose}
                className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full text-on-surface transition-colors hover:bg-on-surface/15 cursor-pointer sm:h-10 sm:w-10"
              >
                <ArrowLeft className="h-5 w-5" />
              </button>
              <div className="min-w-0">
                <h1 className="truncate font-display text-sm font-bold text-on-surface sm:text-base md:text-lg">
                  {item.title}
                </h1>
                <p className="truncate text-[11px] text-on-surface-variant sm:text-xs">
                  {item.folder}
                  {sleepRemainingSec !== null
                    ? ` · Sleep in ${formatTime(sleepRemainingSec)}`
                    : ''}
                </p>
              </div>
            </div>

            <div className="flex items-center gap-0.5 sm:gap-1 shrink-0">
              <button
                type="button"
                aria-label="Toggle shuffle"
                onClick={() => setShuffle((s) => !s)}
                className={`hidden h-9 w-9 items-center justify-center rounded-full sm:flex cursor-pointer ${
                  shuffle
                    ? 'text-accent bg-on-surface/15'
                    : 'text-on-surface-variant hover:bg-on-surface/15 hover:text-on-surface'
                }`}
              >
                <Shuffle className="h-4 w-4" />
              </button>
              <button
                type="button"
                aria-label="Picture in picture"
                onClick={() => void togglePip()}
                className="hidden h-9 w-9 items-center justify-center rounded-full text-on-surface-variant hover:bg-on-surface/15 hover:text-on-surface cursor-pointer md:flex"
              >
                <PictureInPicture2 className="h-[18px] w-[18px]" />
              </button>
              <button
                type="button"
                aria-label="Capture screenshot"
                onClick={captureScreenshot}
                className="hidden h-9 w-9 items-center justify-center rounded-full text-on-surface-variant hover:bg-on-surface/15 hover:text-on-surface cursor-pointer sm:flex"
              >
                <Camera className="h-[18px] w-[18px]" />
              </button>
              <button
                type="button"
                aria-label="Lock screen controls"
                onClick={() => setLocked(true)}
                className="flex h-8 w-8 items-center justify-center rounded-full text-on-surface-variant hover:bg-on-surface/15 hover:text-on-surface cursor-pointer sm:h-9 sm:w-9"
              >
                <Lock className="h-[17px] w-[17px] sm:h-[18px] sm:w-[18px]" />
              </button>
              <button
                type="button"
                aria-label="Rotate viewport"
                onClick={() => setRotated((r) => !r)}
                className="flex h-8 w-8 items-center justify-center rounded-full text-on-surface-variant hover:bg-on-surface/15 hover:text-on-surface cursor-pointer sm:h-9 sm:w-9 md:hidden"
              >
                <Smartphone className="h-[17px] w-[17px] sm:h-[18px] sm:w-[18px]" />
              </button>
              <button
                type="button"
                aria-label="Sleep timer"
                onClick={() =>
                  setActivePanel((p) => (p === 'sleep' ? null : 'sleep'))
                }
                className={`flex h-8 w-8 items-center justify-center rounded-full transition-colors cursor-pointer sm:h-9 sm:w-9 ${
                  sleepRemainingSec !== null
                    ? 'text-accent bg-on-surface/15'
                    : 'text-on-surface-variant hover:bg-on-surface/15 hover:text-on-surface'
                }`}
              >
                <Moon className="h-[17px] w-[17px] sm:h-[18px] sm:w-[18px]" />
              </button>
              <button
                type="button"
                aria-label="Playlist queue"
                onClick={() =>
                  setActivePanel((p) => (p === 'playlist' ? null : 'playlist'))
                }
                className={`flex h-8 w-8 items-center justify-center rounded-full transition-colors cursor-pointer sm:h-9 sm:w-9 ${
                  activePanel === 'playlist'
                    ? 'text-accent bg-on-surface/15'
                    : 'text-on-surface-variant hover:bg-on-surface/15 hover:text-on-surface'
                }`}
              >
                <ListVideo className="h-[17px] w-[17px] sm:h-[18px] sm:w-[18px]" />
              </button>
            </div>
          </div>

          {/* Ultra-slim transparent side capsules:
              Volume bar displays on LEFT (controlled by right-side swipe/drag)
              Brightness bar displays on RIGHT (controlled by left-side swipe/drag) */}
          <SideHudCapsule
            kind="volume"
            side="left"
            value={volume}
            min={0}
            max={2}
            muted={muted}
            visible={volumeHudVisible}
            onInteractStart={revealVolumeHud}
            onChange={(next) => {
              setMuted(false);
              setVolume(next);
              revealVolumeHud();
            }}
          />
          <SideHudCapsule
            kind="brightness"
            side="right"
            value={brightness}
            min={0.35}
            max={1.35}
            visible={brightnessHudVisible}
            onInteractStart={revealBrightnessHud}
            onChange={(next) => {
              setBrightness(next);
              revealBrightnessHud();
            }}
          />

          {/* Background-free modular bottom controls */}
          <VideoControlBar
            currentTime={currentTime}
            duration={duration}
            speed={speed}
            aspectMode={aspectMode}
            isPlaying={isPlaying}
            loopMode={loopMode}
            subtitlesActive={Boolean(activeSubId)}
            isFullscreen={isFullscreen}
            visible={controlsVisible}
            onSeek={seekTo}
            onSpeedChange={(rate) => {
              setSpeed(rate);
              showHud('Speed', `${rate}×`);
            }}
            onCycleAspect={cycleAspect}
            onPrev={handlePrev}
            onTogglePlay={() => onSetPlaying(!isPlaying)}
            onNext={handleNext}
            onCycleLoop={cycleLoop}
            onToggleSubtitles={() =>
              setActivePanel((p) => (p === 'subtitles' ? null : 'subtitles'))
            }
            onToggleFullscreen={() => void toggleFullscreen()}
          />

          {/* Slide-over utility panels (Playlist, Subtitles, Sleep timer) */}
          {activePanel && (
            <div className="animate-kinetik-enter absolute right-0 top-0 bottom-0 z-40 flex w-full max-w-xs flex-col bg-obsidian/95 p-4 pb-safe backdrop-blur-md shadow-dock border-l border-outline-variant/20 sm:p-5 [@media(max-height:460px)]:p-3.5">
              <div className="mb-3 flex shrink-0 items-center justify-between sm:mb-4">
                <h2 className="font-display text-base font-bold text-on-surface">
                  {activePanel === 'playlist'
                    ? 'Playlist'
                    : activePanel === 'subtitles'
                    ? 'Subtitles & audio'
                    : 'Sleep timer'}
                </h2>
                <button
                  type="button"
                  onClick={() => setActivePanel(null)}
                  className="flex h-8 w-8 items-center justify-center rounded-full text-on-surface-variant hover:bg-surface-high cursor-pointer"
                >
                  <X className="h-4 w-4" />
                </button>
              </div>

              {activePanel === 'playlist' && (
                <div className="flex-1 space-y-1.5 overflow-y-auto pr-1">
                  {queue.map((qItem) => {
                    const active = qItem.id === item.id;
                    return (
                      <button
                        key={qItem.id}
                        type="button"
                        onClick={() => onSelectMedia(qItem)}
                        className={`flex w-full items-center gap-3 rounded-xl p-2 text-left transition-colors cursor-pointer ${
                          active ? 'bg-surface-high' : 'hover:bg-surface-low'
                        }`}
                      >
                        <div className="h-11 w-16 shrink-0 overflow-hidden rounded-lg bg-surface-container">
                          {qItem.thumbnailUrl && (
                            <img
                              src={qItem.thumbnailUrl}
                              alt={qItem.title}
                              className="h-full w-full object-cover"
                            />
                          )}
                        </div>
                        <div className="min-w-0 flex-1">
                          <p
                            className={`truncate text-xs font-semibold ${
                              active ? 'text-accent' : 'text-on-surface'
                            }`}
                          >
                            {qItem.title}
                          </p>
                          <p className="font-mono text-[11px] text-outline tabular-nums">
                            {formatTime(qItem.duration)}
                          </p>
                        </div>
                      </button>
                    );
                  })}
                </div>
              )}

              {activePanel === 'subtitles' && (
                <div className="flex-1 space-y-6 overflow-y-auto">
                  <div>
                    <p className="mb-2 text-xs font-semibold text-on-surface-variant">
                      Subtitle track
                    </p>
                    <div className="space-y-1">
                      <button
                        type="button"
                        onClick={() => setActiveSubId(null)}
                        className={`w-full rounded-xl px-3 py-2 text-left text-sm cursor-pointer ${
                          activeSubId === null
                            ? 'bg-surface-high text-accent font-semibold'
                            : 'text-on-surface-variant hover:bg-surface-low'
                        }`}
                      >
                        Off
                      </button>
                      {(item.subtitles || []).map((track) => (
                        <button
                          key={track.id}
                          type="button"
                          onClick={() => setActiveSubId(track.id)}
                          className={`w-full truncate rounded-xl px-3 py-2 text-left text-sm cursor-pointer ${
                            activeSubId === track.id
                              ? 'bg-surface-high text-accent font-semibold'
                              : 'text-on-surface-variant hover:bg-surface-low'
                          }`}
                        >
                          {track.label}
                        </button>
                      ))}
                    </div>

                    <button
                      type="button"
                      onClick={() => subInputRef.current?.click()}
                      className="mt-3 flex w-full items-center justify-center gap-2 rounded-full bg-surface-high px-4 py-2 text-xs font-semibold text-on-surface hover:bg-surface-highest cursor-pointer"
                    >
                      <Upload className="h-3.5 w-3.5" />
                      <span>Load external (.srt / .vtt)</span>
                    </button>
                  </div>

                  <div>
                    <p className="mb-2 text-xs font-semibold text-on-surface-variant">
                      Subtitle delay
                    </p>
                    <div className="flex items-center justify-between rounded-xl bg-surface-low px-3 py-2 font-mono text-xs tabular-nums">
                      <button
                        type="button"
                        onClick={() => setSubDelay((d) => Number((d - 0.25).toFixed(2)))}
                        className="h-7 w-7 rounded-full bg-surface-high text-on-surface hover:bg-surface-highest cursor-pointer"
                      >
                        −
                      </button>
                      <span>
                        {subDelay > 0 ? '+' : ''}
                        {subDelay.toFixed(2)}s
                      </span>
                      <button
                        type="button"
                        onClick={() => setSubDelay((d) => Number((d + 0.25).toFixed(2)))}
                        className="h-7 w-7 rounded-full bg-surface-high text-on-surface hover:bg-surface-highest cursor-pointer"
                      >
                        +
                      </button>
                    </div>
                  </div>

                  <div>
                    <p className="mb-2 text-xs font-semibold text-on-surface-variant">
                      Subtitle size
                    </p>
                    <div className="grid grid-cols-3 gap-1 rounded-full bg-surface-low p-1">
                      {(['small', 'medium', 'large'] as const).map((sz) => (
                        <button
                          key={sz}
                          type="button"
                          onClick={() => onUpdateSettings({ subtitleSize: sz })}
                          className={`rounded-full py-1.5 text-xs font-semibold capitalize cursor-pointer ${
                            settings.subtitleSize === sz
                              ? 'bg-surface-highest text-on-surface'
                              : 'text-on-surface-variant'
                          }`}
                        >
                          {sz}
                        </button>
                      ))}
                    </div>
                  </div>

                  {item.audioTracks && item.audioTracks.length > 0 && (
                    <div>
                      <p className="mb-2 text-xs font-semibold text-on-surface-variant">
                        Audio track
                      </p>
                      <div className="space-y-1">
                        {item.audioTracks.map((at) => (
                          <button
                            key={at.id}
                            type="button"
                            onClick={() => {
                              setActiveAudioTrackId(at.id);
                              showHud('Audio track', at.label);
                            }}
                            className={`w-full rounded-xl px-3 py-2 text-left text-xs cursor-pointer ${
                              activeAudioTrackId === at.id
                                ? 'bg-surface-high text-accent font-semibold'
                                : 'text-on-surface-variant hover:bg-surface-low'
                            }`}
                          >
                            <p className="truncate">{at.label}</p>
                            <p className="text-[11px] opacity-70">
                              {at.codec} · {at.channels}
                            </p>
                          </button>
                        ))}
                      </div>
                    </div>
                  )}

                  {/* Quick brightness control on desktop */}
                  <div>
                    <div className="mb-2 flex items-center justify-between text-xs text-on-surface-variant">
                      <span className="inline-flex items-center gap-1.5">
                        <Sun className="h-3.5 w-3.5" /> Brightness
                      </span>
                      <span className="font-mono tabular-nums">
                        {Math.round(brightness * 100)}%
                      </span>
                    </div>
                    <input
                      type="range"
                      min={0.4}
                      max={1.3}
                      step={0.05}
                      value={brightness}
                      onChange={(e) => setBrightness(Number(e.target.value))}
                      className="kinetik-slider w-full"
                    />
                  </div>
                </div>
              )}

              {activePanel === 'sleep' && (
                <div className="flex-1 space-y-2 overflow-y-auto pr-1">
                  {[0, 15, 30, 45, 60].map((mins) => (
                    <button
                      key={mins}
                      type="button"
                      onClick={() => {
                        setSleepRemainingSec(mins === 0 ? null : mins * 60);
                        setActivePanel(null);
                        onNotify(
                          mins === 0 ? 'Sleep timer turned off' : `Sleep timer set for ${mins} min`
                        );
                      }}
                      className={`w-full rounded-xl px-4 py-3 text-left text-sm font-semibold cursor-pointer ${
                        (mins === 0 && sleepRemainingSec === null)
                          ? 'bg-surface-high text-accent'
                          : 'bg-surface-low text-on-surface hover:bg-surface-high'
                      }`}
                    >
                      {mins === 0 ? 'Off' : `${mins} minutes`}
                    </button>
                  ))}
                </div>
              )}
            </div>
          )}
        </>
      )}
    </div>
  );
}
