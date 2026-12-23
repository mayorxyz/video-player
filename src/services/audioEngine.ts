// Web Audio API engine powering the 5-band Equaliser, Analyser, and playable
// ambient soundscapes for the starter library items (zero broken audio/video).

export const EQ_FREQUENCIES = [60, 230, 910, 3600, 14000] as const;

class KinetikAudioEngine {
  private ctx: AudioContext | null = null;
  private filters: BiquadFilterNode[] = [];
  private masterGain: GainNode | null = null;
  private limiter: DynamicsCompressorNode | null = null;
  private analyser: AnalyserNode | null = null;
  private mediaSources = new WeakMap<HTMLMediaElement, MediaElementAudioSourceNode>();

  // Ambient demo synthesis nodes
  private demoNodes: AudioNode[] = [];
  private demoGain: GainNode | null = null;
  private isDemoPlaying = false;
  private eqEnabled = false;
  private eqBands: [number, number, number, number, number] = [0, 0, 0, 0, 0];
  private targetVolume = 0.8;
  private muted = false;

  private ensureContext(): AudioContext {
    if (!this.ctx) {
      const AudioCtx = window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
      this.ctx = new AudioCtx();

      this.filters = EQ_FREQUENCIES.map((freq, index) => {
        const filter = this.ctx!.createBiquadFilter();
        filter.type = index === 0 ? 'lowshelf' : index === EQ_FREQUENCIES.length - 1 ? 'highshelf' : 'peaking';
        filter.frequency.value = freq;
        filter.Q.value = 1.0;
        filter.gain.value = 0;
        return filter;
      });

      this.masterGain = this.ctx.createGain();
      this.masterGain.gain.value = this.muted ? 0 : Math.min(2, Math.max(0, this.targetVolume));

      // Gentle soft-knee limiter so VLC-style 100–200% boost stays clean without harsh clipping
      this.limiter = this.ctx.createDynamicsCompressor();
      this.limiter.threshold.value = -2;
      this.limiter.knee.value = 12;
      this.limiter.ratio.value = 8;
      this.limiter.attack.value = 0.003;
      this.limiter.release.value = 0.12;

      this.analyser = this.ctx.createAnalyser();
      this.analyser.fftSize = 128;
      this.analyser.smoothingTimeConstant = 0.8;

      // Chain: filters[0] -> ... -> filters[4] -> masterGain -> limiter -> analyser -> destination
      for (let i = 0; i < this.filters.length - 1; i++) {
        this.filters[i].connect(this.filters[i + 1]);
      }
      this.filters[this.filters.length - 1].connect(this.masterGain);
      this.masterGain.connect(this.limiter);
      this.limiter.connect(this.analyser);
      this.analyser.connect(this.ctx.destination);

      this.applyEq();
    }

    if (this.ctx.state === 'suspended') {
      void this.ctx.resume();
    }
    return this.ctx;
  }

  public connectMediaElement(el: HTMLMediaElement): boolean {
    try {
      const ctx = this.ensureContext();
      if (!this.mediaSources.has(el)) {
        const source = ctx.createMediaElementSource(el);
        source.connect(this.filters[0]);
        this.mediaSources.set(el, source);
      }
      return true;
    } catch {
      // Cross-origin streams without CORS headers cannot be routed through Web Audio
      return false;
    }
  }

  public isConnected(el: HTMLMediaElement | null): boolean {
    return Boolean(el && this.mediaSources.has(el));
  }

  public setEq(enabled: boolean, bands: [number, number, number, number, number]): void {
    this.eqEnabled = enabled;
    this.eqBands = bands;
    this.applyEq();
  }

  private applyEq(): void {
    if (!this.ctx || this.filters.length === 0) return;
    const now = this.ctx.currentTime;
    this.filters.forEach((filter, i) => {
      const gain = this.eqEnabled ? this.eqBands[i] : 0;
      filter.gain.setTargetAtTime(gain, now, 0.05);
    });
  }

