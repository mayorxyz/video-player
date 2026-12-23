import type { SubtitleCue } from '../core/types/media';

function parseTimestamp(raw: string): number {
  // Supports HH:MM:SS,mmm or HH:MM:SS.mmm or MM:SS.mmm
  const cleaned = raw.trim().replace(',', '.');
  const parts = cleaned.split(':').map(Number);
  if (parts.some((n) => Number.isNaN(n))) return 0;
  if (parts.length === 3) {
    return parts[0] * 3600 + parts[1] * 60 + parts[2];
  }
  if (parts.length === 2) {
    return parts[0] * 60 + parts[1];
  }
  return 0;
}

export function parseSubtitleFile(content: string): SubtitleCue[] {
  const normalized = content.replace(/\r\n/g, '\n').replace(/\r/g, '\n');
  const blocks = normalized
    .replace(/^WEBVTT[^\n]*\n+/, '')
    .split(/\n{2,}/);

  const cues: SubtitleCue[] = [];
  let idCounter = 1;

  for (const block of blocks) {
    const lines = block.trim().split('\n').filter(Boolean);
    if (lines.length < 2) continue;

    let timeLineIndex = 0;
    if (!lines[0].includes('-->') && lines[1].includes('-->')) {
      timeLineIndex = 1;
    }
    const timeLine = lines[timeLineIndex];
    if (!timeLine.includes('-->')) continue;

    const [startRaw, endRaw] = timeLine.split('-->');
    const start = parseTimestamp(startRaw);
    const end = parseTimestamp(endRaw.trim().split(/\s+/)[0]);
    const text = lines
      .slice(timeLineIndex + 1)
      .join('\n')
      .replace(/<[^>]+>/g, '')
      .trim();

    if (text && end > start) {
      cues.push({
        id: idCounter++,
        start,
        end,
        text,
      });
    }
  }

  return cues;
}

export function findActiveCue(
  cues: SubtitleCue[] | undefined,
  currentTime: number,
  delaySec: number
): SubtitleCue | null {
  if (!cues || cues.length === 0) return null;
  const adjustedTime = currentTime - delaySec;
  for (const cue of cues) {
    if (adjustedTime >= cue.start && adjustedTime <= cue.end) {
      return cue;
    }
  }
  return null;
}
