export type SoundThemeId =
  | "velvet"
  | "glass"
  | "marimba"
  | "click"
  | "airy"
  | "classic";

export interface SoundThemeMeta {
  id: SoundThemeId;
  label: string;
  description: string;
  proOnly: boolean;
  default?: boolean;
}

export const DEFAULT_SOUND_THEME: SoundThemeId = "velvet";

export const SOUND_THEMES: SoundThemeMeta[] = [
  {
    id: "velvet",
    label: "Velvet Low",
    description: "Deep, hushed, and gentle on the ears",
    proOnly: false,
    default: true,
  },
  {
    id: "glass",
    label: "Soft Glass",
    description: "Warm harmonic chimes, calm and modern",
    proOnly: true,
  },
  {
    id: "marimba",
    label: "Warm Marimba",
    description: "Organic wooden plucks, cozy and tactile",
    proOnly: true,
  },
  {
    id: "click",
    label: "Crisp Click",
    description: "Minimal trackpad-like pops, zero melody",
    proOnly: true,
  },
  {
    id: "airy",
    label: "Airy Breeze",
    description: "Ultra-subtle whisper and breathy hint",
    proOnly: true,
  },
  {
    id: "classic",
    label: "Classic Chime",
    description: "Original Verbatim sine chimes",
    proOnly: true,
  },
];

export const SOUNDS_ENABLED_KEY = "verbatim-mobile-sounds";
export const SOUND_THEME_STORAGE_KEY = "verbatim-mobile-sound-theme";
export const SOUND_THEME_PRO_KEY = "verbatim-mobile-sound-theme-pro";

let sharedAudioCtx: AudioContext | null = null;
let sharedNoiseBuffer: AudioBuffer | null = null;
let cachedEnabled: boolean | null = null;
let cachedTheme: SoundThemeId | null = null;
let cachedIsPro: boolean | null = null;
let previewTimers: number[] = [];

function isValidThemeId(value: string | null): value is SoundThemeId {
  return SOUND_THEMES.some((t) => t.id === value);
}

/** Check Android ringer mode directly on window.VerbatimAndroid (never cache the bridge method). */
export function isPhoneRingerNormal(): boolean {
  try {
    if (typeof window.VerbatimAndroid?.isPhoneRingerNormal === "function") {
      return Boolean(window.VerbatimAndroid!.isPhoneRingerNormal!());
    }
  } catch {
    // ignore bridge errors
  }
  return true;
}

export function getSavedSoundsEnabled(): boolean {
  if (cachedEnabled !== null) return cachedEnabled;
  try {
    return localStorage.getItem(SOUNDS_ENABLED_KEY) !== "false";
  } catch {
    return true;
  }
}

export function getSavedSoundTheme(): SoundThemeId {
  if (cachedTheme !== null) return cachedTheme;
  try {
    const raw = localStorage.getItem(SOUND_THEME_STORAGE_KEY);
    if (isValidThemeId(raw)) return raw;
  } catch {
    // ignore
  }
  return DEFAULT_SOUND_THEME;
}

export function isSoundThemeProUnlocked(): boolean {
  if (cachedIsPro !== null) return cachedIsPro;
  try {
    return localStorage.getItem(SOUND_THEME_PRO_KEY) === "true";
  } catch {
    return false;
  }
}

/** Persist sound settings locally and push them to Verbatim Keyboard's SharedPreferences. */
export function syncSoundSettings(enabled: boolean, theme: SoundThemeId, isPro: boolean) {
  const safeTheme = isValidThemeId(theme) ? theme : DEFAULT_SOUND_THEME;
  cachedEnabled = enabled;
  cachedTheme = safeTheme;
  cachedIsPro = isPro;
  try {
    localStorage.setItem(SOUNDS_ENABLED_KEY, enabled ? "true" : "false");
    localStorage.setItem(SOUND_THEME_STORAGE_KEY, safeTheme);
    localStorage.setItem(SOUND_THEME_PRO_KEY, isPro ? "true" : "false");
  } catch {
    // ignore
  }
  try {
    window.VerbatimAndroid?.setSoundSettings?.(enabled, safeTheme, isPro);
  } catch {
    // ignore
  }
}