  public setVolume(volume: number, muted: boolean): void {
    const safeVolume = Math.max(0, Math.min(2, volume));
    this.targetVolume = safeVolume;
    this.muted = muted;
    if (this.masterGain && this.ctx) {
      this.masterGain.gain.setTargetAtTime(muted ? 0 : safeVolume, this.ctx.currentTime, 0.04);
    }
  }

  public startDemoAudio(scene: string = 'synth'): void {
    this.stopDemoAudio();
    const ctx = this.ensureContext();
    const now = ctx.currentTime;

    const gain = ctx.createGain();
    gain.gain.setValueAtTime(0.001, now);
    gain.gain.exponentialRampToValueAtTime(0.18, now + 0.6);
    gain.connect(this.filters[0]);
    this.demoGain = gain;

    const freqsByScene: Record<string, number[]> = {
      tokyo: [110, 164.81, 220, 261.63],
      alpine: [146.83, 220, 293.66, 329.63],
      coast: [98, 146.83, 196, 246.94],
      synth: [65.41, 130.81, 196, 233.08],
      concrete: [82.41, 123.47, 164.81, 196],
      vinyl: [130.81, 164.81, 196, 246.94],
    };

    const chords = freqsByScene[scene] || freqsByScene.synth;
    const nodes: AudioNode[] = [];

    const lpf = ctx.createBiquadFilter();
    lpf.type = 'lowpass';
    lpf.frequency.value = scene === 'synth' ? 680 : scene === 'tokyo' ? 520 : 600;
    lpf.Q.value = 1.2;
    lpf.connect(gain);
    nodes.push(lpf);

    // Subtle slow filter modulation for organic studio movement
    const lfo = ctx.createOscillator();
    const lfoGain = ctx.createGain();
    lfo.frequency.value = 0.09;
    lfoGain.gain.value = 180;
    lfo.connect(lfoGain);
    lfoGain.connect(lpf.frequency);
    lfo.start(now);
    nodes.push(lfo, lfoGain);

    chords.forEach((f, idx) => {
      const osc = ctx.createOscillator();
      const oscGain = ctx.createGain();
      osc.type = idx === 0 ? 'triangle' : 'sine';
      osc.frequency.value = f;
      osc.detune.value = (idx - 1.5) * 4;
      oscGain.gain.value = idx === 0 ? 0.35 : 0.16;
      osc.connect(oscGain);
      oscGain.connect(lpf);
      osc.start(now);
      nodes.push(osc, oscGain);
    });

    this.demoNodes = nodes;
    this.isDemoPlaying = true;
  }

  public stopDemoAudio(): void {
    if (!this.isDemoPlaying && this.demoNodes.length === 0) return;
    if (this.demoGain && this.ctx) {
      const now = this.ctx.currentTime;
      try {
        this.demoGain.gain.cancelScheduledValues(now);
        this.demoGain.gain.setTargetAtTime(0.0001, now, 0.08);
      } catch {
        // Ignore
      }
    }
    const nodesToStop = this.demoNodes;
    const gainToDisconnect = this.demoGain;
    window.setTimeout(() => {
      nodesToStop.forEach((node) => {
        if ('stop' in node && typeof (node as OscillatorNode).stop === 'function') {
          try {
            (node as OscillatorNode).stop();
          } catch {
            // Ignore
          }
        }
        try {
          node.disconnect();
        } catch {
          // Ignore
        }
      });
      try {
        gainToDisconnect?.disconnect();
      } catch {
        // Ignore
      }
    }, 200);

    this.demoNodes = [];
    this.demoGain = null;
    this.isDemoPlaying = false;
  }

  public getFrequencyData(): Uint8Array | null {
    if (!this.analyser) return null;
    const data = new Uint8Array(this.analyser.frequencyBinCount);
    this.analyser.getByteFrequencyData(data);
    return data;
  }
}

export const audioEngine = new KinetikAudioEngine();