export function getEffectiveSoundTheme(overrideTheme?: SoundThemeId): SoundThemeId {
  const candidate = overrideTheme ?? getSavedSoundTheme();
  const meta = SOUND_THEMES.find((t) => t.id === candidate);
  if (!meta) return DEFAULT_SOUND_THEME;
  if (meta.proOnly && !isSoundThemeProUnlocked()) {
    return DEFAULT_SOUND_THEME;
  }
  return meta.id;
}

function ensurePlaybackSession() {
  try {
    const nav = navigator as Navigator & { audioSession?: { type: string } };
    // Use play-and-record (never output-only "playback") so iOS WebKit mic capture stays compatible after playing chimes.
    if (nav.audioSession && nav.audioSession.type !== "play-and-record") {
      nav.audioSession.type = "play-and-record";
    }
  } catch {
    // ignore on platforms without AudioSession API
  }
}

function getAudioContext(ignoreGuards = false): AudioContext | null {
  if (!ignoreGuards) {
    if (!getSavedSoundsEnabled()) return null;
    if (!isPhoneRingerNormal()) return null;
  }
  const AudioCtx =
    window.AudioContext ||
    (window as Window & { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
  if (!AudioCtx) return null;
  if (!sharedAudioCtx || sharedAudioCtx.state === "closed") {
    sharedAudioCtx = new AudioCtx();
  }
  ensurePlaybackSession();
  return sharedAudioCtx;
}

function runWithResumedContext(ctx: AudioContext, fn: (c: AudioContext) => void) {
  if (ctx.state === "suspended") {
    ctx
      .resume()
      .then(() => fn(ctx))
      .catch(() => {
        try {
          fn(ctx);
        } catch {
          // ignore
        }
      });
  } else {
    fn(ctx);
  }
}

function getNoiseBuffer(ctx: AudioContext): AudioBuffer {
  if (sharedNoiseBuffer && sharedNoiseBuffer.sampleRate === ctx.sampleRate) {
    return sharedNoiseBuffer;
  }
  const len = Math.floor(ctx.sampleRate * 0.6);
  const buf = ctx.createBuffer(1, len, ctx.sampleRate);
  const data = buf.getChannelData(0);
  for (let i = 0; i < len; i++) {
    data[i] = Math.random() * 2 - 1;
  }
  sharedNoiseBuffer = buf;
  return buf;
}

interface ToneOptions {
  f0: number;
  f1?: number;
  start?: number;
  dur?: number;
  gain?: number;
  type?: OscillatorType;
  attack?: number;
  filterFreq?: number;
  filterQ?: number;
}

function playTone(
  ctx: AudioContext,
  {
    f0,
    f1 = f0,
    start = 0,
    dur = 0.12,
    gain = 0.08,
    type = "sine",
    attack = 0.012,
    filterFreq,
    filterQ = 1,
  }: ToneOptions
) {
  const now = ctx.currentTime + start;
  const osc = ctx.createOscillator();
  const gainNode = ctx.createGain();

  osc.type = type;
  osc.frequency.setValueAtTime(f0, now);
  if (f1 !== f0) {
    osc.frequency.exponentialRampToValueAtTime(Math.max(20, f1), now + dur);
  }

  gainNode.gain.setValueAtTime(0.0001, now);
  gainNode.gain.linearRampToValueAtTime(Math.max(0.0002, gain), now + attack);
  gainNode.gain.exponentialRampToValueAtTime(0.0001, now + dur);

  if (filterFreq) {
    const filter = ctx.createBiquadFilter();
    filter.type = "lowpass";
    filter.frequency.setValueAtTime(filterFreq, now);
    filter.Q.setValueAtTime(filterQ, now);
    osc.connect(filter);
    filter.connect(gainNode);
  } else {
    osc.connect(gainNode);
  }

  gainNode.connect(ctx.destination);
  osc.start(now);
  osc.stop(now + dur + 0.03);
}

interface NoiseBurstOptions {
  start?: number;
  dur?: number;
  gain?: number;
  filterType?: BiquadFilterType;
  f0?: number;
  f1?: number;
  Q?: number;
  attack?: number;
}

function playNoiseBurst(
  ctx: AudioContext,
  {
    start = 0,
    dur = 0.04,
    gain = 0.06,
    filterType = "bandpass",
    f0 = 1800,
    f1 = f0,
    Q = 2.0,
    attack = 0.003,
  }: NoiseBurstOptions
) {
  const now = ctx.currentTime + start;
  const src = ctx.createBufferSource();
  src.buffer = getNoiseBuffer(ctx);

  const filter = ctx.createBiquadFilter();
  filter.type = filterType;
  filter.frequency.setValueAtTime(f0, now);
  if (f1 !== f0) {
    filter.frequency.exponentialRampToValueAtTime(Math.max(80, f1), now + dur);
  }
  filter.Q.setValueAtTime(Q, now);

  const gainNode = ctx.createGain();
  gainNode.gain.setValueAtTime(0.0001, now);
  gainNode.gain.linearRampToValueAtTime(Math.max(0.0002, gain), now + attack);
  gainNode.gain.exponentialRampToValueAtTime(0.0001, now + dur);

  src.connect(filter);
  filter.connect(gainNode);
  gainNode.connect(ctx.destination);
  src.start(now);
  src.stop(now + dur + 0.02);
}

type SoundCue = "start" | "stop" | "done" | "cancel";

const THEME_PLAYERS: Record<SoundThemeId, Record<SoundCue, (ctx: AudioContext) => void>> = {
  velvet: {
    start(ctx) {
      playTone(ctx, { f0: 261.63, start: 0, dur: 0.19, gain: 0.09, type: "sine", attack: 0.022 });
      playTone(ctx, { f0: 329.63, start: 0.085, dur: 0.25, gain: 0.085, type: "sine", attack: 0.026 });
      playTone(ctx, { f0: 523.25, start: 0.085, dur: 0.18, gain: 0.015, type: "sine", attack: 0.025 });
    },
    stop(ctx) {
      playTone(ctx, { f0: 293.66, f1: 246.94, start: 0, dur: 0.21, gain: 0.085, type: "sine", attack: 0.022 });
    },
    done(ctx) {
      playTone(ctx, { f0: 329.63, start: 0, dur: 0.26, gain: 0.065, type: "sine", attack: 0.024 });
      playTone(ctx, { f0: 440, start: 0.055, dur: 0.28, gain: 0.06, type: "sine", attack: 0.028 });
    },
    cancel(ctx) {
      playTone(ctx, { f0: 196, f1: 146.83, start: 0, dur: 0.22, gain: 0.095, type: "sine", attack: 0.02 });
      playTone(ctx, {
        f0: 392,
        f1: 293.66,
        start: 0,
        dur: 0.18,
        gain: 0.014,
        type: "triangle",
        attack: 0.02,
        filterFreq: 500,
      });
    },
  },
  glass: {
    start(ctx) {
      playTone(ctx, { f0: 523.25, start: 0, dur: 0.19, gain: 0.075, type: "sine", attack: 0.009 });
      playTone(ctx, { f0: 1046.5, start: 0, dur: 0.14, gain: 0.018, type: "sine", attack: 0.006 });
      playTone(ctx, { f0: 659.25, start: 0.075, dur: 0.24, gain: 0.072, type: "sine", attack: 0.01 });
      playTone(ctx, { f0: 1318.5, start: 0.075, dur: 0.18, gain: 0.02, type: "sine", attack: 0.008 });
    },
    stop(ctx) {
      playTone(ctx, { f0: 587.33, start: 0, dur: 0.14, gain: 0.06, type: "sine", attack: 0.009 });
      playTone(ctx, { f0: 440, start: 0.065, dur: 0.2, gain: 0.055, type: "sine", attack: 0.012 });
    },
    done(ctx) {
      playTone(ctx, { f0: 659.25, start: 0, dur: 0.18, gain: 0.05, type: "sine", attack: 0.006 });
      playTone(ctx, { f0: 987.77, start: 0.05, dur: 0.24, gain: 0.052, type: "sine", attack: 0.007 });
      playTone(ctx, { f0: 1975.5, start: 0.05, dur: 0.16, gain: 0.012, type: "sine", attack: 0.005 });
    },
    cancel(ctx) {
      playTone(ctx, { f0: 349.23, f1: 311.13, start: 0, dur: 0.16, gain: 0.06, type: "sine", attack: 0.01 });
      playTone(ctx, { f0: 261.63, f1: 233.08, start: 0.075, dur: 0.2, gain: 0.055, type: "sine", attack: 0.012 });
    },
  },
  marimba: {
    start(ctx) {
      playTone(ctx, { f0: 392, start: 0, dur: 0.15, gain: 0.1, type: "triangle", attack: 0.004, filterFreq: 1400 });
      playTone(ctx, { f0: 784, start: 0, dur: 0.055, gain: 0.032, type: "sine", attack: 0.002 });
      playTone(ctx, { f0: 523.25, start: 0.075, dur: 0.19, gain: 0.105, type: "triangle", attack: 0.004, filterFreq: 1700 });
      playTone(ctx, { f0: 1046.5, start: 0.075, dur: 0.065, gain: 0.03, type: "sine", attack: 0.002 });
    },
    stop(ctx) {
      playTone(ctx, { f0: 440, f1: 425, start: 0, dur: 0.15, gain: 0.095, type: "triangle", attack: 0.004, filterFreq: 1200 });
      playTone(ctx, { f0: 880, start: 0, dur: 0.04, gain: 0.02, type: "sine", attack: 0.002 });
    },
    done(ctx) {
      playTone(ctx, { f0: 523.25, start: 0, dur: 0.13, gain: 0.08, type: "triangle", attack: 0.003, filterFreq: 1800 });
      playTone(ctx, { f0: 659.25, start: 0.055, dur: 0.21, gain: 0.09, type: "triangle", attack: 0.004, filterFreq: 2000 });
      playTone(ctx, { f0: 1318.5, start: 0.055, dur: 0.055, gain: 0.022, type: "sine", attack: 0.002 });
    },
    cancel(ctx) {
      playTone(ctx, { f0: 277.18, f1: 246.94, start: 0, dur: 0.11, gain: 0.09, type: "triangle", attack: 0.005, filterFreq: 680 });
      playTone(ctx, { f0: 220, f1: 185, start: 0.07, dur: 0.14, gain: 0.085, type: "triangle", attack: 0.005, filterFreq: 560 });
    },
  },
  click: {
    start(ctx) {
      playNoiseBurst(ctx, { start: 0, dur: 0.022, gain: 0.09, filterType: "bandpass", f0: 2600, Q: 2.2, attack: 0.0015 });
      playTone(ctx, { f0: 420, f1: 680, start: 0, dur: 0.042, gain: 0.065, type: "sine", attack: 0.002 });
    },
    stop(ctx) {
      playNoiseBurst(ctx, { start: 0, dur: 0.02, gain: 0.07, filterType: "bandpass", f0: 1600, Q: 2.0, attack: 0.002 });
      playTone(ctx, { f0: 480, f1: 280, start: 0, dur: 0.048, gain: 0.065, type: "sine", attack: 0.002 });
    },
    done(ctx) {
      playNoiseBurst(ctx, { start: 0, dur: 0.016, gain: 0.065, filterType: "bandpass", f0: 3000, Q: 2.6, attack: 0.001 });
      playTone(ctx, { f0: 660, f1: 880, start: 0, dur: 0.036, gain: 0.05, type: "sine", attack: 0.002 });
      playNoiseBurst(ctx, { start: 0.048, dur: 0.018, gain: 0.07, filterType: "bandpass", f0: 3600, Q: 2.8, attack: 0.001 });
      playTone(ctx, { f0: 940, f1: 1120, start: 0.048, dur: 0.042, gain: 0.05, type: "sine", attack: 0.002 });
    },
    cancel(ctx) {
      playNoiseBurst(ctx, { start: 0, dur: 0.03, gain: 0.06, filterType: "lowpass", f0: 520, Q: 1.0, attack: 0.002 });
      playTone(ctx, { f0: 210, f1: 110, start: 0, dur: 0.075, gain: 0.095, type: "sine", attack: 0.003 });
    },
  },
  airy: {
    start(ctx) {
      playNoiseBurst(ctx, { start: 0, dur: 0.16, gain: 0.055, filterType: "bandpass", f0: 700, f1: 2200, Q: 1.8, attack: 0.028 });
      playTone(ctx, { f0: 480, f1: 720, start: 0.01, dur: 0.14, gain: 0.036, type: "sine", attack: 0.025 });
    },
    stop(ctx) {
      playNoiseBurst(ctx, { start: 0, dur: 0.15, gain: 0.05, filterType: "bandpass", f0: 1800, f1: 680, Q: 1.8, attack: 0.022 });
      playTone(ctx, { f0: 580, f1: 410, start: 0.01, dur: 0.13, gain: 0.032, type: "sine", attack: 0.02 });
    },
    done(ctx) {
      playNoiseBurst(ctx, { start: 0, dur: 0.11, gain: 0.04, filterType: "bandpass", f0: 2400, f1: 3800, Q: 2.2, attack: 0.016 });
      playTone(ctx, { f0: 740, f1: 980, start: 0.01, dur: 0.16, gain: 0.032, type: "sine", attack: 0.018 });
    },
    cancel(ctx) {
      playNoiseBurst(ctx, { start: 0, dur: 0.14, gain: 0.055, filterType: "lowpass", f0: 750, f1: 260, Q: 0.9, attack: 0.018 });
      playTone(ctx, { f0: 260, f1: 175, start: 0, dur: 0.14, gain: 0.034, type: "sine", attack: 0.018 });
    },
  },
  classic: {
    start(ctx) {
      playTone(ctx, { f0: 520, start: 0, dur: 0.095, gain: 0.085, type: "sine" });
      playTone(ctx, { f0: 780, start: 0.08, dur: 0.135, gain: 0.09, type: "sine" });
    },
    stop(ctx) {
      playTone(ctx, { f0: 660, f1: 480, start: 0, dur: 0.145, gain: 0.08, type: "sine" });
    },
    done(ctx) {
      playTone(ctx, { f0: 880, f1: 960, start: 0, dur: 0.125, gain: 0.065, type: "sine" });
    },
    cancel(ctx) {
      playTone(ctx, { f0: 320, f1: 190, start: 0, dur: 0.17, gain: 0.09, type: "triangle" });
    },
  },
};

function playCue(cue: SoundCue) {
  const ctx = getAudioContext();
  if (!ctx) return;
  const theme = getEffectiveSoundTheme();
  runWithResumedContext(ctx, (c) => THEME_PLAYERS[theme][cue](c));
}

export function playStartSound() {
  playCue("start");
}

export function playStopSound() {
  playCue("stop");
}

export function playDoneSound() {
  playCue("done");
}

export function playCancelSound() {
  playCue("cancel");
}

export function stopSoundPreview() {
  previewTimers.forEach((id) => window.clearTimeout(id));
  previewTimers = [];
}

/** Audition a single cue or full flow (Start -> Stop -> Done -> Cancel). */
export function playSoundThemePreview(
  themeId: SoundThemeId,
  cue: SoundCue | "flow" = "flow"
) {
  stopSoundPreview();
  if (!isPhoneRingerNormal()) return;
  const ctx = getAudioContext(true);
  if (!ctx) return;
  const player = THEME_PLAYERS[themeId] ?? THEME_PLAYERS[DEFAULT_SOUND_THEME];
  runWithResumedContext(ctx, (c) => {
    if (cue !== "flow") {
      player[cue](c);
      return;
    }
    player.start(c);
    previewTimers.push(window.setTimeout(() => player.stop(c), 620));
    previewTimers.push(window.setTimeout(() => player.done(c), 1200));
    previewTimers.push(window.setTimeout(() => player.cancel(c), 1900));
  });
}
