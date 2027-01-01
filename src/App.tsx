import React, { useCallback, useEffect, useRef, useState } from "react";
import { openUrl } from "@tauri-apps/plugin-opener";
import {
  AndroidUpdateInfo,
  AuthSession,
  AutoTerm,
  buildBrowserAuthUrl,
  checkAndroidUpdate,
  completeBrowserAuthCallback,
  deleteCloudAudio,
  deleteCloudDictionary,
  deleteCloudHistory,
  dictateAudio,
  downloadAndInstallUpdate,
  downloadCloudAudio,
  fetchAuthMe,
  getAppVersionInfo,
  getDeviceId,
  getFriendlyDeviceName,
  getOnboardingDone,
  HistoryItem,
  isKeyboardEnabled,
  isKeyboardSelected,
  logoutSession,
  ManualTerm,
  openKeyboardSettings,
  pullCloudSync,
  pushCloudStatsIncrement,
  renameCloudDevice,
  setOnboardingDone,
  showKeyboardPicker,
  SyncDailyStat,
  SyncDeviceStat,
  syncKeyboardPrefs,
  syncKeyboardTrailingSpace,
  syncSystemBars,
  updateCloudSettings,
  uploadCloudAudio,
  upsertCloudDictionary,
  upsertCloudHistory,
} from "./api";
import {
  DEFAULT_SOUND_THEME,
  getSavedSoundsEnabled,
  getSavedSoundTheme,
  playCancelSound,
  playDoneSound,
  playSoundThemePreview,
  playStartSound,
  playStopSound,
  SOUND_THEMES,
  SoundThemeId,
  syncSoundSettings,
} from "./sounds";

type Tab = "home" | "capture" | "history" | "account";
type CaptureMode = "voice" | "file";
type ThemePref = "system" | "light" | "dark";
type DictateState = "idle" | "recording" | "processing";

const HISTORY_KEY = "verbatim-mobile-history";
const MANUAL_TERMS_KEY = "verbatim-mobile-manual-terms";
const AUTO_TERMS_KEY = "verbatim-mobile-auto-terms";
const THEME_KEY = "verbatim-mobile-theme";
const DEVICE_LABEL_KEY = "verbatim-mobile-device-label";
const DAILY_STATS_KEY = "verbatim-mobile-daily-stats";
const APP_AWARE_KEY = "verbatim-mobile-app-aware";
const USER_REGION_KEY = "verbatim-user-region";
const FILE_SPEAKERS_KEY = "verbatim-file-speakers";
const FILE_CLEANUP_KEY = "verbatim-file-cleanup-mode";
const FILE_TIMESTAMPS_KEY = "verbatim-file-timestamps";
const TRANSLATE_ENABLED_KEY = "verbatim-translate-enabled";
const TRANSLATE_LANGUAGE_KEY = "verbatim-translate-language";
const REWRITE_ENABLED_KEY = "verbatim-rewrite-enabled";

const TRANSLATE_LANGUAGES = [
  "Arabic (Modern Standard)",
  "Arabic (Egyptian)",
  "Arabic (Levantine)",
  "Chinese — Mandarin (Simplified)",
  "Chinese — Mandarin (Traditional, Taiwan)",
  "Chinese — Cantonese (Traditional, Hong Kong)",
  "Czech",
  "Danish",
  "Dutch",
  "Finnish",
  "French (France)",
  "French (Canada)",
  "German",
  "Greek",
  "Hebrew",
  "Hindi",
  "Hungarian",
  "Indonesian",
  "Italian",
  "Japanese",
  "Korean",
  "Norwegian",
  "Polish",
  "Portuguese (Brazil)",
  "Portuguese (Portugal)",
  "Romanian",
  "Russian",
  "Spanish (Spain)",
  "Spanish (Latin America)",
  "Swedish",
  "Thai",
  "Turkish",
  "Ukrainian",
  "Vietnamese",
];

const isIOSDevice =
  typeof navigator !== "undefined" &&
  (/iPad|iPhone|iPod/i.test(navigator.userAgent) ||
    (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1));
const DEVICE_STATS_KEY = "verbatim-mobile-device-stats";
const PRODUCT_NAME_STYLE_KEY = "verbatim-mobile-product-name-style";
const TRAILING_SPACE_KEY = "verbatim-mobile-trailing-space";

function dateKey(d: Date): string {
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, "0");
  const day = String(d.getDate()).padStart(2, "0");
  return `${y}-${m}-${day}`;
}

function formatSavedDuration(totalSeconds: number): { num: string; unit: string } {
  const sec = Math.max(0, Math.round(totalSeconds));
  if (sec < 60) return { num: String(sec), unit: sec === 1 ? "sec" : "secs" };
  const mins = Math.round(sec / 60);
  if (mins < 60) return { num: String(mins), unit: mins === 1 ? "min" : "mins" };
  const hrs = sec / 3600;
  return { num: hrs >= 10 ? String(Math.round(hrs)) : hrs.toFixed(1), unit: hrs === 1 ? "hr" : "hrs" };
}

function DeviceIcon({ type }: { type?: string }) {
  const t = (type || "").toLowerCase();
  if (t.includes("phone")) {
    return (
      <svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
        <rect x="6" y="2" width="12" height="20" rx="2" />
        <line x1="12" y1="18" x2="12.01" y2="18" />
      </svg>
    );
  }
  if (t.includes("tablet")) {
    return (
      <svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
        <rect x="4" y="2" width="16" height="20" rx="2" />
        <line x1="12" y1="18" x2="12.01" y2="18" />
      </svg>
    );
  }
  if (t.includes("laptop")) {
    return (
      <svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
        <path d="M20 16V7a2 2 0 0 0-2-2H6a2 2 0 0 0-2 2v9m16 0H4m16 0 1.28 2.55a1 1 0 0 1-.9 1.45H3.62a1 1 0 0 1-.9-1.45L4 16" />
      </svg>
    );
  }
  return (
    <svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <rect x="2" y="3" width="20" height="14" rx="2" />
      <line x1="8" y1="21" x2="16" y2="21" />
      <line x1="12" y1="17" x2="12" y2="21" />
    </svg>
  );
}

function loadJson<T>(key: string, fallback: T): T {
  try {
    const raw = localStorage.getItem(key);
    return raw ? (JSON.parse(raw) as T) : fallback;
  } catch {
    return fallback;
  }
}

function formatRelative(ts: number): string {
  const diffSec = Math.max(0, Math.floor((Date.now() - ts) / 1000));
  if (diffSec < 45) return "Just now";
  const diffMin = Math.floor(diffSec / 60);
  if (diffMin < 60) return `${diffMin}m ago`;
  const diffHr = Math.floor(diffMin / 60);
  if (diffHr < 24) return `${diffHr}h ago`;
  const diffDay = Math.floor(diffHr / 24);
  return `${diffDay}d ago`;
}

function countWords(text: string): number {
  const cleaned = text.trim();
  return cleaned ? cleaned.split(/\s+/).length : 0;
}

const MOBILE_MAX_RECORD_SECONDS = 5 * 60;
const RECORD_WARNING_SECONDS = 60;

function planLabel(session: AuthSession | null): { text: string; cls: string } {
  if (!session) return { text: "Sign in", cls: "" };
  const p = (session.user.plan || "free").toLowerCase();
  if (p === "owner") return { text: "Owner", cls: "owner" };
  if (p === "pro" || session.user.trial_active) {
    return { text: session.user.trial_active ? "Pro Trial" : "Pro", cls: "pro" };
  }
  return { text: "Free", cls: "" };
}

function CheckIcon({ size = 12 }: { size?: number }) {
  return (
    <svg
      width={size}
      height={size}
      viewBox="0 0 16 16"
      fill="none"
      aria-hidden="true"
      style={{ flexShrink: 0 }}
    >
      <path
        d="M3.5 8.5L6.5 11.5L12.5 4.5"
        stroke="currentColor"
        strokeWidth="2.2"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
    </svg>
  );
}

function PlayIcon({ size = 13 }: { size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 16 16" fill="currentColor" aria-hidden="true">
      <path d="M4.5 3.2a.7.7 0 0 1 1.06-.6l7.2 4.8a.7.7 0 0 1 0 1.16l-7.2 4.8A.7.7 0 0 1 4.5 12.8V3.2Z" />
    </svg>
  );
}

function StopIcon({ size = 11 }: { size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 16 16" fill="currentColor" aria-hidden="true">
      <rect x="3" y="3" width="10" height="10" rx="2" />
    </svg>
  );
}

function formatCompactWords(n: number): string {
  if (n >= 1000) {
    const k = n / 1000;
    return k >= 10 || Number.isInteger(k) ? `${Math.round(k)}k` : `${k.toFixed(1)}k`;
  }
  return String(Math.max(0, Math.round(n)));
}

function UsageRing({ pct }: { pct: number }) {
  const clamped = Math.min(1, Math.max(0, pct));
  const r = 5.5;
  const c = 2 * Math.PI * r;
  return (
    <svg className="usage-ring" width="14" height="14" viewBox="0 0 14 14" aria-hidden="true">
      <circle cx="7" cy="7" r={r} fill="none" stroke="currentColor" strokeOpacity="0.24" strokeWidth="2" />
      <circle
        cx="7"
        cy="7"
        r={r}
        fill="none"
        stroke="currentColor"
        strokeWidth="2"
        strokeLinecap="round"
        strokeDasharray={`${c}`}
        strokeDashoffset={`${c * (1 - clamped)}`}
        transform="rotate(-90 7 7)"
      />
    </svg>
  );
}

function BrandLogo({ size = 18 }: { size?: number }) {
  return (
    <svg
      className="brand-logo"
      style={{ width: size, height: size }}
      viewBox="13 15 38 34"
      aria-hidden="true"
    >
      <path
        d="M27.5 15 C18.5 15 13 20.5 13 29.2 C13 35.3 17 38.8 21.7 38.8 C25.9 38.8 28.8 35.7 28.8 31.5 C28.8 27.3 25.9 24.5 22 24.5 C20.7 24.5 19.6 24.8 18.8 25.2 C19.6 21.7 22.3 19.6 27.5 19.6 Z"
        fill="currentColor"
      />
      <path
        d="M36.5 49 C45.5 49 51 43.5 51 34.8 C51 28.7 47 25.2 42.3 25.2 C38.1 25.2 35.2 28.3 35.2 32.5 C35.2 36.7 38.1 39.5 42 39.5 C43.3 39.5 44.4 39.2 45.2 38.8 C44.4 42.3 41.7 44.4 36.5 44.4 Z"
        fill="currentColor"
      />
    </svg>
  );
}

export default function App() {
  const [tab, setTab] = useState<Tab>("home");
  const [captureMode, setCaptureMode] = useState<CaptureMode>("voice");
  const [selectedFile, setSelectedFile] = useState<File | null>(null);
  const [fileStatus, setFileStatus] = useState<"idle" | "processing" | "done" | "error">("idle");
  const [fileError, setFileError] = useState("");
  const [fileResult, setFileResult] = useState<HistoryItem | null>(null);
  const fileInputRef = useRef<HTMLInputElement | null>(null);
  const [themePref, setThemePref] = useState<ThemePref>(() => {
    const saved = localStorage.getItem(THEME_KEY);
    return saved === "light" || saved === "dark" || saved === "system" ? saved : "dark";
  });

  const [showOnboarding, setShowOnboarding] = useState<boolean>(() => !getOnboardingDone());
  const [onboardingStep, setOnboardingStep] = useState<0 | 1 | 2 | 3 | 4 | 5>(0);
  const [isReturningPhoneSetup, setIsReturningPhoneSetup] = useState(false);
  const [micReady, setMicReady] = useState(false);
  const [micLevelPct, setMicLevelPct] = useState(0);
  const [micHearing, setMicHearing] = useState(false);
  const [micNoSignal, setMicNoSignal] = useState(false);
  const [micError, setMicError] = useState("");
  const [meterBars, setMeterBars] = useState<number[]>(Array(14).fill(6));
  const micHoldTimerRef = useRef<number | null>(null);
  const micSilenceTimerRef = useRef<number | null>(null);
  const lastBrowserAuthUrlRef = useRef<string>("");

  const [onboardingSampleState, setOnboardingSampleState] = useState<
    "idle" | "recording" | "processing" | "done"
  >("idle");
  const [onboardingSampleRaw, setOnboardingSampleRaw] = useState("");
  const [onboardingSampleClean, setOnboardingSampleClean] = useState("");
  const [onboardingSampleVerified, setOnboardingSampleVerified] = useState<string[]>([]);
  const [onboardingSampleError, setOnboardingSampleError] = useState("");
  const [onboardingSamplePreview, setOnboardingSamplePreview] = useState(false);
  const [onboardingSampleLevels, setOnboardingSampleLevels] = useState<number[]>([
    6, 6, 6, 6, 6,
  ]);
  const onboardingSampleStreamRef = useRef<MediaStream | null>(null);
  const onboardingSampleRecorderRef = useRef<MediaRecorder | null>(null);
  const onboardingSampleChunksRef = useRef<Blob[]>([]);
  const onboardingSampleCtxRef = useRef<AudioContext | null>(null);
  const onboardingSampleRafRef = useRef<number | null>(null);

  const [session, setSession] = useState<AuthSession | null>(null);
  const [authLoading, setAuthLoading] = useState(true);
  const [browserAuthWaiting, setBrowserAuthWaiting] = useState(false);
  const [authError, setAuthError] = useState("");
  const [authNotice, setAuthNotice] = useState("");

  const [dictateState, setDictateState] = useState<DictateState>("idle");
  const [dictateError, setDictateError] = useState("");
  const [lastResult, setLastResult] = useState<HistoryItem | null>(null);
  const [copiedId, setCopiedId] = useState<string | null>(null);
  const [waveLevels, setWaveLevels] = useState<number[]>([6, 6, 6, 6, 6]);
  const [recordSeconds, setRecordSeconds] = useState(0);

  const [history, setHistory] = useState<HistoryItem[]>(() =>
    loadJson<HistoryItem[]>(HISTORY_KEY, [])
  );
  const [dailyStats, setDailyStats] = useState<SyncDailyStat[]>(() =>
    loadJson<SyncDailyStat[]>(DAILY_STATS_KEY, [])
  );
  const [deviceStats, setDeviceStats] = useState<SyncDeviceStat[]>(() =>
    loadJson<SyncDeviceStat[]>(DEVICE_STATS_KEY, [])
  );
  const [dictSubTab, setDictSubTab] = useState<"auto" | "manual">("auto");
  const [manualTerms, setManualTerms] = useState<ManualTerm[]>(() =>
    loadJson<ManualTerm[]>(MANUAL_TERMS_KEY, [])
  );
  const [autoTerms, setAutoTerms] = useState<AutoTerm[]>(() =>
    loadJson<AutoTerm[]>(AUTO_TERMS_KEY, [])
  );
  const [newTerm, setNewTerm] = useState("");
  const [newHint, setNewHint] = useState("");
  const [accountView, setAccountView] = useState<"main" | "dictionary" | "settings" | "testing">("main");
  const [tierPreview, setTierPreview] = useState<"actual" | "free" | "trial" | "pro" | "owner">("actual");
  const [deviceLabel, setDeviceLabel] = useState<string>(() => {
    const saved = (localStorage.getItem(DEVICE_LABEL_KEY) || "").trim();
    if (saved) return saved;
    return getFriendlyDeviceName() || (isIOSDevice ? "iPhone" : "Android");
  });
  const [syncStatus, setSyncStatus] = useState<"idle" | "syncing" | "synced" | "error">("idle");
  const [kbEnabled, setKbEnabled] = useState<boolean>(() => isKeyboardEnabled());
  const [kbSelected, setKbSelected] = useState<boolean>(() => isKeyboardSelected());
  const kbPollRef = useRef<number | null>(null);
  const [selectedDay, setSelectedDay] = useState<{ key: string; words: number } | null>(null);
  const [appVersion] = useState<{ version: string; versionCode: number }>(() => getAppVersionInfo());
  const [availableUpdate, setAvailableUpdate] = useState<AndroidUpdateInfo | null>(null);
  const [updateStatus, setUpdateStatus] = useState<
    "idle" | "checking" | "available" | "downloading" | "up-to-date" | "error"
  >("idle");
  const [updateProgress, setUpdateProgress] = useState<number>(0);
  const [updateMessage, setUpdateMessage] = useState<string>("");
  const lastUpdateCheckRef = useRef<number>(0);
  const [audioRetentionDays, setAudioRetentionDays] = useState<number>(0);
  const [productNameStyle, setProductNameStyle] = useState<"spoken" | "official">(() => {
    try {
      return localStorage.getItem(PRODUCT_NAME_STYLE_KEY) === "official" ? "official" : "spoken";
    } catch {
      return "spoken";
    }
  });
  const [trailingSpaceEnabled, setTrailingSpaceEnabled] = useState<boolean>(() => {
    try {
      return localStorage.getItem(TRAILING_SPACE_KEY) === "true";
    } catch {
      return false;
    }
  });
  const [appAwareEnabled, setAppAwareEnabled] = useState<boolean>(() => {
    try {
      return localStorage.getItem(APP_AWARE_KEY) !== "false";
    } catch {
      return true;
    }
  });
  const [userRegionPref, setUserRegionPref] = useState<"auto" | "UK" | "US">(() => {
    try {
      const saved = localStorage.getItem(USER_REGION_KEY);
      if (saved === "UK" || saved === "US") return saved;
    } catch {}
    return "auto";
  });
  const [fileSpeakers, setFileSpeakers] = useState<"multi" | "single">(() => {
    try {
      return localStorage.getItem(FILE_SPEAKERS_KEY) === "single" ? "single" : "multi";
    } catch {
      return "multi";
    }
  });
  const [fileCleanup, setFileCleanup] = useState<"clean" | "verbatim">(() => {
    try {
      return localStorage.getItem(FILE_CLEANUP_KEY) === "verbatim" ? "verbatim" : "clean";
    } catch {
      return "clean";
    }
  });
  const [fileTimestamps, setFileTimestamps] = useState<boolean>(() => {
    try {
      return localStorage.getItem(FILE_TIMESTAMPS_KEY) === "true";
    } catch {
      return false;
    }
  });
  const [historySourceFilter, setHistorySourceFilter] = useState<"all" | "dictation" | "translated" | "rewrite" | "file">("all");
  const [translateEnabled, setTranslateEnabled] = useState<boolean>(() => {
    try {
      return localStorage.getItem(TRANSLATE_ENABLED_KEY) === "1";
    } catch {
      return false;
    }
  });
  const [translateLanguage, setTranslateLanguage] = useState<string>(() => {
    try {
      return localStorage.getItem(TRANSLATE_LANGUAGE_KEY) || "Spanish (Spain)";
    } catch {
      return "Spanish (Spain)";
    }
  });
  const [rewriteEnabled, setRewriteEnabled] = useState<boolean>(() => {
    try {
      return localStorage.getItem(REWRITE_ENABLED_KEY) === "1";
    } catch {
      return false;
    }
  });
  // Server-computed speaking pace, shared by every device
  const [syncedPace, setSyncedPace] = useState<{ wpm: number; words: number; seconds: number }>(() => {
    try {
      const saved = JSON.parse(localStorage.getItem("verbatim-mobile-speaking-pace") || "null");
      if (saved && saved.wpm > 0) return saved;
    } catch {}
    return { wpm: 0, words: 0, seconds: 0 };
  });
  const [kbHapticsEnabled, setKbHapticsEnabled] = useState<boolean>(() => {
    try {
      return localStorage.getItem("verbatim-mobile-kb-haptics") !== "false";
    } catch {
      return true;
    }
  });
  const [testCloudProvider, setTestCloudProvider] = useState<"deepgram" | "whisper">(() => {
    try {
      return localStorage.getItem("verbatim-test-cloud-provider") === "whisper"
        ? "whisper"
        : "deepgram";
    } catch {
      return "deepgram";
    }
  });
  const [testCleanupModel, setTestCleanupModel] = useState<string>(() => {
    try {
      return localStorage.getItem("verbatim-test-cleanup-model") || "gemini-flash-lite-latest";
    } catch {
      return "gemini-flash-lite-latest";
    }
  });
  const [testSearchProvider, setTestSearchProvider] = useState<"auto" | "serper" | "brave" | "google">(() => {
    try {
      const saved = localStorage.getItem("verbatim-test-search-provider");
      if (saved === "serper" || saved === "brave" || saved === "google") return saved;
    } catch {}
    return "auto";
  });
  const [testSkipCleanup, setTestSkipCleanup] = useState<boolean>(() => {
    try {
      return localStorage.getItem("verbatim-test-skip-cleanup") === "true";
    } catch {
      return false;
    }
  });
  const [soundsEnabled, setSoundsEnabled] = useState<boolean>(() => getSavedSoundsEnabled());
  const [soundTheme, setSoundTheme] = useState<SoundThemeId>(() => getSavedSoundTheme());
  const [soundMenuOpen, setSoundMenuOpen] = useState<boolean>(false);
  const [previewedProTheme, setPreviewedProTheme] = useState<SoundThemeId | null>(null);
  const [playingId, setPlayingId] = useState<string | null>(null);
  const [loadingAudioId, setLoadingAudioId] = useState<string | null>(null);
  const [audioError, setAudioError] = useState<string>("");

  const audioElRef = useRef<HTMLAudioElement | null>(null);
  const localAudioUrlsRef = useRef<Map<string, string>>(new Map());
  const recorderRef = useRef<MediaRecorder | null>(null);
  const streamRef = useRef<MediaStream | null>(null);
  const chunksRef = useRef<Blob[]>([]);
  const recordStartRef = useRef<number>(0);
  const animRef = useRef<number | null>(null);
  const timerRef = useRef<number | null>(null);
  const audioCtxRef = useRef<AudioContext | null>(null);
  const testStreamRef = useRef<MediaStream | null>(null);
  const testAnimRef = useRef<number | null>(null);
  const testCtxRef = useRef<AudioContext | null>(null);
  const handledAuthUrlsRef = useRef<Set<string>>(new Set());
  const edgeSwipeRef = useRef<{ x: number; y: number } | null>(null);
  const onboardingRef = useRef({ showOnboarding, onboardingStep });
  onboardingRef.current = { showOnboarding, onboardingStep };

  // Theme + Android status bar icon sync
  useEffect(() => {
    localStorage.setItem(THEME_KEY, themePref);
    const apply = () => {
      const isDark =
        themePref === "dark" ||
        (themePref === "system" &&
          window.matchMedia("(prefers-color-scheme: dark)").matches);
      document.documentElement.setAttribute("data-theme", isDark ? "dark" : "light");
      syncSystemBars(isDark);
    };
    apply();
    if (themePref === "system") {
      const mq = window.matchMedia("(prefers-color-scheme: dark)");
      mq.addEventListener("change", apply);
      return () => mq.removeEventListener("change", apply);
    }
  }, [themePref]);

  useEffect(() => {
    localStorage.setItem(HISTORY_KEY, JSON.stringify(history));
  }, [history]);
  useEffect(() => {
    localStorage.setItem(MANUAL_TERMS_KEY, JSON.stringify(manualTerms));
  }, [manualTerms]);
  useEffect(() => {
    localStorage.setItem(AUTO_TERMS_KEY, JSON.stringify(autoTerms));
  }, [autoTerms]);
  useEffect(() => {
    localStorage.setItem(DEVICE_LABEL_KEY, deviceLabel);
  }, [deviceLabel]);

  const isProOrOwner = (s: AuthSession | null) => {
    if (!s) return false;
    const p = (s.user.plan || "free").toLowerCase();
    return p === "pro" || p === "owner";
  };

  async function runCloudSync(activeSession: AuthSession | null = session) {
    if (!isProOrOwner(activeSession)) return;
    setSyncStatus("syncing");
    try {
      const snap = await pullCloudSync();
      if (!snap) {
        setSyncStatus("error");
        return;
      }

      if (snap.dictionary) {
        const cloudManual = snap.dictionary.manual || [];
        const cloudAuto = snap.dictionary.auto || [];

        setManualTerms((localPrev) => {
          const map = new Map<string, ManualTerm>();
          for (const item of cloudManual) {
            map.set(item.term.toLowerCase(), { term: item.term, hint: item.hint || "" });
          }
          for (const item of localPrev) {
            if (!map.has(item.term.toLowerCase())) {
              map.set(item.term.toLowerCase(), item);
            }
          }
          return Array.from(map.values());
        });

        setAutoTerms((localPrev) => {
          const map = new Map<string, AutoTerm>();
          for (const item of cloudAuto) {
            map.set(item.term.toLowerCase(), {
              term: item.term,
              raw: item.hint || undefined,
              addedAt: Date.now(),
            });
          }
          for (const item of localPrev) {
            if (!map.has(item.term.toLowerCase())) {
              map.set(item.term.toLowerCase(), item);
            }
          }
          return Array.from(map.values());
        });
      }

      if (typeof snap.audio_retention_days === "number") {
        setAudioRetentionDays(snap.audio_retention_days);
      }
      if (snap.product_name_style === "official" || snap.product_name_style === "spoken") {
        setProductNameStyle(snap.product_name_style);
        try { localStorage.setItem(PRODUCT_NAME_STYLE_KEY, snap.product_name_style); } catch {}
      }
      if (typeof snap.trailing_space_enabled === "boolean") {
        setTrailingSpaceEnabled(snap.trailing_space_enabled);
        try { localStorage.setItem(TRAILING_SPACE_KEY, String(snap.trailing_space_enabled)); } catch {}
        syncKeyboardTrailingSpace(snap.trailing_space_enabled);
      }
      if (typeof snap.app_aware_enabled === "boolean") {
        setAppAwareEnabled(snap.app_aware_enabled);
        try { localStorage.setItem(APP_AWARE_KEY, String(snap.app_aware_enabled)); } catch {}
      }

      if (snap.stats) {
        const pace = {
          wpm: Number(snap.stats.speaking_wpm) || 0,
          words: Number(snap.stats.speaking_words) || 0,
          seconds: Number(snap.stats.speaking_seconds) || 0,
        };
        setSyncedPace(pace);
        try { localStorage.setItem("verbatim-mobile-speaking-pace", JSON.stringify(pace)); } catch {}
        if (Array.isArray(snap.stats.daily)) {
          setDailyStats(snap.stats.daily);
          try { localStorage.setItem(DAILY_STATS_KEY, JSON.stringify(snap.stats.daily)); } catch {}
        }
        if (Array.isArray(snap.stats.devices)) {
          setDeviceStats(snap.stats.devices);
          try { localStorage.setItem(DEVICE_STATS_KEY, JSON.stringify(snap.stats.devices)); } catch {}
        }
      }

      if (Array.isArray(snap.history)) {
        const clearedMs = snap.history_cleared_at ? Date.parse(snap.history_cleared_at) : 0;
        const cloudItems: HistoryItem[] = snap.history.map((r) => {
          const words = countWords(r.text);
          const durationSec = r.duration_sec && r.duration_sec > 0 ? r.duration_sec : 0;
          const createdAt = Number.isNaN(Date.parse(r.created_at))
            ? Date.now()
            : Date.parse(r.created_at);
          return {
            id: r.id,
            text: r.text,
            rawText: r.raw_text || undefined,
            verifiedTerms: Array.isArray(r.verified_terms) ? r.verified_terms : [],
            words,
            durationSec,
            wpm: durationSec > 0 ? Math.round((words / Math.max(durationSec, 0.5)) * 60) : 0,
            deviceId: r.device_id || undefined,
            deviceName: r.device_name || undefined,
            deviceType: r.device_type || undefined,
            source: r.source === "file" ? "file" : undefined,
            fileName: r.file_name || undefined,
            translatedTo: r.translated_to || undefined,
            rewriteInstruction: r.rewrite_instruction || undefined,
            hasAudio: Boolean(r.has_audio),
            audioExpiresAt: r.audio_expires_at || null,
            createdAt,
          };
        });

        const isOwner = (activeSession?.user.plan || "").toLowerCase() === "owner";
        setHistory((localPrev) => {
          const map = new Map<string, HistoryItem>();
          for (const item of cloudItems) map.set(item.id, item);
          for (const item of localPrev) {
            if (clearedMs > 0 && item.createdAt <= clearedMs) continue;
            if (!map.has(item.id)) map.set(item.id, item);
          }
          const sorted = Array.from(map.values())
            .sort((a, b) => b.createdAt - a.createdAt);
          return isOwner ? sorted : sorted.slice(0, 100);
        });
      }

      setSyncStatus("synced");
    } catch {
      setSyncStatus("error");
    }
  }

  // Auto-sync when signed into a Pro/Owner account (and whenever returning to the foreground)
  useEffect(() => {
    if (!isProOrOwner(session)) return;
    let lastSyncMs = Date.now();
    runCloudSync(session);
    const onVisible = () => {
      if (document.visibilityState === "visible" && Date.now() - lastSyncMs > 60_000) {
        lastSyncMs = Date.now();
        runCloudSync(session);
      }
    };
    document.addEventListener("visibilitychange", onVisible);
    return () => document.removeEventListener("visibilitychange", onVisible);
  }, [session?.user.id, session?.user.plan]);

  // Re-check whether Verbatim Keyboard is enabled/active when returning from Android Settings
  const refreshKeyboardStatus = useCallback(() => {
    const enabled = isKeyboardEnabled();
    const selected = isKeyboardSelected();
    setKbEnabled(enabled);
    setKbSelected(selected);
    return { enabled, selected };
  }, []);

  useEffect(() => {
    refreshKeyboardStatus();
    window.addEventListener("focus", refreshKeyboardStatus);
    document.addEventListener("visibilitychange", refreshKeyboardStatus);
    return () => {
      window.removeEventListener("focus", refreshKeyboardStatus);
      document.removeEventListener("visibilitychange", refreshKeyboardStatus);
      if (kbPollRef.current !== null) {
        window.clearInterval(kbPollRef.current);
        kbPollRef.current = null;
      }
    };
  }, [refreshKeyboardStatus]);

  function handleShowKeyboardPicker() {
    showKeyboardPicker();
    if (kbPollRef.current !== null) {
      window.clearInterval(kbPollRef.current);
    }
    let ticks = 0;
    kbPollRef.current = window.setInterval(() => {
      ticks += 1;
      const status = refreshKeyboardStatus();
      if ((status.enabled && status.selected) || ticks >= 38) {
        if (kbPollRef.current !== null) {
          window.clearInterval(kbPollRef.current);
          kbPollRef.current = null;
        }
      }
    }, 400);
  }

  async function runUpdateCheck(silent = false) {
    if (!silent) {
      setUpdateStatus("checking");
      setUpdateMessage("");
    }
    lastUpdateCheckRef.current = Date.now();
    try {
      const info = await checkAndroidUpdate();
      if (!info) {
        if (!silent) {
          setUpdateStatus("error");
          setUpdateMessage("Couldn't check for updates right now.");
        }
        return;
      }
      const isNewer =
        info.versionCode > 0 && appVersion.versionCode > 0
          ? info.versionCode > appVersion.versionCode
          : info.version !== appVersion.version;
      if (isNewer) {
        setAvailableUpdate(info);
        setUpdateStatus("available");
        setUpdateMessage("");
      } else {
        setAvailableUpdate(null);
        if (!silent) {
          setUpdateStatus("up-to-date");
          setUpdateMessage(`You're up to date (v${appVersion.version}).`);
        }
      }
    } catch {
      if (!silent) {
        setUpdateStatus("error");
        setUpdateMessage("Couldn't check for updates right now.");
      }
    }
  }

  async function installAvailableUpdate() {
    if (!availableUpdate || updateStatus === "downloading") return;
    setUpdateStatus("downloading");
    setUpdateProgress(0);
    setUpdateMessage("Downloading update…");
    const res = await downloadAndInstallUpdate(availableUpdate.url, (pct) => {
      setUpdateProgress(pct);
    });
    if (res.ok) {
      setUpdateStatus("available");
      setUpdateMessage(res.message);
    } else {
      setUpdateStatus("error");
      setUpdateMessage(res.message);
    }
  }

  // Silently check for app updates after launch and when returning to foreground
  useEffect(() => {
    const t = window.setTimeout(() => {
      runUpdateCheck(true);
    }, 2500);
    const maybeCheck = () => {
      if (document.visibilityState === "visible" && Date.now() - lastUpdateCheckRef.current > 5 * 60 * 1000) {
        runUpdateCheck(true);
      }
    };
    document.addEventListener("visibilitychange", maybeCheck);
    return () => {
      window.clearTimeout(t);
      document.removeEventListener("visibilitychange", maybeCheck);
    };
  }, []);

  // Keep native Verbatim Keyboard in sync with auth token, dictionary, and theme
  useEffect(() => {
    const isDark =
      themePref === "dark" ||
      (themePref === "system" &&
        window.matchMedia("(prefers-color-scheme: dark)").matches);
    syncKeyboardPrefs(manualTerms, isDark, deviceLabel);
  }, [session, manualTerms, themePref, deviceLabel]);

  // Initial session check
  useEffect(() => {
    let active = true;
    fetchAuthMe()
      .then((res) => {
        if (active) setSession(res);
      })
      .catch(() => {})
      .finally(() => {
        if (active) setAuthLoading(false);
      });
    return () => {
      active = false;
    };
  }, []);

  // Listen for browser sign-in callback deep link (deduplicated)
  useEffect(() => {
    const processCallback = async (callbackUrl: string) => {
      if (!callbackUrl || handledAuthUrlsRef.current.has(callbackUrl)) return;
      handledAuthUrlsRef.current.add(callbackUrl);

      setAuthError("");
      setAuthNotice("Finishing sign-in…");
      setBrowserAuthWaiting(true);
      try {
        const s = await completeBrowserAuthCallback(callbackUrl);
        setSession(s);
        setAuthNotice("");
        const hasPriorUsage =
          (s.usage?.runs ?? 0) > 0 || (s.usage?.cloud_words ?? 0) > 0;
        if (onboardingRef.current.showOnboarding && onboardingRef.current.onboardingStep === 1) {
          setIsReturningPhoneSetup(hasPriorUsage);
          setOnboardingStep(2);
        }
      } catch (err) {
        const msg = err instanceof Error ? err.message : String(err);
        setAuthNotice("");
        if (msg !== "__CANCELLED__") setAuthError(msg);
      } finally {
        setBrowserAuthWaiting(false);
      }
    };

    const handler = (ev: Event) => {
      const detail = (ev as CustomEvent<string>).detail;
      if (detail) processCallback(detail);
    };
    window.addEventListener("verbatim-oauth-callback", handler);

    const pending = window.VerbatimAndroid?.consumePendingOAuthUrl?.() || "";
    if (pending) processCallback(pending);

    const handleOpenSignIn = () => {
      if (onboardingRef.current.showOnboarding) {
        setOnboardingStep(1);
      } else {
        setTab("account");
        setAccountView("main");
      }
    };
    window.addEventListener("verbatim-open-signin", handleOpenSignIn);
    if (window.VerbatimAndroid?.consumePendingOpenSignIn?.()) {
      handleOpenSignIn();
    }

    return () => {
      window.removeEventListener("verbatim-oauth-callback", handler);
      window.removeEventListener("verbatim-open-signin", handleOpenSignIn);
    };
  }, []);

  useEffect(() => {
    return () => {
      stopAudioMonitoring();
      stopMicTest();
      cleanupOnboardingSampleResources();
    };
  }, []);

  async function openBrowserAuth(mode: "login" | "signup") {
    setAuthError("");
    setAuthNotice("Complete sign-in in your browser to return here automatically.");
    setBrowserAuthWaiting(true);
    try {
      const url = buildBrowserAuthUrl(mode);
      lastBrowserAuthUrlRef.current = url;
      await openUrl(url);
    } catch (err) {
      setAuthNotice("");
      setBrowserAuthWaiting(false);
      setAuthError(err instanceof Error ? err.message : "Could not open browser sign-in.");
    }
  }

  async function reopenBrowserAuth() {
    if (!lastBrowserAuthUrlRef.current) return;
    try {
      await openUrl(lastBrowserAuthUrlRef.current);
    } catch (err) {
      setAuthError(err instanceof Error ? err.message : "Could not reopen browser sign-in.");
    }
  }

  function cancelBrowserAuth() {
    setBrowserAuthWaiting(false);
    setAuthNotice("");
    setAuthError("");
    lastBrowserAuthUrlRef.current = "";
  }

  function cleanupOnboardingSampleResources() {
    if (onboardingSampleRafRef.current !== null) {
      cancelAnimationFrame(onboardingSampleRafRef.current);
      onboardingSampleRafRef.current = null;
    }
    if (onboardingSampleRecorderRef.current) {
      try {
        if (onboardingSampleRecorderRef.current.state !== "inactive") {
          onboardingSampleRecorderRef.current.onstop = null;
          onboardingSampleRecorderRef.current.stop();
        }
      } catch {
        // ignore
      }
      onboardingSampleRecorderRef.current = null;
    }
    if (onboardingSampleCtxRef.current) {
      onboardingSampleCtxRef.current.close().catch(() => {});
      onboardingSampleCtxRef.current = null;
    }
    if (onboardingSampleStreamRef.current) {
      onboardingSampleStreamRef.current.getTracks().forEach((t) => t.stop());
      onboardingSampleStreamRef.current = null;
    }
    onboardingSampleChunksRef.current = [];
    setOnboardingSampleLevels([6, 6, 6, 6, 6]);
  }

  function resetOnboardingSample() {
    cleanupOnboardingSampleResources();
    setOnboardingSampleState("idle");
    setOnboardingSampleRaw("");
    setOnboardingSampleClean("");
    setOnboardingSampleVerified([]);
    setOnboardingSampleError("");
    setOnboardingSamplePreview(false);
  }

  async function startOnboardingSample() {
    if (!session) {
      setOnboardingSampleError("Sign in first to try live dictation.");
      return;
    }
    setOnboardingSampleError("");
    setOnboardingSampleRaw("");
    setOnboardingSampleClean("");
    setOnboardingSampleVerified([]);
    setOnboardingSamplePreview(false);
    try {
      const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      onboardingSampleStreamRef.current = stream;
      const candidates = [
        "audio/webm;codecs=opus",
        "audio/webm",
        "audio/mp4",
        "audio/ogg;codecs=opus",
      ];
      const mimeType = candidates.find((m) => MediaRecorder.isTypeSupported(m));
      const recorder = mimeType
        ? new MediaRecorder(stream, { mimeType })
        : new MediaRecorder(stream);
      onboardingSampleChunksRef.current = [];
      recorder.ondataavailable = (ev) => {
        if (ev.data && ev.data.size > 0) onboardingSampleChunksRef.current.push(ev.data);
      };
      recorder.onstop = async () => {
        const blob = new Blob(onboardingSampleChunksRef.current, {
          type: recorder.mimeType || "audio/webm",
        });
        cleanupOnboardingSampleResources();
        if (blob.size < 400) {
          setOnboardingSampleError("No audio captured — tap Record and read the sentence aloud.");
          setOnboardingSampleState("idle");
          return;
        }
        setOnboardingSampleState("processing");
        try {
          const res = await dictateAudio(blob, manualTerms);
          const clean = (res.text || "").trim();
          if (!clean) {
            setOnboardingSampleError("Didn't catch any speech — try speaking a little closer to your mic.");
            setOnboardingSampleState("idle");
            return;
          }
          setOnboardingSampleRaw((res.raw_text || "").trim());
          setOnboardingSampleClean(clean);
          setOnboardingSampleVerified(Array.isArray(res.verified_terms) ? res.verified_terms : []);
          setOnboardingSamplePreview(false);
          setOnboardingSampleState("done");
        } catch (err) {
          setOnboardingSampleError(
            err instanceof Error ? err.message : "Could not process sample dictation."
          );
          setOnboardingSampleState("idle");
        }
      };
      onboardingSampleRecorderRef.current = recorder;

      const ctx = new AudioContext();
      onboardingSampleCtxRef.current = ctx;
      const src = ctx.createMediaStreamSource(stream);
      const analyser = ctx.createAnalyser();
      analyser.fftSize = 64;
      src.connect(analyser);
      const freq = new Uint8Array(analyser.frequencyBinCount);
      const tick = () => {
        analyser.getByteFrequencyData(freq);
        setOnboardingSampleLevels(
          [1, 3, 5, 8, 11].map((idx) => Math.round(6 + ((freq[idx] || 0) / 255) * 18))
        );
        onboardingSampleRafRef.current = requestAnimationFrame(tick);
      };
      onboardingSampleRafRef.current = requestAnimationFrame(tick);

      recorder.start();
      setOnboardingSampleState("recording");
    } catch {
      cleanupOnboardingSampleResources();
      setOnboardingSampleError("Could not access this microphone.");
      setOnboardingSampleState("idle");
    }
  }

  function stopOnboardingSample() {
    if (
      onboardingSampleRecorderRef.current &&
      onboardingSampleRecorderRef.current.state !== "inactive"
    ) {
      setOnboardingSampleState("processing");
      onboardingSampleRecorderRef.current.stop();
    }
  }

  function showOnboardingSamplePreview() {
    setOnboardingSampleError("");
    setOnboardingSampleRaw(
      "Um, I'm meeting Alex on Tuesday, wait no, Wednesday, at Starbucks to test my new Air Pods Pro."
    );
    setOnboardingSampleClean(
      "I'm meeting Alex on Wednesday at Starbucks to test my new AirPods Pro."
    );
    setOnboardingSampleVerified(["AirPods Pro"]);
    setOnboardingSamplePreview(true);
    setOnboardingSampleState("done");
  }

  function getOnboardingCleanupBadges(raw: string, clean: string): string[] {
    const badges: string[] = [];
    if (!raw || !clean || raw.trim().toLowerCase() === clean.trim().toLowerCase()) {
      return badges;
    }
    const fillerRe = /\b(um+|uh+|er+|ah+|like)\b/i;
    const rawFillers = (raw.match(/\b(um+|uh+|er+|ah+)\b/gi) || []).length;
    const cleanFillers = (clean.match(/\b(um+|uh+|er+|ah+)\b/gi) || []).length;
    if ((fillerRe.test(raw) && !fillerRe.test(clean)) || rawFillers > cleanFillers) {
      badges.push("Fillers removed");
    }
    const corrRe = /\b(wait\s+no|no\s+wait|actually|i\s+mean|sorry)\b/i;
    if (corrRe.test(raw) && !corrRe.test(clean)) {
      badges.push("Self-correction applied");
    }
    if (badges.length === 0) {
      badges.push("Grammar & punctuation cleaned");
    }
    return badges;
  }

  function finishOnboarding() {
    stopMicTest();
    resetOnboardingSample();
    setOnboardingDone(true);
    setIsReturningPhoneSetup(false);
    setShowOnboarding(false);
    setOnboardingStep(0);
  }

  function stopMicTest() {
    if (testAnimRef.current !== null) {
      cancelAnimationFrame(testAnimRef.current);
      testAnimRef.current = null;
    }
    if (testCtxRef.current) {
      testCtxRef.current.close().catch(() => {});
      testCtxRef.current = null;
    }
    if (testStreamRef.current) {
      testStreamRef.current.getTracks().forEach((t) => t.stop());
      testStreamRef.current = null;
    }
    setMeterBars(Array(14).fill(6));
  }

  async function enableMicTest() {
    setMicError("");
    setMicNoSignal(false);
    setMicHearing(false);
    setMicLevelPct(0);
    let everHeardSignal = false;
    try {
      const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      testStreamRef.current = stream;
      setMicReady(true);
      const ctx = new AudioContext();
      testCtxRef.current = ctx;
      const src = ctx.createMediaStreamSource(stream);
      const analyser = ctx.createAnalyser();
      analyser.fftSize = 64;
      src.connect(analyser);
      const freq = new Uint8Array(analyser.frequencyBinCount);
      if (micSilenceTimerRef.current !== null) {
        window.clearTimeout(micSilenceTimerRef.current);
      }
      micSilenceTimerRef.current = window.setTimeout(() => {
        if (!everHeardSignal) setMicNoSignal(true);
      }, 3000);
      const tick = () => {
        analyser.getByteFrequencyData(freq);
        let sum = 0;
        for (let i = 0; i < freq.length; i++) sum += freq[i];
        const avg = sum / freq.length;
        const norm = Math.min(1, avg / 55);
        setMicLevelPct(Math.round(norm * 100));
        if (norm > 0.015) {
          everHeardSignal = true;
          setMicNoSignal(false);
        }
        if (norm > 0.14) {
          setMicHearing(true);
          if (micHoldTimerRef.current !== null) {
            window.clearTimeout(micHoldTimerRef.current);
          }
          micHoldTimerRef.current = window.setTimeout(() => {
            setMicHearing(false);
          }, 900);
        }
        const bars = Array.from({ length: 14 }, (_, i) => {
          const v = freq[i % freq.length] || 0;
          return Math.round(6 + (v / 255) * 26);
        });
        setMeterBars(bars);
        testAnimRef.current = requestAnimationFrame(tick);
      };
      testAnimRef.current = requestAnimationFrame(tick);
    } catch {
      setMicReady(false);
      setMicError("Could not access this microphone.");
      setMicNoSignal(true);
    }
  }

  function stopAudioMonitoring() {
    if (animRef.current !== null) {
      cancelAnimationFrame(animRef.current);
      animRef.current = null;
    }
    if (timerRef.current !== null) {
      window.clearInterval(timerRef.current);
      timerRef.current = null;
    }
    if (audioCtxRef.current) {
      audioCtxRef.current.close().catch(() => {});
      audioCtxRef.current = null;
    }
    if (streamRef.current) {
      streamRef.current.getTracks().forEach((t) => t.stop());
      streamRef.current = null;
    }
    setWaveLevels([6, 6, 6, 6, 6]);
  }

  async function copyText(text: string, id: string) {
    try {
      await navigator.clipboard.writeText(text);
    } catch {
      const ta = document.createElement("textarea");
      ta.value = text;
      document.body.appendChild(ta);
      ta.select();
      document.execCommand("copy");
      document.body.removeChild(ta);
    }
    setCopiedId(id);
    window.setTimeout(() => {
      setCopiedId((cur) => (cur === id ? null : cur));
    }, 1500);
  }

  async function startRecording() {
    setDictateError("");
    if (!session) {
      openBrowserAuth("login");
      return;
    }
    try {
      try {
        const nav = navigator as Navigator & { audioSession?: { type: string } };
        if (nav.audioSession) {
          nav.audioSession.type = "play-and-record";
        }
      } catch {}
      const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      streamRef.current = stream;
      const candidates = [
        "audio/webm;codecs=opus",
        "audio/webm",
        "audio/mp4",
        "audio/ogg;codecs=opus",
      ];
      const mimeType = candidates.find((m) => MediaRecorder.isTypeSupported(m));
      const recorder = mimeType
        ? new MediaRecorder(stream, { mimeType })
        : new MediaRecorder(stream);

      chunksRef.current = [];
      recorder.ondataavailable = (ev) => {
        if (ev.data && ev.data.size > 0) chunksRef.current.push(ev.data);
      };
      recorder.onstop = async () => {
        const durationSec = Math.max(0.5, (Date.now() - recordStartRef.current) / 1000);
        const blob = new Blob(chunksRef.current, {
          type: recorder.mimeType || "audio/webm",
        });
        stopAudioMonitoring();
        if (blob.size < 400) {
          setDictateState("idle");
          setDictateError("No audio captured. Tap the mic and speak clearly.");
          return;
        }
        await sendDictation(blob, durationSec);
      };

      recorderRef.current = recorder;
      recordStartRef.current = Date.now();
      setRecordSeconds(0);
      timerRef.current = window.setInterval(() => {
        const secs = Math.floor((Date.now() - recordStartRef.current) / 1000);
        setRecordSeconds(secs);
        if (secs >= MOBILE_MAX_RECORD_SECONDS) {
          if (timerRef.current !== null) {
            window.clearInterval(timerRef.current);
            timerRef.current = null;
          }
          stopRecording();
        }
      }, 250);

      const ctx = new AudioContext();
      audioCtxRef.current = ctx;
      const src = ctx.createMediaStreamSource(stream);
      const analyser = ctx.createAnalyser();
      analyser.fftSize = 64;
      src.connect(analyser);
      const freq = new Uint8Array(analyser.frequencyBinCount);
      const tick = () => {
        analyser.getByteFrequencyData(freq);
        setWaveLevels([1, 3, 5, 8, 11].map((idx) => Math.round(6 + ((freq[idx] || 0) / 255) * 16)));
        animRef.current = requestAnimationFrame(tick);
      };
      animRef.current = requestAnimationFrame(tick);

      recorder.start();
      playStartSound();
      setDictateState("recording");
    } catch (err) {
      stopAudioMonitoring();
      setDictateState("idle");
      setDictateError(
        err instanceof Error
          ? err.message
          : "Microphone access was denied. Allow mic permission in Android Settings."
      );
    }
  }

  function stopRecording() {
    if (recorderRef.current && recorderRef.current.state !== "inactive") {
      playStopSound();
      setDictateState("processing");
      recorderRef.current.stop();
    }
  }

  async function sendDictation(blob: Blob, durationSec: number) {
    setDictateState("processing");
    setDictateError("");
    try {
      const res = await dictateAudio(blob, manualTerms);
      const text = (res.text || "").trim();
      if (!text) {
        playCancelSound();
        setDictateError("Didn't catch any speech—try again.");
        setDictateState("idle");
        return;
      }

      playDoneSound();
      const words = countWords(text);
      const wpm = Math.round((words / Math.max(durationSec, 0.5)) * 60);
      const verifiedTerms = Array.isArray(res.verified_terms) ? res.verified_terms : [];

      const entry: HistoryItem = {
        id: `${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
        text,
        rawText: res.raw_text,
        verifiedTerms,
        words,
        durationSec,
        wpm,
        deviceId: getDeviceId(),
        deviceName: deviceLabel.trim() || "Android",
        deviceType: "Phone",
        createdAt: Date.now(),
      };
      const localUrl = URL.createObjectURL(blob);
      localAudioUrlsRef.current.set(entry.id, localUrl);

      const isOwner = (session?.user.plan || "").toLowerCase() === "owner";
      setLastResult(entry);
      setHistory((prev) => {
        const next = [entry, ...prev];
        return isOwner ? next : next.slice(0, 100);
      });
      if (isProOrOwner(session)) {
        upsertCloudHistory([entry], isOwner)
          .then((ok) => {
            if (!ok || audioRetentionDays <= 0) return;
            uploadCloudAudio(entry.id, blob)
              .then((up) => {
                if (!up.ok) return;
                setHistory((prev) =>
                  prev.map((x) =>
                    x.id === entry.id
                      ? { ...x, hasAudio: true, audioExpiresAt: up.audio_expires_at || null }
                      : x
                  )
                );
              })
              .catch(() => {});
          })
          .catch(() => {});
      }
      if (session && words > 0) {
        pushCloudStatsIncrement(words, durationSec, deviceLabel).catch(() => {});
      }

      const learned =
        Array.isArray(res.verified_entries) && res.verified_entries.length > 0
          ? res.verified_entries
              .filter((e) => typeof e.official === "string" && e.official.trim())
              .map((e) => ({ term: e.official!.trim(), raw: e.raw?.trim() }))
          : verifiedTerms.map((t) => ({ term: t, raw: undefined }));

      if (learned.length > 0) {
        setAutoTerms((prev) => {
          const existing = new Set(prev.map((x) => x.term.toLowerCase()));
          const additions: AutoTerm[] = [];
          for (const item of learned) {
            if (!existing.has(item.term.toLowerCase())) {
              existing.add(item.term.toLowerCase());
              additions.push({ term: item.term, raw: item.raw, addedAt: Date.now() });
            }
          }
          return additions.length > 0 ? [...additions, ...prev] : prev;
        });
        if (isProOrOwner(session)) {
          upsertCloudDictionary(
            "auto",
            learned.map((l) => ({ term: l.term, hint: l.raw || "" }))
          ).catch(() => {});
        }
      }

      fetchAuthMe()
        .then((s) => {
          if (s) setSession(s);
        })
        .catch(() => {});
    } catch (err) {
      setDictateError(err instanceof Error ? err.message : "Dictation failed.");
    } finally {
      setDictateState("idle");
    }
  }

  function stopPlayback() {
    if (audioElRef.current) {
      audioElRef.current.pause();
      audioElRef.current.currentTime = 0;
      audioElRef.current = null;
    }
    setPlayingId(null);
    setLoadingAudioId(null);
  }

  function hasPlayableAudio(item: HistoryItem): boolean {
    if (localAudioUrlsRef.current.has(item.id)) return true;
    if (!item.hasAudio) return false;
    if (item.audioExpiresAt) {
      const exp = Date.parse(item.audioExpiresAt);
      if (!Number.isNaN(exp) && exp <= Date.now()) return false;
    }
    return isProOrOwner(session);
  }

  async function togglePlayAudio(item: HistoryItem) {
    setAudioError("");
    if (playingId === item.id || loadingAudioId === item.id) {
      stopPlayback();
      return;
    }
    stopPlayback();

    try {
      let url = localAudioUrlsRef.current.get(item.id);
      if (!url) {
        setLoadingAudioId(item.id);
        const blob = await downloadCloudAudio(item.id);
        url = URL.createObjectURL(blob);
        localAudioUrlsRef.current.set(item.id, url);
        setLoadingAudioId(null);
      }
      const audio = new Audio(url);
      audioElRef.current = audio;
      setPlayingId(item.id);
      audio.onended = () => {
        if (audioElRef.current === audio) {
          audioElRef.current = null;
          setPlayingId(null);
        }
      };
      audio.onerror = () => {
        if (audioElRef.current === audio) {
          audioElRef.current = null;
          setPlayingId(null);
          setAudioError("Could not play this audio clip on this device.");
        }
      };
      await audio.play();
    } catch (err) {
      stopPlayback();
      setAudioError(err instanceof Error ? err.message : "Could not play audio.");
    }
  }

  async function transcribeSelectedFile() {
    if (!session) {
      openBrowserAuth("login");
      return;
    }
    if (!isProOrOwner(session)) {
      setFileStatus("error");
      setFileError("Audio file transcription requires Verbatim Pro.");
      return;
    }
    if (!selectedFile) return;
    if (selectedFile.size > 25 * 1024 * 1024) {
      setFileStatus("error");
      setFileError("Audio file is larger than 25 MB. Please trim or compress it first.");
      return;
    }
    setFileStatus("processing");
    setFileError("");
    try {
      const res = await dictateAudio(selectedFile, manualTerms, {
        diarize: fileSpeakers === "multi",
        skipCleanup: fileCleanup === "verbatim",
      });
      const text = (res.text || "").trim();
      if (!text) {
        setFileStatus("error");
        setFileError("Didn't catch any speech in this file.");
        return;
      }
      const words = countWords(text);
      const verifiedTerms = Array.isArray(res.verified_terms) ? res.verified_terms : [];
      const entry: HistoryItem = {
        id: `${Date.now()}-${Math.random().toString(36).slice(2, 7)}`,
        text,
        rawText: res.raw_text,
        verifiedTerms,
        words,
        durationSec: 1,
        wpm: words,
        source: "file",
        fileName: selectedFile.name,
        deviceId: getDeviceId(),
        deviceName: deviceLabel.trim() || (isIOSDevice ? "iPhone" : "Android"),
        deviceType: "Phone",
        createdAt: Date.now(),
      };
      const localUrl = URL.createObjectURL(selectedFile);
      localAudioUrlsRef.current.set(entry.id, localUrl);
      const isOwner = (session?.user.plan || "").toLowerCase() === "owner";
      setFileResult(entry);
      setLastResult(entry);
      setHistory((prev) => {
        const next = [entry, ...prev];
        return isOwner ? next : next.slice(0, 100);
      });
      upsertCloudHistory([entry], isOwner)
        .then((ok) => {
          if (!ok || audioRetentionDays <= 0) return;
          uploadCloudAudio(entry.id, selectedFile)
            .then((up) => {
              if (!up.ok) return;
              setHistory((prev) =>
                prev.map((x) =>
                  x.id === entry.id
                    ? { ...x, hasAudio: true, audioExpiresAt: up.audio_expires_at || null }
                    : x
                )
              );
            })
            .catch(() => {});
        })
        .catch(() => {});
      setFileStatus("done");
    } catch (err) {
      setFileStatus("error");
      setFileError(err instanceof Error ? err.message : "Could not transcribe file.");
    }
  }

  function addManualTerm(e: React.FormEvent) {
    e.preventDefault();
    const t = newTerm.trim();
    if (!t) return;
    setManualTerms((prev) => {
      if (prev.some((x) => x.term.toLowerCase() === t.toLowerCase())) return prev;
      return [{ term: t, hint: newHint.trim() }, ...prev];
    });
    if (isProOrOwner(session)) {
      upsertCloudDictionary("manual", [{ term: t, hint: newHint.trim() }]).catch(() => {});
    }
    setNewTerm("");
    setNewHint("");
  }

  const displaySession: AuthSession | null = (() => {
    if (!session || tierPreview === "actual") return session;
    if (tierPreview === "free") {
      return {
        ...session,
        user: { ...session.user, plan: "free", trial_active: false },
        usage: { ...session.usage, word_limit: 2000 },
      };
    }
    if (tierPreview === "trial") {
      return {
        ...session,
        user: { ...session.user, plan: "pro", trial_active: true },
        usage: { ...session.usage, word_limit: 15000 },
      };
    }
    if (tierPreview === "pro") {
      return {
        ...session,
        user: { ...session.user, plan: "pro", trial_active: false },
        usage: { ...session.usage, word_limit: 100000 },
      };
    }
    return {
      ...session,
      user: { ...session.user, plan: "owner", trial_active: false },
      usage: { ...session.usage, word_limit: null },
    };
  })();
  const isOwnerAccount =
    (session?.user.plan || "").toLowerCase() === "owner" || Boolean(import.meta.env.DEV);
  const badge = planLabel(displaySession);
  const soundProUnlocked = isProOrOwner(displaySession);

  useEffect(() => {
    syncSoundSettings(soundsEnabled, soundTheme, soundProUnlocked);
    if (soundProUnlocked && previewedProTheme) {
      setPreviewedProTheme(null);
    }
  }, [soundsEnabled, soundTheme, soundProUnlocked, previewedProTheme]);

  // Merge cloud daily stats with local history fallback for streak heatmap.
  // Never display cached account stats when signed out.
  const effectiveHistory = session ? history : [];
  const effectiveDailyStats = session ? dailyStats : [];
  const effectiveDeviceStats = session ? deviceStats : [];

  const dailyMap = new Map<string, { words: number; runs: number; speechSec: number }>();
  if (effectiveDailyStats.length > 0) {
    for (const d of effectiveDailyStats) {
      dailyMap.set(d.day, {
        words: Number(d.words) || 0,
        runs: Number(d.runs) || 0,
        speechSec: Number(d.speech_seconds) || 0,
      });
    }
  } else {
    for (const item of effectiveHistory) {
      const k = dateKey(new Date(item.createdAt));
      const cur = dailyMap.get(k) || { words: 0, runs: 0, speechSec: 0 };
      cur.words += item.words;
      cur.runs += 1;
      cur.speechSec += Math.max(0, item.durationSec);
      dailyMap.set(k, cur);
    }
  }

  // Compute current & longest streak from active days
  let currentStreak = 0;
  let longestStreak = 0;
  {
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    const activeSet = new Set<string>();
    dailyMap.forEach((v, k) => {
      if (v.words > 0) activeSet.add(k);
    });
    const probe = new Date(today);
    if (!activeSet.has(dateKey(probe))) probe.setDate(probe.getDate() - 1);
    while (activeSet.has(dateKey(probe))) {
      currentStreak += 1;
      probe.setDate(probe.getDate() - 1);
    }
    const sortedDays = Array.from(activeSet).sort();
    let run = 0;
    let prevTime = 0;
    for (const k of sortedDays) {
      const t = Date.parse(`${k}T00:00:00`);
      if (prevTime > 0 && Math.round((t - prevTime) / 86400000) === 1) {
        run += 1;
      } else {
        run = 1;
      }
      if (run > longestStreak) longestStreak = run;
      prevTime = t;
    }
  }

  // Build compact 12-week heatmap grid (Mon..Sun rows × 12 week columns)
  const heatmapWeeks = (() => {
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    const todayDow = (today.getDay() + 6) % 7; // Mon=0..Sun=6
    const start = new Date(today);
    start.setDate(today.getDate() - todayDow - 11 * 7);
    let maxWords = 0;
    for (let i = 0; i < 84; i++) {
      const d = new Date(start);
      d.setDate(start.getDate() + i);
      const w = dailyMap.get(dateKey(d))?.words || 0;
      if (w > maxWords) maxWords = w;
    }
    const weeks: Array<Array<{ key: string; words: number; level: number; future: boolean }>> = [];
    for (let w = 0; w < 12; w++) {
      const col: Array<{ key: string; words: number; level: number; future: boolean }> = [];
      for (let r = 0; r < 7; r++) {
        const d = new Date(start);
        d.setDate(start.getDate() + w * 7 + r);
        const key = dateKey(d);
        const future = d.getTime() > today.getTime();
        const words = dailyMap.get(key)?.words || 0;
        let level = 0;
        if (!future && words > 0) {
          const ratio = maxWords > 0 ? words / maxWords : 1;
          level = ratio >= 0.75 ? 4 : ratio >= 0.45 ? 3 : ratio >= 0.2 ? 2 : 1;
        }
        col.push({ key, words, level, future });
      }
      weeks.push(col);
    }
    return weeks;
  })();

  // Aggregate total words / runs / devices (synced cloud totals take priority to match desktop).
  // Merge rows sharing the same device type + display name so reinstalled phones don't duplicate.
  const activeDevices = (() => {
    const raw: SyncDeviceStat[] =
      effectiveDeviceStats.length > 0
        ? effectiveDeviceStats
        : (() => {
            const map = new Map<string, SyncDeviceStat>();
            for (const item of effectiveHistory) {
              const id = item.deviceId || getDeviceId();
              const cur = map.get(id) || {
                device_id: id,
                device_type: item.deviceType || "Phone",
                display_name: item.deviceName || deviceLabel || "Android",
                words: 0,
                runs: 0,
              };
              cur.words += item.words;
              cur.runs += 1;
              map.set(id, cur);
            }
            return Array.from(map.values());
          })();
    const merged = new Map<string, SyncDeviceStat>();
    for (const dev of raw) {
      const isThisPhone = dev.device_id === getDeviceId();
      const name = (
        isThisPhone && deviceLabel.trim()
          ? deviceLabel.trim()
          : dev.display_name || "Device"
      ).trim();
      const key = `${(dev.device_type || "").toLowerCase()}:${name.toLowerCase()}`;
      const existing = merged.get(key);
      if (!existing) {
        merged.set(key, {
          ...dev,
          display_name: name,
          words: Number(dev.words) || 0,
          runs: Number(dev.runs) || 0,
        });
      } else {
        existing.words += Number(dev.words) || 0;
        existing.runs += Number(dev.runs) || 0;
        if (isThisPhone) existing.device_id = dev.device_id;
      }
    }
    return Array.from(merged.values()).sort((a, b) => (Number(b.words) || 0) - (Number(a.words) || 0));
  })();

  const totalWords =
    effectiveDeviceStats.length > 0
      ? activeDevices.reduce((sum, d) => sum + (Number(d.words) || 0), 0)
      : effectiveHistory.reduce((sum, item) => sum + item.words, 0);
  const totalRuns =
    effectiveDeviceStats.length > 0
      ? activeDevices.reduce((sum, d) => sum + (Number(d.runs) || 0), 0)
      : effectiveHistory.length;
  const avgWordsPerRun = totalRuns > 0 ? Math.round(totalWords / totalRuns) : 0;
  const maxDeviceWords = Math.max(1, ...activeDevices.map((d) => Number(d.words) || 0));

  // Uploaded files (including older untagged ones with no real recording time) never count
  const liveHistory = effectiveHistory.filter((item) => item.source !== "file");
  const timedEntries = liveHistory.filter(
    (item) => item.durationSec && item.durationSec > 0 && (item.words / item.durationSec) * 60 <= 300
  );
  const timedWords = timedEntries.reduce((sum, item) => sum + item.words, 0);
  const timedSeconds = timedEntries.reduce((sum, item) => sum + (item.durationSec || 0), 0);
  const cloudSpeechSeconds = Array.from(dailyMap.values()).reduce((sum, d) => sum + d.speechSec, 0);
  const effectiveSpeechSeconds = timedSeconds > 0 ? timedSeconds : cloudSpeechSeconds;
  const effectiveTimedWords = timedSeconds > 0 ? timedWords : totalWords;
  const avgWpm =
    session && syncedPace.wpm > 0
      ? syncedPace.wpm
      : effectiveSpeechSeconds > 0 && effectiveTimedWords > 0
      ? Math.round((effectiveTimedWords / effectiveSpeechSeconds) * 60)
      : totalWords > 0
        ? 140
        : 0;
  const typingBaselineWpm = 40;
  const speedMultiplier = avgWpm > 0 ? (avgWpm / typingBaselineWpm).toFixed(1) : "—";
  // Time stats use the measured seconds of the counted dictations, and only their words
  const useSynced = Boolean(session && syncedPace.seconds > 0);
  const paceWords = useSynced ? syncedPace.words : timedWords;
  const typingSeconds = paceWords > 0 ? Math.round((paceWords / typingBaselineWpm) * 60) : 0;
  const speakingSeconds = Math.round(useSynced ? syncedPace.seconds : timedSeconds);
  const savedSeconds = Math.max(0, typingSeconds - speakingSeconds);
  const savedFormatted = formatSavedDuration(savedSeconds);
  const gaugePct = Math.min(1, Math.max(0, avgWpm / 200));
  const gaugeRadius = 64;
  const gaugeCx = 90;
  const gaugeCy = 82;
  const gaugeArcLength = Math.PI * gaugeRadius;
  const gaugeAngle = Math.PI * (1 - gaugePct);
  const dotX = gaugeCx + gaugeRadius * Math.cos(gaugeAngle);
  const dotY = gaugeCy - gaugeRadius * Math.sin(gaugeAngle);
  const typingPct = typingBaselineWpm / 200;
  const tickAngle = Math.PI * (1 - typingPct);
  const tickX1 = gaugeCx + (gaugeRadius - 9) * Math.cos(tickAngle);
  const tickY1 = gaugeCy - (gaugeRadius - 9) * Math.sin(tickAngle);
  const tickX2 = gaugeCx + (gaugeRadius + 9) * Math.cos(tickAngle);
  const tickY2 = gaugeCy - (gaugeRadius + 9) * Math.sin(tickAngle);

  const userInitial = (
    session?.user.display_name ||
    session?.user.name ||
    session?.user.email ||
    "V"
  )
    .charAt(0)
    .toUpperCase();

  return (
    <div className="mobile-shell">
      <header className="topbar">
        <div className="brand">
          <BrandLogo />
          <span>Verbatim</span>
        </div>
        {tab !== "account" && (() => {
          const used = displaySession?.usage?.cloud_words ?? 0;
          const limit = displaySession?.usage?.word_limit ?? null;
          const hasCap = Boolean(displaySession && limit && limit > 0);
          const ratio = hasCap ? Math.min(1, Math.max(0, used / limit!)) : 0;
          return (
            <button
              type="button"
              className={`topbar-badge ${badge.cls}`}
              onClick={() => (session ? setTab("account") : openBrowserAuth("login"))}
              aria-label={hasCap ? `${badge.text}: ${used.toLocaleString()} of ${limit!.toLocaleString()} words` : badge.text}
            >
              {hasCap ? (
                <>
                  <UsageRing pct={ratio} />
                  <span>{formatCompactWords(used)} / {formatCompactWords(limit!)}</span>
                </>
              ) : (
                <span>{badge.text}</span>
              )}
            </button>
          );
        })()}
      </header>

      <main
        className="main-scroll"
        onTouchStart={(e) => {
          if (tab !== "account" || accountView === "main") {
            edgeSwipeRef.current = null;
            return;
          }
          const t = e.touches[0];
          if (t && t.clientX <= 28) {
            edgeSwipeRef.current = { x: t.clientX, y: t.clientY };
          } else {
            edgeSwipeRef.current = null;
          }
        }}
        onTouchEnd={(e) => {
          const start = edgeSwipeRef.current;
          edgeSwipeRef.current = null;
          if (!start || tab !== "account" || accountView === "main") return;
          const t = e.changedTouches[0];
          if (!t) return;
          const dx = t.clientX - start.x;
          const dy = t.clientY - start.y;
          if (dx >= 64 && Math.abs(dx) > Math.abs(dy) * 1.4) {
            setAccountView("main");
          }
        }}
      >
        {availableUpdate && (
          <div className="card" style={{ padding: 13, gap: 8, borderColor: "var(--border-strong)" }}>
            <div className="row-between">
              <div>
                <div className="card-title">Update available · v{availableUpdate.version}</div>
                <div className="card-sub">
                  {updateStatus === "downloading"
                    ? `Downloading… ${updateProgress}%`
                    : updateMessage || "A newer version of Verbatim is ready."}
                </div>
              </div>
              <button
                type="button"
                className="btn small primary"
                disabled={updateStatus === "downloading"}
                onClick={installAvailableUpdate}
              >
                {updateStatus === "downloading" ? `${updateProgress}%` : "Install"}
              </button>
            </div>
            {updateStatus === "downloading" && (
              <div className="usage-bar">
                <div className="usage-fill" style={{ width: `${updateProgress}%` }} />
              </div>
            )}
          </div>
        )}

        {tab === "home" && (
          <div key="tab-home" className="tab-panel">
            {!(kbEnabled && kbSelected) && (
              <div className="card" style={{ padding: 14, gap: 8 }}>
                <div className="row-between">
                  <div>
                    <div className="card-title">Verbatim Keyboard</div>
                    <div className="card-sub">
                      {kbEnabled
                        ? "Tap Switch to start dictating in any app."
                        : "Use voice + built-in ABC keys in any app."}
                    </div>
                  </div>
                  <div style={{ display: "flex", gap: 6 }}>
                    <button
                      type="button"
                      className={`btn small ${kbEnabled ? "done" : "primary"}`}
                      onClick={openKeyboardSettings}
                    >
                      {kbEnabled ? (
                        <>
                          <CheckIcon size={13} /> Enabled
                        </>
                      ) : (
                        "Enable"
                      )}
                    </button>
                    <button
                      type="button"
                      className={`btn small ${kbSelected ? "done" : kbEnabled ? "primary" : ""}`}
                      onClick={handleShowKeyboardPicker}
                    >
                      {kbSelected ? (
                        <>
                          <CheckIcon size={13} /> Active
                        </>
                      ) : (
                        "Switch"
                      )}
                    </button>
                  </div>
                </div>
              </div>
            )}

            {/* Streak Heatmap Card (compact 12-week mobile view matching desktop) */}
            <div className="card" style={{ gap: 12 }}>
              <div className="row-between">
                <div>
                  <div className="card-sub" style={{ marginBottom: 2 }}>Streak</div>
                  <div className="dash-kpi-row">
                    <span className="dash-kpi-num">{currentStreak}</span>
                    <span className="dash-kpi-unit">{currentStreak === 1 ? "day" : "days"}</span>
                  </div>
                </div>
                <span className="dash-pill">
                  <svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                    <path d="M6 9H4.5a2.5 2.5 0 0 1 0-5H6" />
                    <path d="M18 9h1.5a2.5 2.5 0 0 0 0-5H18" />
                    <path d="M4 22h16" />
                    <path d="M10 14.66V17c0 .55-.47.98-.97 1.21C7.85 18.75 7 20.24 7 22" />
                    <path d="M14 14.66V17c0 .55.47.98.97 1.21C16.15 18.75 17 20.24 17 22" />
                    <path d="M18 2H6v7a6 6 0 0 0 12 0V2Z" />
                  </svg>
                  Longest {longestStreak} {longestStreak === 1 ? "day" : "days"}
                </span>
              </div>
              <div className="heatmap-grid" aria-label="12-week dictation activity">
                {heatmapWeeks.map((week, wi) => (
                  <div key={wi} className="heatmap-col">
                    {week.map((cell) => {
                      const isSelected = selectedDay?.key === cell.key;
                      return (
                        <button
                          key={cell.key}
                          type="button"
                          disabled={cell.future}
                          aria-label={`${cell.key}: ${cell.words} words`}
                          className={`heatmap-cell ${cell.future ? "future" : cell.level > 0 ? `lvl-${cell.level}` : ""} ${isSelected ? "selected" : ""}`}
                          onClick={() => {
                            if (cell.future) return;
                            setSelectedDay((prev) =>
                              prev?.key === cell.key ? null : { key: cell.key, words: cell.words }
                            );
                          }}
                        />
                      );
                    })}
                  </div>
                ))}
              </div>
              <div className="meta-row" style={{ fontSize: 11, minHeight: 18 }}>
                <span>Last 12 weeks</span>
                {selectedDay && (
                  <span className="heatmap-preview">
                    {new Date(`${selectedDay.key}T00:00:00`).toLocaleDateString(undefined, {
                      weekday: "short",
                      month: "short",
                      day: "numeric",
                    })}{" "}
                    · {selectedDay.words.toLocaleString()} {selectedDay.words === 1 ? "word" : "words"}
                  </span>
                )}
              </div>
            </div>

            {/* Words dictated + Device breakdown (scaled to top device) */}
            <div className="card" style={{ gap: 10 }}>
              <div className="row-between">
                <div className="card-title">Words dictated</div>
                <span className="dash-pill">{totalRuns.toLocaleString()} {totalRuns === 1 ? "run" : "runs"}</span>
              </div>
              <div className="dash-kpi-row">
                <span className="dash-kpi-num">{totalWords.toLocaleString()}</span>
                <span className="dash-kpi-unit">words</span>
              </div>
              <div className="card-sub">Avg {avgWordsPerRun.toLocaleString()} per run</div>
              {activeDevices.length > 0 && (
                <div className="stack" style={{ gap: 9, marginTop: 4, paddingTop: 10, borderTop: "1px solid var(--border)" }}>
                  {activeDevices.map((dev) => {
                    const pct = Math.max(4, Math.round(((Number(dev.words) || 0) / maxDeviceWords) * 100));
                    const isThisPhone = dev.device_id === getDeviceId();
                    const friendlyName = isThisPhone && deviceLabel.trim()
                      ? deviceLabel.trim()
                      : dev.display_name || "Device";
                    return (
                      <div key={dev.device_id} className="device-row">
                        <div className="row-between" style={{ fontSize: 12 }}>
                          <span style={{ display: "inline-flex", alignItems: "center", gap: 6, color: "var(--text-secondary)", fontWeight: 600 }}>
                            <DeviceIcon type={dev.device_type} />
                            {friendlyName}
                          </span>
                          <span style={{ color: "var(--text-muted)", fontWeight: 600 }}>
                            {(Number(dev.words) || 0).toLocaleString()}
                          </span>
                        </div>
                        <div className="device-track">
                          <div className="device-fill" style={{ width: `${pct}%` }} />
                        </div>
                      </div>
                    );
                  })}
                </div>
              )}
            </div>

            {/* Speaking pace + semi-circular gauge */}
            <div className="card" style={{ gap: 8 }}>
              <div className="row-between">
                <div className="card-title">Speaking pace</div>
                <span className="dash-pill">{speedMultiplier === "—" ? "—" : `${speedMultiplier}× faster`}</span>
              </div>
              <div className="dash-kpi-row">
                <span className="dash-kpi-num">{avgWpm || "—"}</span>
                <span className="dash-kpi-unit">wpm</span>
              </div>
              <div className="pace-gauge">
                <svg width="204" height="104" viewBox="0 0 180 96" aria-hidden="true">
                  <path
                    d={`M ${gaugeCx - gaugeRadius} ${gaugeCy} A ${gaugeRadius} ${gaugeRadius} 0 0 1 ${gaugeCx + gaugeRadius} ${gaugeCy}`}
                    fill="none"
                    stroke="var(--accent-soft)"
                    strokeWidth="12"
                    strokeLinecap="round"
                  />
                  <path
                    className="pace-gauge-fill"
                    d={`M ${gaugeCx - gaugeRadius} ${gaugeCy} A ${gaugeRadius} ${gaugeRadius} 0 0 1 ${gaugeCx + gaugeRadius} ${gaugeCy}`}
                    fill="none"
                    stroke="var(--accent)"
                    strokeWidth="12"
                    strokeLinecap="round"
                    strokeDasharray={`${gaugeArcLength}`}
                    strokeDashoffset={`${gaugeArcLength * (1 - gaugePct)}`}
                  />
                  <line
                    x1={tickX1}
                    y1={tickY1}
                    x2={tickX2}
                    y2={tickY2}
                    stroke="var(--text-muted)"
                    strokeWidth="2.2"
                    strokeLinecap="round"
                  />
                  <circle
                    cx={dotX}
                    cy={dotY}
                    r="5.5"
                    fill="var(--surface)"
                    stroke="var(--accent)"
                    strokeWidth="3"
                  />
                </svg>
                <div className="pace-gauge-labels">
                  <span>0</span>
                  <span className="pace-gauge-legend">
                    <i className="pace-tick-swatch" aria-hidden="true" />
                    Avg typing (40)
                  </span>
                  <span>200</span>
                </div>
              </div>
            </div>

            {/* Time saved comparison card */}
            <div className="card" style={{ gap: 10 }}>
              <div className="card-title">Time saved</div>
              <div className="dash-kpi-row">
                <span className="dash-kpi-num">{savedFormatted.num}</span>
                <span className="dash-kpi-unit">{savedFormatted.unit}</span>
              </div>
              <div className="stack" style={{ gap: 8, marginTop: 2 }}>
                <div className="device-row">
                  <div className="row-between" style={{ fontSize: 12 }}>
                    <span style={{ color: "var(--text-secondary)", fontWeight: 600 }}>Average typing</span>
                    <span style={{ color: "var(--text-muted)" }}>{formatSavedDuration(typingSeconds).num} {formatSavedDuration(typingSeconds).unit}</span>
                  </div>
                  <div className="device-track">
                    <div className="device-fill" style={{ width: totalWords > 0 ? "100%" : "0%", opacity: 0.35 }} />
                  </div>
                </div>
                <div className="device-row">
                  <div className="row-between" style={{ fontSize: 12 }}>
                    <span style={{ color: "var(--text-secondary)", fontWeight: 600 }}>Speaking</span>
                    <span style={{ color: "var(--text-muted)" }}>{formatSavedDuration(speakingSeconds).num} {formatSavedDuration(speakingSeconds).unit}</span>
                  </div>
                  <div className="device-track">
                    <div
                      className="device-fill"
                      style={{
                        width: typingSeconds > 0 ? `${Math.max(4, Math.min(100, Math.round((speakingSeconds / typingSeconds) * 100)))}%` : "0%",
                      }}
                    />
                  </div>
                </div>
              </div>
            </div>

            {displaySession && (() => {
              const used = displaySession.usage?.cloud_words ?? 0;
              const limit = displaySession.usage?.word_limit ?? null;
              const pct = limit ? Math.min(100, Math.round((used / limit) * 100)) : 0;
              return (
                <div className="card" style={{ gap: 8 }}>
                  <div className="row-between">
                    <div className="card-title">Usage</div>
                    <span className="card-sub">
                      {limit
                        ? `${used.toLocaleString()} / ${limit.toLocaleString()} words`
                        : `${used.toLocaleString()} words · Unlimited`}
                    </span>
                  </div>
                  {limit && (
                    <div className="usage-bar">
                      <div className="usage-fill" style={{ width: `${pct}%` }} />
                    </div>
                  )}
                </div>
              );
            })()}
          </div>
        )}

        {tab === "capture" && (
          <div key={`tab-capture-${captureMode}`} className="tab-panel dictate-stage">
            <div className="segmented">
              <button
                type="button"
                className={`seg-btn ${captureMode === "voice" ? "active" : ""}`}
                onClick={() => setCaptureMode("voice")}
              >
                Voice
              </button>
              <button
                type="button"
                className={`seg-btn ${captureMode === "file" ? "active" : ""}`}
                onClick={() => setCaptureMode("file")}
              >
                File
              </button>
            </div>

            {captureMode === "voice" ? (
              <>
                {lastResult && (
                  <div className="result-card result-card-appear">
                    <div className="result-text">{lastResult.text}</div>
                    {lastResult.verifiedTerms.length > 0 && (
                      <div className="pills-row">
                        {lastResult.verifiedTerms.map((term) => (
                          <span key={term} className="verified-pill">
                            <CheckIcon size={11} />
                            {term}
                          </span>
                        ))}
                      </div>
                    )}
                    <div className="meta-row">
                      <span>
                        {lastResult.words} words · {lastResult.wpm} WPM
                      </span>
                      <button
                        type="button"
                        className="btn small primary"
                        onClick={() => copyText(lastResult.text, lastResult.id)}
                      >
                        {copiedId === lastResult.id ? "Copied" : "Copy text"}
                      </button>
                    </div>
                  </div>
                )}

                {dictateError && <div className="error-banner">{dictateError}</div>}

                <div className="dictate-center">
                  <div className="mic-btn-wrap">
                    <div className={`mic-pulse-ring${dictateState === "recording" ? " active" : ""}`} aria-hidden="true" />
                    <button
                      type="button"
                      className={`mic-btn ${dictateState === "recording" ? "recording" : ""} ${dictateState === "processing" ? "processing" : ""}`}
                      onClick={() => {
                        if (dictateState === "idle") startRecording();
                        else if (dictateState === "recording") stopRecording();
                      }}
                      disabled={dictateState === "processing"}
                      aria-label={dictateState === "recording" ? "Stop recording" : "Start recording"}
                    >
                      {dictateState === "recording" ? (
                        <div className="waveform" aria-hidden="true">
                          {waveLevels.map((h, i) => (
                            <div key={i} className="wave-bar" style={{ height: `${Math.max(5, Math.min(28, h))}px` }} />
                          ))}
                        </div>
                      ) : dictateState === "processing" ? (
                        <div className="kb-dots" aria-hidden="true">
                          <span className="kb-dot" />
                          <span className="kb-dot" />
                          <span className="kb-dot" />
                        </div>
                      ) : (
                        <svg width="30" height="30" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.0" strokeLinecap="round" strokeLinejoin="round">
                          <path d="M12 2a3 3 0 0 0-3 3v7a3 3 0 0 0 6 0V5a3 3 0 0 0-3-3Z" />
                          <path d="M19 10v2a7 7 0 0 1-14 0v-2" />
                          <line x1="12" x2="12" y1="19" y2="22" />
                        </svg>
                      )}
                    </button>
                  </div>

                  <div
                    className={`status-label${
                      dictateState === "recording" &&
                      MOBILE_MAX_RECORD_SECONDS - recordSeconds <= RECORD_WARNING_SECONDS
                        ? " warning"
                        : ""
                    }`}
                  >
                    {dictateState === "recording"
                      ? MOBILE_MAX_RECORD_SECONDS - recordSeconds <= RECORD_WARNING_SECONDS
                        ? `Listening · ${Math.max(0, MOBILE_MAX_RECORD_SECONDS - recordSeconds)}s left`
                        : `Listening · ${recordSeconds}s`
                      : dictateState === "processing"
                        ? "Cleaning up…"
                        : session
                          ? "Tap to dictate"
                          : "Tap to sign in & dictate"}
                  </div>
                </div>
              </>
            ) : (
              <div className="stack" style={{ flex: 1, gap: 12 }}>
                <div className="card" style={{ padding: 12, gap: 10 }}>
                  <div>
                    <div className="card-sub" style={{ marginBottom: 6 }}>Speakers</div>
                    <div className="segmented">
                      <button
                        type="button"
                        className={`seg-btn ${fileSpeakers === "multi" ? "active" : ""}`}
                        onClick={() => {
                          setFileSpeakers("multi");
                          try { localStorage.setItem(FILE_SPEAKERS_KEY, "multi"); } catch {}
                        }}
                      >
                        Multiple speakers
                      </button>
                      <button
                        type="button"
                        className={`seg-btn ${fileSpeakers === "single" ? "active" : ""}`}
                        onClick={() => {
                          setFileSpeakers("single");
                          try { localStorage.setItem(FILE_SPEAKERS_KEY, "single"); } catch {}
                        }}
                      >
                        1 speaker
                      </button>
                    </div>
                  </div>
                  <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 10 }}>
                    <div>
                      <div className="card-sub" style={{ marginBottom: 6 }}>Cleanup</div>
                      <div className="segmented">
                        <button
                          type="button"
                          className={`seg-btn ${fileCleanup === "clean" ? "active" : ""}`}
                          onClick={() => {
                            setFileCleanup("clean");
                            try { localStorage.setItem(FILE_CLEANUP_KEY, "clean"); } catch {}
                          }}
                        >
                          Clean
                        </button>
                        <button
                          type="button"
                          className={`seg-btn ${fileCleanup === "verbatim" ? "active" : ""}`}
                          onClick={() => {
                            setFileCleanup("verbatim");
                            try { localStorage.setItem(FILE_CLEANUP_KEY, "verbatim"); } catch {}
                          }}
                        >
                          Exact
                        </button>
                      </div>
                    </div>
                    <div style={{ opacity: fileSpeakers === "single" ? 0.45 : 1, transition: "opacity 140ms ease" }}>
                      <div className="card-sub" style={{ marginBottom: 6 }}>Timestamps</div>
                      <div className="segmented">
                        <button
                          type="button"
                          className={`seg-btn ${!fileTimestamps ? "active" : ""}`}
                          disabled={fileSpeakers === "single"}
                          onClick={() => {
                            setFileTimestamps(false);
                            try { localStorage.setItem(FILE_TIMESTAMPS_KEY, "false"); } catch {}
                          }}
                        >
                          Off
                        </button>
                        <button
                          type="button"
                          className={`seg-btn ${fileTimestamps ? "active" : ""}`}
                          disabled={fileSpeakers === "single"}
                          onClick={() => {
                            setFileTimestamps(true);
                            try { localStorage.setItem(FILE_TIMESTAMPS_KEY, "true"); } catch {}
                          }}
                        >
                          On
                        </button>
                      </div>
                    </div>
                  </div>
                </div>

                <input
                  ref={fileInputRef}
                  type="file"
                  accept="audio/*,.mp3,.wav,.m4a,.ogg,.webm,.flac"
                  style={{ display: "none" }}
                  onChange={(e) => {
                    const f = e.target.files?.[0] || null;
                    setSelectedFile(f);
                    setFileError("");
                    setFileStatus("idle");
                  }}
                />
                <button
                  type="button"
                  className="card"
                  style={{
                    alignItems: "center",
                    justifyContent: "center",
                    textAlign: "center",
                    padding: "28px 18px",
                    gap: 10,
                    cursor: "pointer",
                    borderStyle: "dashed",
                    borderColor: "var(--border-strong)",
                  }}
                  onClick={() => fileInputRef.current?.click()}
                >
                  <div className="feature-icon" style={{ width: 42, height: 42, borderRadius: 12 }}>
                    <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" strokeLinejoin="round">
                      <path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4" />
                      <polyline points="17 8 12 3 7 8" />
                      <line x1="12" y1="3" x2="12" y2="15" />
                    </svg>
                  </div>
                  <div className="card-title">
                    {selectedFile ? selectedFile.name : "Choose an audio file"}
                  </div>
                  <div className="card-sub">
                    {selectedFile
                      ? `${(selectedFile.size / (1024 * 1024)).toFixed(2)} MB · Tap to change`
                      : "MP3, WAV, M4A, OGG, WebM or FLAC (up to 25 MB)"}
                  </div>
                </button>

                {!isProOrOwner(displaySession) && (
                  <div className="card" style={{ padding: 12, gap: 4 }}>
                    <div className="card-title" style={{ fontSize: 12.5 }}>Verbatim Pro feature</div>
                    <div className="card-sub">
                      Upgrade to Pro to transcribe voice notes, meetings, and uploaded audio files.
                    </div>
                  </div>
                )}

                {fileError && <div className="error-banner">{fileError}</div>}

                <button
                  type="button"
                  className="btn primary"
                  disabled={!selectedFile || fileStatus === "processing"}
                  onClick={transcribeSelectedFile}
                >
                  {fileStatus === "processing" ? "Transcribing & verifying…" : "Transcribe file"}
                </button>

                {fileResult && (
                  <div className="result-card" style={{ minHeight: 120 }}>
                    <div className="result-text">{fileResult.text}</div>
                    {fileResult.verifiedTerms.length > 0 && (
                      <div className="pills-row">
                        {fileResult.verifiedTerms.map((term) => (
                          <span key={term} className="verified-pill">
                            <CheckIcon size={11} />
                            {term}
                          </span>
                        ))}
                      </div>
                    )}
                    <div className="meta-row">
                      <span>{fileResult.words} words</span>
                      <button
                        type="button"
                        className="btn small primary"
                        onClick={() => copyText(fileResult.text, fileResult.id)}
                      >
                        {copiedId === fileResult.id ? "Copied" : "Copy text"}
                      </button>
                    </div>
                  </div>
                )}
              </div>
            )}
          </div>
        )}

        {tab === "history" && (() => {
          const filteredHistory = history.filter((item) => {
            if (historySourceFilter === "dictation") {
              return item.source !== "file" && !item.translatedTo && !item.rewriteInstruction;
            }
            if (historySourceFilter === "translated") return Boolean(item.translatedTo);
            if (historySourceFilter === "rewrite") return Boolean(item.rewriteInstruction);
            if (historySourceFilter === "file") return item.source === "file";
            return true;
          });
          return (
          <div key="tab-history" className="tab-panel stack">
            <div className="row-between">
              <div className="card-title">History ({filteredHistory.length})</div>
            </div>

            <div className="filter-scroll" role="tablist" aria-label="Filter history">
              {(
                [
                  ["all", "All"],
                  ["dictation", "Dictation"],
                  ["translated", "Translated"],
                  ["rewrite", "Rewritten"],
                  ["file", "Files"],
                ] as const
              ).map(([id, label]) => (
                <button
                  key={id}
                  type="button"
                  className={`filter-chip${historySourceFilter === id ? " active" : ""}`}
                  onClick={() => setHistorySourceFilter(id)}
                >
                  {label}
                </button>
              ))}
            </div>

            {audioError && <div className="error-banner">{audioError}</div>}

            {filteredHistory.length === 0 ? (
              <div className="card">
                <div className="card-sub">
                  {history.length === 0
                    ? "Your cleaned dictations and verified product pills will show up here."
                    : "No items match this filter yet."}
                </div>
              </div>
            ) : (
              filteredHistory.map((item) => (
                <div key={item.id} className="card">
                  {(item.source === "file" || item.translatedTo || item.rewriteInstruction) && (
                    <div className="mode-pill-row">
                      {item.source === "file" && (
                        <span className="mode-pill">
                          {item.fileName ? `File · ${item.fileName}` : "File"}
                        </span>
                      )}
                      {item.translatedTo && (
                        <span className="mode-pill translate">
                          English → {item.translatedTo}
                        </span>
                      )}
                      {item.rewriteInstruction && (
                        <>
                          <span className="mode-pill rewrite">Rewrite</span>
                          <span className="rewrite-instruction-muted">
                            “{item.rewriteInstruction}”
                          </span>
                        </>
                      )}
                    </div>
                  )}
                  <div className="result-text" style={{ fontSize: 14, whiteSpace: "pre-wrap" }}>
                    {item.text}
                  </div>
                  {(item.translatedTo || item.rewriteInstruction) && item.rawText && (
                    <div className="history-original-line">
                      <strong>Original:</strong> {item.rawText}
                    </div>
                  )}
                  {item.verifiedTerms.length > 0 && (
                    <div className="pills-row">
                      {item.verifiedTerms.map((term) => (
                        <span key={term} className="verified-pill">
                          <CheckIcon size={11} />
                          {term}
                        </span>
                      ))}
                    </div>
                  )}
                  <div className="meta-row">
                    <span>
                      {item.deviceName ? `${item.deviceName} · ` : ""}
                      {formatRelative(item.createdAt)} · {item.words}w{item.wpm > 0 && item.durationSec > 1 ? ` · ${item.wpm} WPM` : ""}
                    </span>
                    <div className="item-actions">
                      {hasPlayableAudio(item) && (
                        <button
                          type="button"
                          className="icon-btn"
                          aria-label={playingId === item.id ? "Stop audio" : "Play audio"}
                          onClick={() => togglePlayAudio(item)}
                          disabled={loadingAudioId === item.id}
                          style={
                            playingId === item.id
                              ? {
                                  background: "var(--accent)",
                                  color: "var(--accent-fg)",
                                  borderColor: "var(--accent)",
                                }
                              : undefined
                          }
                        >
                          {loadingAudioId === item.id ? (
                            <span style={{ fontSize: 11 }}>…</span>
                          ) : playingId === item.id ? (
                            <StopIcon size={11} />
                          ) : (
                            <PlayIcon size={12} />
                          )}
                        </button>
                      )}
                      <button
                        type="button"
                        className="btn small"
                        onClick={() => copyText(item.text, item.id)}
                      >
                        {copiedId === item.id ? "Copied" : "Copy"}
                      </button>
                      <button
                        type="button"
                        className="icon-btn"
                        aria-label="Delete"
                        onClick={() => {
                          if (playingId === item.id) stopPlayback();
                          const oldUrl = localAudioUrlsRef.current.get(item.id);
                          if (oldUrl) {
                            URL.revokeObjectURL(oldUrl);
                            localAudioUrlsRef.current.delete(item.id);
                          }
                          setHistory((prev) => prev.filter((x) => x.id !== item.id));
                          if (isProOrOwner(session)) {
                            deleteCloudHistory(item.id).catch(() => {});
                            if (item.hasAudio) deleteCloudAudio(item.id).catch(() => {});
                          }
                        }}
                      >
                        ✕
                      </button>
                    </div>
                  </div>
                </div>
              ))
            )}
          </div>
          );
        })()}

        {tab === "account" && accountView === "dictionary" && (
          <div key="tab-account-dict" className="tab-panel submenu-panel stack">
            <div className="submenu-header">
              <button
                type="button"
                className="submenu-back-btn"
                onClick={() => setAccountView("main")}
              >
                <svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                  <path d="m15 18-6-6 6-6" />
                </svg>
                <span>Account</span>
              </button>
              <div className="submenu-title">Dictionary</div>
              <div />
            </div>
            <div className="segmented">
              <button
                type="button"
                className={`seg-btn ${dictSubTab === "auto" ? "active" : ""}`}
                onClick={() => setDictSubTab("auto")}
              >
                Auto ({autoTerms.length})
              </button>
              <button
                type="button"
                className={`seg-btn ${dictSubTab === "manual" ? "active" : ""}`}
                onClick={() => setDictSubTab("manual")}
              >
                Manual ({manualTerms.length})
              </button>
            </div>

            {dictSubTab === "auto" ? (
              autoTerms.length === 0 ? (
                <div className="card">
                  <div className="card-sub">
                    Web-verified brand and product names learned during dictation appear here automatically.
                  </div>
                </div>
              ) : (
                autoTerms.map((entry) => (
                  <div key={entry.term} className="list-item">
                    <div>
                      <div className="card-title">{entry.term}</div>
                      <div className="card-sub">
                        {entry.raw && entry.raw.toLowerCase() !== entry.term.toLowerCase()
                          ? `Corrected from “${entry.raw}”`
                          : "Verified via search"}
                      </div>
                    </div>
                    <button
                      type="button"
                      className="icon-btn"
                      onClick={() => {
                        setAutoTerms((prev) => prev.filter((x) => x.term !== entry.term));
                        if (isProOrOwner(session)) {
                          deleteCloudDictionary("auto", entry.term).catch(() => {});
                        }
                      }}
                    >
                      ✕
                    </button>
                  </div>
                ))
              )
            ) : (
              <div className="stack">
                <form className="card" onSubmit={addManualTerm}>
                  <div className="card-title">Add custom term</div>
                  <input
                    className="input"
                    placeholder="Official spelling (e.g. Verbatim)"
                    value={newTerm}
                    onChange={(e) => setNewTerm(e.target.value)}
                  />
                  <input
                    className="input"
                    placeholder="Sounds like (optional, comma-separated)"
                    value={newHint}
                    onChange={(e) => setNewHint(e.target.value)}
                  />
                  <button type="submit" className="btn primary">
                    Add term
                  </button>
                </form>

                {manualTerms.length === 0 ? (
                  <div className="card">
                    <div className="card-sub">
                      Add names, acronyms, or private jargon to guide dictation on this phone.
                    </div>
                  </div>
                ) : (
                  manualTerms.map((entry) => (
                    <div key={entry.term} className="list-item">
                      <div>
                        <div className="card-title">{entry.term}</div>
                        {entry.hint && <div className="card-sub">Sounds like: {entry.hint}</div>}
                      </div>
                      <button
                        type="button"
                        className="icon-btn"
                        onClick={() => {
                          setManualTerms((prev) => prev.filter((x) => x.term !== entry.term));
                          if (isProOrOwner(session)) {
                            deleteCloudDictionary("manual", entry.term).catch(() => {});
                          }
                        }}
                      >
                        ✕
                      </button>
                    </div>
                  ))
                )}
              </div>
            )}
          </div>
        )}

        {tab === "account" && accountView === "main" && (
          <div key="tab-account-main" className="tab-panel stack">
            {authError && <div className="error-banner">{authError}</div>}
            {authNotice && <div className="notice-banner">{authNotice}</div>}

            {authLoading ? (
              <div className="card">
                <div className="card-sub">Checking account…</div>
              </div>
            ) : session ? (
              <>
                <div className="card">
                  <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                    <div className="avatar-circle">{userInitial}</div>
                    <div style={{ minWidth: 0 }}>
                      <div className="card-title">
                        {session.user.display_name || session.user.name || session.user.email}
                      </div>
                      <div className="card-sub">{session.user.email}</div>
                    </div>
                  </div>
                  <div className="row-between" style={{ marginTop: 4, paddingTop: 10, borderTop: "1px solid var(--border)" }}>
                    <div>
                      <div className="card-title" style={{ fontSize: 12.5 }}>Account sync</div>
                      <div className="card-sub">
                        {isProOrOwner(displaySession)
                          ? syncStatus === "syncing"
                            ? "Syncing History & Dictionary…"
                            : syncStatus === "error"
                              ? "Could not reach sync server"
                              : "History & Dictionary synced"
                          : "Upgrade to Pro for cross-device sync"}
                      </div>
                    </div>
                  </div>
                </div>

                {(() => {
                  const used = displaySession?.usage?.cloud_words ?? 0;
                  const limit = displaySession?.usage?.word_limit ?? null;
                  const pct = limit ? Math.min(100, Math.round((used / limit) * 100)) : 100;
                  const planStr = (displaySession?.user.plan || "free").toLowerCase();
                  const isOwnerTier = planStr === "owner";
                  const isProTier = planStr === "pro" || Boolean(displaySession?.user.trial_active);
                  const isTrial = Boolean(displaySession?.user.trial_active);
                  const isClickable = !isOwnerTier && (planStr === "free" || isTrial);
                  const tierClass = isOwnerTier ? "plan-owner" : isProTier ? "plan-pro" : "";
                  const fillClass = limit
                    ? pct >= 100
                      ? "danger"
                      : pct >= 85
                        ? "warn"
                        : ""
                    : "";
                  const planCaption = isOwnerTier
                    ? "Owner · Full access"
                    : isTrial
                      ? "Pro Trial"
                      : isProTier
                        ? "Pro"
                        : "Free · Resets Mon UTC";
                  const inner = (
                    <>
                      <div className="row-between" style={{ fontSize: 12.5 }}>
                        <span style={{ fontWeight: 700 }}>Word limit</span>
                        <span style={{ fontWeight: 700 }}>
                          {limit ? `${pct}%` : "∞ Unlimited"}
                        </span>
                      </div>
                      <div className="ios-usage-track">
                        <div className={`ios-usage-fill ${fillClass}`} style={{ width: `${pct}%` }} />
                      </div>
                      <div className="row-between" style={{ fontSize: 12, opacity: 0.85 }}>
                        <span>
                          {limit
                            ? `${used.toLocaleString()} / ${limit.toLocaleString()} words`
                            : `${used.toLocaleString()} words`}
                        </span>
                        <span style={{ fontWeight: isClickable ? 700 : 600 }}>
                          {isClickable ? "Upgrade →" : badge.text}
                        </span>
                      </div>
                      <div style={{ fontSize: 11.5, opacity: 0.65 }}>{planCaption}</div>
                    </>
                  );
                  const handleShimmerMove = (e: React.TouchEvent<HTMLElement>) => {
                    const t = e.touches[0];
                    if (!t) return;
                    const rect = e.currentTarget.getBoundingClientRect();
                    e.currentTarget.style.setProperty("--mx", `${t.clientX - rect.left}px`);
                    e.currentTarget.style.setProperty("--my", `${t.clientY - rect.top}px`);
                    e.currentTarget.classList.add("shimmer-active");
                  };
                  const handleShimmerEnd = (e: React.TouchEvent<HTMLElement>) => {
                    e.currentTarget.classList.remove("shimmer-active");
                  };
                  return isClickable ? (
                    <button
                      type="button"
                      className={`ios-usage-card ${tierClass} clickable`}
                      onTouchStart={handleShimmerMove}
                      onTouchMove={handleShimmerMove}
                      onTouchEnd={handleShimmerEnd}
                      onTouchCancel={handleShimmerEnd}
                      onClick={() => openUrl("https://tryverbatim.app/upgrade.html").catch(() => {})}
                    >
                      {inner}
                    </button>
                  ) : (
                    <div
                      className={`ios-usage-card ${tierClass}`}
                      onTouchStart={handleShimmerMove}
                      onTouchMove={handleShimmerMove}
                      onTouchEnd={handleShimmerEnd}
                      onTouchCancel={handleShimmerEnd}
                    >
                      {inner}
                    </div>
                  );
                })()}
              </>
            ) : (
              <div className="card" style={{ alignItems: "center", textAlign: "center", padding: 22 }}>
                <div className="onboarding-badge" style={{ width: 52, height: 52, borderRadius: 16 }}>
                  <BrandLogo size={24} />
                </div>
                <div className="card-title" style={{ fontSize: 16 }}>
                  Sign in to Verbatim
                </div>
                <div className="card-sub" style={{ maxWidth: 260 }}>
                  Opens Verbatim securely in your browser for Google Sign-In, email, and saved passwords.
                </div>
                <div className="stack" style={{ width: "100%", marginTop: 6 }}>
                  <button
                    type="button"
                    className="btn primary"
                    disabled={browserAuthWaiting}
                    onClick={() => openBrowserAuth("signup")}
                  >
                    Create account
                  </button>
                  <button
                    type="button"
                    className="btn"
                    disabled={browserAuthWaiting}
                    onClick={() => openBrowserAuth("login")}
                  >
                    Sign in
                  </button>
                </div>
              </div>
            )}

            <button
              type="button"
              className="card"
              style={{
                flexDirection: "row",
                alignItems: "center",
                justifyContent: "space-between",
                gap: 12,
                cursor: "pointer",
                textAlign: "left",
              }}
              onClick={() => setAccountView("dictionary")}
            >
              <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                <div className="feature-icon" aria-hidden="true">
                  <svg
                    width="17"
                    height="17"
                    viewBox="0 0 24 24"
                    fill="none"
                    stroke="currentColor"
                    strokeWidth="1.9"
                    strokeLinecap="round"
                    strokeLinejoin="round"
                  >
                    <path d="M4 19.5A2.5 2.5 0 0 1 6.5 17H20" />
                    <path d="M6.5 2H20v20H6.5A2.5 2.5 0 0 1 4 19.5v-15A2.5 2.5 0 0 1 6.5 2z" />
                  </svg>
                </div>
                <div>
                  <div className="card-title">Dictionary</div>
                  <div className="card-sub">
                    {autoTerms.length} auto · {manualTerms.length} manual terms
                  </div>
                </div>
              </div>
              <svg
                width="16"
                height="16"
                viewBox="0 0 24 24"
                fill="none"
                stroke="currentColor"
                strokeWidth="2"
                strokeLinecap="round"
                strokeLinejoin="round"
                aria-hidden="true"
                style={{ color: "var(--text-muted)", flexShrink: 0 }}
              >
                <path d="m9 18 6-6-6-6" />
              </svg>
            </button>

            <button
              type="button"
              className="card"
              style={{
                flexDirection: "row",
                alignItems: "center",
                justifyContent: "space-between",
                gap: 12,
                cursor: "pointer",
                textAlign: "left",
              }}
              onClick={() => setAccountView("settings")}
            >
              <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                <div className="feature-icon" aria-hidden="true">
                  <svg
                    width="17"
                    height="17"
                    viewBox="0 0 24 24"
                    fill="none"
                    stroke="currentColor"
                    strokeWidth="1.9"
                    strokeLinecap="round"
                    strokeLinejoin="round"
                  >
                    <circle cx="12" cy="12" r="3" />
                    <path d="M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 1 1-2.83 2.83l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 1 1-4 0v-.09A1.65 1.65 0 0 0 9 19.4a1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 1 1-2.83-2.83l.06-.06a1.65 1.65 0 0 0 .33-1.82 1.65 1.65 0 0 0-1.51-1H3a2 2 0 1 1 0-4h.09A1.65 1.65 0 0 0 4.6 9a1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 1 1 2.83-2.83l.06.06a1.65 1.65 0 0 0 1.82.33H9a1.65 1.65 0 0 0 1-1.51V3a2 2 0 1 1 4 0v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 1 1 2.83 2.83l-.06.06a1.65 1.65 0 0 0-.33 1.82V9c.26.604.852.997 1.51 1H21a2 2 0 1 1 0 4h-.09a1.65 1.65 0 0 0-1.51 1Z" />
                  </svg>
                </div>
                <div>
                  <div className="card-title">Settings</div>
                  <div className="card-sub">
                    {isIOSDevice
                      ? "Appearance, device name, keyboard and sounds"
                      : "Appearance, device name, keyboard, and updates"}
                  </div>
                </div>
              </div>
              <svg
                width="16"
                height="16"
                viewBox="0 0 24 24"
                fill="none"
                stroke="currentColor"
                strokeWidth="2"
                strokeLinecap="round"
                strokeLinejoin="round"
                aria-hidden="true"
                style={{ color: "var(--text-muted)", flexShrink: 0 }}
              >
                <path d="m9 18 6-6-6-6" />
              </svg>
            </button>

            {isOwnerAccount && (
              <button
                type="button"
                className="card"
                style={{
                  flexDirection: "row",
                  alignItems: "center",
                  justifyContent: "space-between",
                  gap: 12,
                  cursor: "pointer",
                  textAlign: "left",
                }}
                onClick={() => setAccountView("testing")}
              >
                <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                  <div className="feature-icon" aria-hidden="true">
                    <svg
                      width="17"
                      height="17"
                      viewBox="0 0 24 24"
                      fill="none"
                      stroke="currentColor"
                      strokeWidth="1.9"
                      strokeLinecap="round"
                      strokeLinejoin="round"
                    >
                      <path d="M9 3h6" />
                      <path d="M10 3v6.2L4.6 18.6A2 2 0 0 0 6.3 21h11.4a2 2 0 0 0 1.7-2.4L14 9.2V3" />
                      <path d="M8.5 14h7" />
                    </svg>
                  </div>
                  <div>
                    <div className="card-title">Testing</div>
                    <div className="card-sub">Welcome tour and account tier preview</div>
                  </div>
                </div>
                <svg
                  width="16"
                  height="16"
                  viewBox="0 0 24 24"
                  fill="none"
                  stroke="currentColor"
                  strokeWidth="2"
                  strokeLinecap="round"
                  strokeLinejoin="round"
                  aria-hidden="true"
                  style={{ color: "var(--text-muted)", flexShrink: 0 }}
                >
                  <path d="m9 18 6-6-6-6" />
                </svg>
              </button>
            )}

            {session && (
              <button
                type="button"
                className="btn danger"
                style={{ marginTop: 4 }}
                onClick={async () => {
                  await logoutSession();
                  stopPlayback();
                  setSession(null);
                  setHistory([]);
                  setDailyStats([]);
                  setDeviceStats([]);
                  setManualTerms([]);
                  setAutoTerms([]);
                  setLastResult(null);
                  setFileResult(null);
                  setSelectedDay(null);
                  setSyncStatus("idle");
                  setAudioRetentionDays(0);
                  try {
                    localStorage.removeItem(HISTORY_KEY);
                    localStorage.removeItem(DAILY_STATS_KEY);
                    localStorage.removeItem(DEVICE_STATS_KEY);
                    localStorage.removeItem(MANUAL_TERMS_KEY);
                    localStorage.removeItem(AUTO_TERMS_KEY);
                  } catch {}
                }}
              >
                Sign out
              </button>
            )}
          </div>
        )}

        {tab === "account" && accountView === "settings" && (
          <div key="tab-account-settings" className="tab-panel submenu-panel stack">
            <div className="submenu-header">
              <button
                type="button"
                className="submenu-back-btn"
                onClick={() => setAccountView("main")}
              >
                <svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                  <path d="m15 18-6-6 6-6" />
                </svg>
                <span>Account</span>
              </button>
              <div className="submenu-title">Settings</div>
              <div />
            </div>

            <div className="card">
              <div className="card-title">General</div>
              <div className="card-sub">Appearance</div>
              <div className="segmented three">
                {(["system", "light", "dark"] as ThemePref[]).map((opt) => (
                  <button
                    key={opt}
                    type="button"
                    className={`seg-btn ${themePref === opt ? "active" : ""}`}
                    onClick={() => setThemePref(opt)}
                  >
                    {opt === "system" ? "System" : opt === "light" ? "Light" : "Dark"}
                  </button>
                ))}
              </div>
              <div className="card-sub" style={{ marginTop: 6 }}>This device name</div>
              <input
                className="input"
                style={{ height: 42, fontSize: 13.5 }}
                value={deviceLabel}
                onChange={(e) => setDeviceLabel(e.target.value)}
                onBlur={() => {
                  const trimmed = deviceLabel.trim();
                  if (trimmed && session?.user) {
                    renameCloudDevice(trimmed).catch(() => {});
                  }
                }}
                placeholder={isIOSDevice ? "e.g. iPhone 15 Pro" : "e.g. Redmi Note 12 Pro 5G"}
              />
              <div className="card-sub" style={{ marginTop: 8 }}>Language &amp; spelling</div>
              <div className="segmented three">
                {(["auto", "UK", "US"] as const).map((opt) => (
                  <button
                    key={opt}
                    type="button"
                    className={`seg-btn ${userRegionPref === opt ? "active" : ""}`}
                    onClick={() => {
                      setUserRegionPref(opt);
                      try {
                        if (opt === "auto") localStorage.removeItem(USER_REGION_KEY);
                        else localStorage.setItem(USER_REGION_KEY, opt);
                      } catch {}
                    }}
                  >
                    {opt === "auto" ? "Auto" : opt}
                  </button>
                ))}
              </div>
              <div className="card-sub" style={{ marginTop: 8 }}>Tailor to active app</div>
              <div className="segmented">
                {([true, false] as const).map((opt) => (
                  <button
                    key={String(opt)}
                    type="button"
                    className={`seg-btn ${appAwareEnabled === opt ? "active" : ""}`}
                    onClick={() => {
                      setAppAwareEnabled(opt);
                      try { localStorage.setItem(APP_AWARE_KEY, String(opt)); } catch {}
                      if (session?.user) {
                        updateCloudSettings({ app_aware_enabled: opt }).catch(() => {});
                      }
                    }}
                  >
                    {opt ? "On" : "Off"}
                  </button>
                ))}
              </div>
              <div className="card-sub" style={{ fontSize: 11.5, marginTop: 2 }}>
                Matches tone to chat, email, docs or code apps (synced across devices).
              </div>
              <div className="card-sub" style={{ marginTop: 8 }}>Product names</div>
              <div className="segmented">
                {(["spoken", "official"] as const).map((opt) => (
                  <button
                    key={opt}
                    type="button"
                    className={`seg-btn ${productNameStyle === opt ? "active" : ""}`}
                    onClick={() => {
                      setProductNameStyle(opt);
                      try { localStorage.setItem(PRODUCT_NAME_STYLE_KEY, opt); } catch {}
                      if (session?.user) {
                        updateCloudSettings({ product_name_style: opt }).catch(() => {});
                      }
                    }}
                  >
                    {opt === "spoken" ? "Match what I say" : "Full official"}
                  </button>
                ))}
              </div>
              <div className="card-sub" style={{ fontSize: 11.5, marginTop: 2 }}>
                Synced across devices. Applies to both Voice Capture and Verbatim Keyboard.
              </div>
              <div className="card-sub" style={{ marginTop: 8 }}>Trailing space</div>
              <div className="segmented">
                {([false, true] as const).map((opt) => (
                  <button
                    key={String(opt)}
                    type="button"
                    className={`seg-btn ${trailingSpaceEnabled === opt ? "active" : ""}`}
                    onClick={() => {
                      setTrailingSpaceEnabled(opt);
                      try { localStorage.setItem(TRAILING_SPACE_KEY, String(opt)); } catch {}
                      syncKeyboardTrailingSpace(opt);
                      if (session?.user) {
                        updateCloudSettings({ trailing_space_enabled: opt }).catch(() => {});
                      }
                    }}
                  >
                    {opt ? "On" : "Off"}
                  </button>
                ))}
              </div>
              <div className="card-sub" style={{ fontSize: 11.5, marginTop: 2 }}>
                Add a space after each dictated sentence so you can keep talking right away (synced across devices).
              </div>
            </div>

            <div className="card">
              <div className="card-title">Translate &amp; Rewrite</div>
              <div className="card-sub">Translate mode</div>
              <div className="segmented">
                {([false, true] as const).map((opt) => (
                  <button
                    key={String(opt)}
                    type="button"
                    className={`seg-btn ${translateEnabled === opt ? "active" : ""}`}
                    onClick={() => {
                      setTranslateEnabled(opt);
                      try { localStorage.setItem(TRANSLATE_ENABLED_KEY, opt ? "1" : "0"); } catch {}
                    }}
                  >
                    {opt ? "On" : "Off"}
                  </button>
                ))}
              </div>
              {translateEnabled && (
                <div style={{ marginTop: 8 }}>
                  <div className="card-sub" style={{ marginBottom: 6 }}>Target language</div>
                  <select
                    className="input"
                    style={{ height: 42, fontSize: 13.5 }}
                    value={translateLanguage}
                    onChange={(e) => {
                      setTranslateLanguage(e.target.value);
                      try { localStorage.setItem(TRANSLATE_LANGUAGE_KEY, e.target.value); } catch {}
                      syncKeyboardPrefs(manualTerms, document.documentElement.getAttribute("data-theme") === "dark", deviceLabel);
                    }}
                  >
                    {TRANSLATE_LANGUAGES.map((lang) => (
                      <option key={lang} value={lang}>{lang}</option>
                    ))}
                  </select>
                </div>
              )}
              <div className="card-sub" style={{ marginTop: 8 }}>Rewrite mode</div>
              <div className="segmented">
                {([false, true] as const).map((opt) => (
                  <button
                    key={String(opt)}
                    type="button"
                    className={`seg-btn ${rewriteEnabled === opt ? "active" : ""}`}
                    onClick={() => {
                      setRewriteEnabled(opt);
                      try { localStorage.setItem(REWRITE_ENABLED_KEY, opt ? "1" : "0"); } catch {}
                    }}
                  >
                    {opt ? "On" : "Off"}
                  </button>
                ))}
              </div>
              <div className="card-sub" style={{ fontSize: 11.5, marginTop: 2 }}>
                Tags translated and rewritten entries in History automatically.
              </div>
            </div>

            <div className="card">
              <div className="card-title">Audio</div>
              <div className="card-sub">Sound effects</div>
              <div className="segmented">
                {([true, false] as const).map((opt) => (
                  <button
                    key={String(opt)}
                    type="button"
                    className={`seg-btn ${soundsEnabled === opt ? "active" : ""}`}
                    onClick={() => {
                      setSoundsEnabled(opt);
                      if (!opt) setSoundMenuOpen(false);
                      syncSoundSettings(opt, soundTheme, isProOrOwner(displaySession));
                    }}
                  >
                    {opt ? "On" : "Off"}
                  </button>
                ))}
              </div>
              <div className="card-sub" style={{ fontSize: 11.5, marginTop: 2 }}>
                {isIOSDevice
                  ? "Subtle chimes for start, stop, done and cancel."
                  : "Subtle chimes for start, stop, done, and cancel. Plays only when your phone isn\u2019t on silent or vibrate."}
              </div>

              <div className={`sound-theme-picker${soundsEnabled ? "" : " disabled"}`} aria-disabled={!soundsEnabled} style={{ marginTop: 8 }}>
                <div className="card-sub">Sound theme</div>
                {(() => {
                  const isPro = isProOrOwner(displaySession);
                  const activeThemeId = isPro
                    ? soundTheme
                    : SOUND_THEMES.find((t) => t.id === soundTheme && !t.proOnly)?.id ??
                      DEFAULT_SOUND_THEME;
                  const activeMeta =
                    SOUND_THEMES.find((t) => t.id === activeThemeId) ?? SOUND_THEMES[0];
                  return (
                    <>
                      <button
                        type="button"
                        className="sound-theme-trigger"
                        disabled={!soundsEnabled}
                        aria-expanded={soundsEnabled && soundMenuOpen}
                        onClick={() => {
                          if (!soundsEnabled) return;
                          setSoundMenuOpen((prev) => !prev);
                        }}
                      >
                        <span>{activeMeta.label}</span>
                        <svg
                          width="14"
                          height="14"
                          viewBox="0 0 12 12"
                          fill="none"
                          aria-hidden="true"
                          style={{
                            transform: soundsEnabled && soundMenuOpen ? "rotate(180deg)" : "none",
                            transition: "transform 140ms ease",
                            opacity: 0.7,
                          }}
                        >
                          <path
                            d="M2.5 4.5L6 8L9.5 4.5"
                            stroke="currentColor"
                            strokeWidth="1.6"
                            strokeLinecap="round"
                            strokeLinejoin="round"
                          />
                        </svg>
                      </button>
                      {!isPro && (
                        <div className="card-sub" style={{ fontSize: 11.5 }}>
                          {previewedProTheme
                            ? `Previewing ${SOUND_THEMES.find((t) => t.id === previewedProTheme)?.label}: Velvet Low stays active on Free`
                            : "Velvet Low is included free. Pro unlocks 5 additional themes."}
                        </div>
                      )}
                      {soundsEnabled && soundMenuOpen && (
                        <div className="sound-theme-menu" role="listbox">
                          {SOUND_THEMES.map((t) => {
                            const selected = t.id === activeThemeId;
                            return (
                              <div
                                key={t.id}
                                role="option"
                                aria-selected={selected}
                                className={`sound-theme-option${selected ? " selected" : ""}`}
                                onClick={() => {
                                  if (t.proOnly && !isPro) {
                                    setPreviewedProTheme(t.id);
                                    playSoundThemePreview(t.id, "flow");
                                    return;
                                  }
                                  setPreviewedProTheme(null);
                                  setSoundTheme(t.id);
                                  syncSoundSettings(soundsEnabled, t.id, isPro);
                                  setSoundMenuOpen(false);
                                  playSoundThemePreview(t.id, "start");
                                }}
                              >
                                <div className="sound-theme-option-left">
                                  <div className="sound-theme-option-label">
                                    <span>{t.label}</span>
                                    {!isPro && t.proOnly && (
                                      <span
                                        className="plan-badge pro"
                                        style={{ padding: "1px 6px", fontSize: 9.5 }}
                                      >
                                        Pro
                                      </span>
                                    )}
                                  </div>
                                  <div className="sound-theme-option-desc">{t.description}</div>
                                </div>
                                <div className="sound-theme-option-right">
                                  {selected && <CheckIcon size={13} />}
                                  <button
                                    type="button"
                                    className="sound-preview-btn"
                                    aria-label={`Preview ${t.label}`}
                                    onClick={(e) => {
                                      e.stopPropagation();
                                      if (t.proOnly && !isPro) {
                                        setPreviewedProTheme(t.id);
                                      }
                                      playSoundThemePreview(t.id, "flow");
                                    }}
                                  >
                                    <svg
                                      width="15"
                                      height="15"
                                      viewBox="0 0 14 14"
                                      fill="currentColor"
                                      aria-hidden="true"
                                    >
                                      <path d="M4.2 3.1L11.0 7L4.2 10.9Z" />
                                    </svg>
                                  </button>
                                </div>
                              </div>
                            );
                          })}
                        </div>
                      )}
                    </>
                  );
                })()}
              </div>
            </div>

            <div className="card">
              <div className="card-title">Verbatim Keyboard</div>
              <div className="card-sub">
                {isIOSDevice
                  ? "Dictate directly inside Messages, Notes, Safari or any app with zero app switching and built-in ABC keys."
                  : "Dictate into WhatsApp, Gmail, or any app\u2014with a built-in ABC keyboard so you never have to switch back to Gboard."}
              </div>
              <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 8 }}>
                <button
                  type="button"
                  className={`btn small ${kbEnabled ? "done" : "primary"}`}
                  onClick={openKeyboardSettings}
                >
                  {kbEnabled ? (
                    <>
                      <CheckIcon size={13} /> 1. Enabled
                    </>
                  ) : (
                    "1. Enable"
                  )}
                </button>
                <button
                  type="button"
                  className={`btn small ${kbSelected ? "done" : kbEnabled ? "primary" : ""}`}
                  onClick={handleShowKeyboardPicker}
                >
                  {kbSelected ? (
                    <>
                      <CheckIcon size={13} /> 2. Active
                    </>
                  ) : (
                    "2. Switch"
                  )}
                </button>
              </div>
              <div style={{ height: 1, background: "var(--border)", margin: "4px 0" }} />
              <div className="card-sub">Keyboard haptics</div>
              <div className="segmented">
                {([true, false] as const).map((opt) => (
                  <button
                    key={String(opt)}
                    type="button"
                    className={`seg-btn ${kbHapticsEnabled === opt ? "active" : ""}`}
                    onClick={() => {
                      setKbHapticsEnabled(opt);
                      try { localStorage.setItem("verbatim-mobile-kb-haptics", String(opt)); } catch {}
                      syncKeyboardPrefs(manualTerms, document.documentElement.getAttribute("data-theme") === "dark", deviceLabel);
                    }}
                  >
                    {opt ? "On" : "Off"}
                  </button>
                ))}
              </div>
            </div>

            {!isIOSDevice && (
              <div className="card">
                <div className="row-between">
                  <div>
                    <div className="card-title">Updates</div>
                    <div className="card-sub">
                      {updateMessage ||
                        (availableUpdate
                          ? `v${availableUpdate.version} is ready to install`
                          : `Installed: v${appVersion.version}`)}
                    </div>
                  </div>
                  {availableUpdate ? (
                    <button
                      type="button"
                      className="btn small primary"
                      disabled={updateStatus === "downloading"}
                      onClick={installAvailableUpdate}
                    >
                      {updateStatus === "downloading" ? `${updateProgress}%` : "Install"}
                    </button>
                  ) : (
                    <button
                      type="button"
                      className="btn small"
                      disabled={updateStatus === "checking"}
                      onClick={() => runUpdateCheck(false)}
                    >
                      {updateStatus === "checking" ? "Checking…" : "Check"}
                    </button>
                  )}
                </div>
                {updateStatus === "downloading" && (
                  <div className="usage-bar">
                    <div className="usage-fill" style={{ width: `${updateProgress}%` }} />
                  </div>
                )}
              </div>
            )}
          </div>
        )}

        {tab === "account" && accountView === "testing" && isOwnerAccount && (
          <div key="tab-account-testing" className="tab-panel submenu-panel stack">
            <div className="submenu-header">
              <button
                type="button"
                className="submenu-back-btn"
                onClick={() => setAccountView("main")}
              >
                <svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
                  <path d="m15 18-6-6 6-6" />
                </svg>
                <span>Account</span>
              </button>
              <div className="submenu-title">Testing</div>
              <div />
            </div>

            <div className="card">
              <div className="row-between">
                <div>
                  <div className="card-title">Welcome tour</div>
                  <div className="card-sub">Replay the first-run setup guide.</div>
                </div>
                <button
                  type="button"
                  className="btn small"
                  onClick={() => {
                    setOnboardingStep(0);
                    setShowOnboarding(true);
                  }}
                >
                  View
                </button>
              </div>
            </div>

            <div className="card" style={{ gap: 10 }}>
              <div>
                <div className="card-title">Account tier preview</div>
                <div className="card-sub">
                  Preview how badges, usage caps, and File gating look for each plan without changing your account.
                </div>
              </div>
              <div style={{ display: "flex", flexWrap: "wrap", gap: 6 }}>
                {(
                  [
                    { id: "actual", label: "Actual" },
                    { id: "free", label: "Free" },
                    { id: "trial", label: "Pro Trial" },
                    { id: "pro", label: "Pro" },
                    { id: "owner", label: "Owner" },
                  ] as const
                ).map((opt) => (
                  <button
                    key={opt.id}
                    type="button"
                    className={`btn small ${tierPreview === opt.id ? "primary" : ""}`}
                    onClick={() => setTierPreview(opt.id)}
                  >
                    {opt.label}
                  </button>
                ))}
              </div>
            </div>

            <div className="card" style={{ gap: 12 }}>
              <div>
                <div className="card-title">Pipeline Models (A/B Test)</div>
                <div className="card-sub">
                  Choose the exact speech-to-text, cleanup and search provider used for in-app dictations and file transcriptions.
                </div>
              </div>

              <div>
                <div className="card-sub" style={{ marginBottom: 6 }}>Cloud STT Provider</div>
                <div className="segmented">
                  {(
                    [
                      { id: "deepgram", label: "Deepgram Nova-3" },
                      { id: "whisper", label: "Whisper Turbo" },
                    ] as const
                  ).map((opt) => (
                    <button
                      key={opt.id}
                      type="button"
                      className={`seg-btn ${testCloudProvider === opt.id ? "active" : ""}`}
                      onClick={() => {
                        setTestCloudProvider(opt.id);
                        try { localStorage.setItem("verbatim-test-cloud-provider", opt.id); } catch {}
                      }}
                    >
                      {opt.label}
                    </button>
                  ))}
                </div>
              </div>

              <div>
                <div className="card-sub" style={{ marginBottom: 6 }}>Cleanup Model</div>
                <select
                  className="input"
                  style={{ height: 42, fontSize: 13.5 }}
                  value={testCleanupModel}
                  onChange={(e) => {
                    setTestCleanupModel(e.target.value);
                    try { localStorage.setItem("verbatim-test-cleanup-model", e.target.value); } catch {}
                  }}
                >
                  <option value="gemini-flash-lite-latest">Gemini Flash-Lite</option>
                  <option value="openai/gpt-oss-20b">Groq GPT-OSS 20B</option>
                </select>
              </div>

              <div>
                <div className="card-sub" style={{ marginBottom: 6 }}>Search Provider</div>
                <select
                  className="input"
                  style={{ height: 42, fontSize: 13.5 }}
                  value={testSearchProvider}
                  onChange={(e) => {
                    const val = e.target.value as "auto" | "serper" | "brave" | "google";
                    setTestSearchProvider(val);
                    try { localStorage.setItem("verbatim-test-search-provider", val); } catch {}
                  }}
                >
                  <option value="auto">Auto (Serper → Google)</option>
                  <option value="serper">Serper → Google fallback</option>
                  <option value="brave">Brave → Google fallback</option>
                  <option value="google">Google Search only</option>
                </select>
              </div>

              <div>
                <div className="card-sub" style={{ marginBottom: 6 }}>AI Cleanup</div>
                <div className="segmented">
                  <button
                    type="button"
                    className={`seg-btn ${!testSkipCleanup ? "active" : ""}`}
                    onClick={() => {
                      setTestSkipCleanup(false);
                      try { localStorage.setItem("verbatim-test-skip-cleanup", "false"); } catch {}
                    }}
                  >
                    On
                  </button>
                  <button
                    type="button"
                    className={`seg-btn ${testSkipCleanup ? "active" : ""}`}
                    onClick={() => {
                      setTestSkipCleanup(true);
                      try { localStorage.setItem("verbatim-test-skip-cleanup", "true"); } catch {}
                    }}
                  >
                    Off (Raw STT)
                  </button>
                </div>
              </div>
            </div>
          </div>
        )}
      </main>

      <nav className="bottom-nav" aria-label="Primary navigation">
        <button
          type="button"
          className={`nav-item ${tab === "home" ? "active" : ""}`}
          onClick={() => setTab("home")}
        >
          <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
            <path d="M3 9l9-7 9 7v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z" />
            <polyline points="9 22 9 12 15 12 15 22" />
          </svg>
          <span>Home</span>
        </button>
        <button
          type="button"
          className={`nav-item ${tab === "capture" ? "active" : ""}`}
          onClick={() => setTab("capture")}
        >
          <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
            <path d="M12 2a3 3 0 0 0-3 3v7a3 3 0 0 0 6 0V5a3 3 0 0 0-3-3Z" />
            <path d="M19 10v2a7 7 0 0 1-14 0v-2" />
            <line x1="12" x2="12" y1="19" y2="22" />
          </svg>
          <span>Capture</span>
        </button>
        <button
          type="button"
          className={`nav-item ${tab === "history" ? "active" : ""}`}
          onClick={() => setTab("history")}
        >
          <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
            <circle cx="12" cy="12" r="9" />
            <path d="M12 7v5l3 2" />
          </svg>
          <span>History</span>
        </button>
        <button
          type="button"
          className={`nav-item ${tab === "account" ? "active" : ""}`}
          onClick={() => {
            setTab("account");
            setAccountView("main");
          }}
        >
          <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
            <path d="M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2" />
            <circle cx="12" cy="7" r="4" />
          </svg>
          <span>Account</span>
        </button>
      </nav>

      {/* Focused Welcome-back / Sign-in gate for returning users who signed out */}
      {!showOnboarding && !authLoading && !session && (
        <div className="fullscreen-sheet">
          <div className="sheet-header">
            <div className="brand">
              <BrandLogo size={17} />
              <span>Verbatim</span>
            </div>
          </div>

          <div className="sheet-body" style={{ justifyContent: "center" }}>
            <div className="onboarding-badge" style={{ width: 58, height: 58, borderRadius: 18 }}>
              <BrandLogo size={26} />
            </div>
            <h1 className="sheet-title">Welcome back</h1>
            <p className="sheet-sub">
              Sign in to access your stats, history, dictionary, and Verbatim Keyboard voice dictation.
            </p>
            {authError && <div className="error-banner">{authError}</div>}
            {authNotice && (
              <div className="notice-banner" style={{ textAlign: "center" }}>
                {authNotice}
              </div>
            )}
            <div style={{ display: "flex", flexDirection: "column", gap: 10, marginTop: 6 }}>
              <button
                type="button"
                className="btn primary"
                disabled={browserAuthWaiting}
                onClick={() => openBrowserAuth("login")}
              >
                {browserAuthWaiting ? "Waiting for browser…" : "Sign in"}
              </button>
              <button
                type="button"
                className="btn"
                disabled={browserAuthWaiting}
                onClick={() => openBrowserAuth("signup")}
              >
                Create account
              </button>
              {browserAuthWaiting && (
                <div style={{ textAlign: "center", fontSize: 13, color: "var(--text-muted)", marginTop: 2 }}>
                  <button type="button" className="text-link-btn" onClick={reopenBrowserAuth}>
                    Reopen browser
                  </button>
                  {" · "}
                  <button type="button" className="text-link-btn" onClick={cancelBrowserAuth}>
                    Cancel
                  </button>
                </div>
              )}
            </div>
          </div>
        </div>
      )}

      {/* First-run animated Onboarding */}
      {showOnboarding && (
        <div className="fullscreen-sheet">
          <div className="sheet-header">
            <div className="brand">
              <BrandLogo size={17} />
              <span>Verbatim</span>
            </div>
          </div>

          <div className="sheet-body" key={onboardingStep}>
            {onboardingStep === 0 && (
              <>
                <div className="onboarding-badge">
                  <BrandLogo size={30} />
                </div>
                <h1 className="sheet-title">Speak naturally. Type perfectly.</h1>
                <p className="sheet-sub">
                  Fast, accurate voice dictation that removes filler words, fixes grammar, and verifies exact names and terms.
                </p>
                <div className="feature-list">
                  <div className="feature-row">
                    <div className="feature-icon">
                      <CheckIcon size={16} />
                    </div>
                    <div>
                      <div className="feature-title">Web-verified spellings</div>
                      <div className="feature-desc">Never mangles brands, models, or jargon</div>
                    </div>
                  </div>
                  <div className="feature-row">
                    <div className="feature-icon">
                      <svg width="17" height="17" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
                        <path d="M12 20h9" />
                        <path d="M16.5 3.5a2.12 2.12 0 1 1 3 3L7 19l-4 1 1-4Z" />
                      </svg>
                    </div>
                    <div>
                      <div className="feature-title">Smart self-corrections</div>
                      <div className="feature-desc">Drops fillers and mid-sentence restarts</div>
                    </div>
                  </div>
                </div>
              </>
            )}

            {onboardingStep === 1 && (
              <>
                <div className="onboarding-badge">
                  <svg width="28" height="28" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9">
                    <path d="M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2" />
                    <circle cx="12" cy="7" r="4" />
                  </svg>
                </div>
                <h1 className="sheet-title">
                  {session ? "You're signed in" : "Create your account"}
                </h1>
                <p className="sheet-sub">
                  {session
                    ? `Signed in as ${session.user.email}. Ready for the next step.`
                    : "Sign in with email & password or continue with Google in your browser."}
                </p>
                {!session && (
                  <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
                    <button
                      type="button"
                      className="btn primary"
                      disabled={browserAuthWaiting}
                      onClick={() => openBrowserAuth("signup")}
                    >
                      {browserAuthWaiting ? "Waiting for browser…" : "Create account"}
                    </button>
                    <div style={{ textAlign: "center", fontSize: 13, color: "var(--text-muted)" }}>
                      {browserAuthWaiting ? (
                        <>
                          <button type="button" className="text-link-btn" onClick={reopenBrowserAuth}>
                            Reopen browser
                          </button>
                          {" · "}
                          <button type="button" className="text-link-btn" onClick={cancelBrowserAuth}>
                            Cancel
                          </button>
                        </>
                      ) : (
                        <>
                          Already have an account?{" "}
                          <button
                            type="button"
                            className="text-link-btn"
                            onClick={() => openBrowserAuth("login")}
                          >
                            Sign in
                          </button>
                        </>
                      )}
                    </div>
                  </div>
                )}
                {authError && <div className="error-banner">{authError}</div>}
                {authNotice && <div className="notice-banner" style={{ textAlign: "center" }}>{authNotice}</div>}
              </>
            )}

            {onboardingStep === 2 && (
              <>
                <div className="onboarding-badge">
                  <svg width="28" height="28" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9">
                    <rect x="2" y="4" width="20" height="16" rx="2" />
                    <path d="M6 8h.01M10 8h.01M14 8h.01M18 8h.01M8 12h.01M12 12h.01M16 12h.01M7 16h10" />
                  </svg>
                </div>
                <h1 className="sheet-title">
                  {isReturningPhoneSetup ? "Set up this phone" : "Set up your keyboard"}
                </h1>
                <p className="sheet-sub">
                  {isReturningPhoneSetup
                    ? "Your account is synced. Enable Verbatim Keyboard to dictate on this phone."
                    : "Enable Verbatim Keyboard so you can dictate directly into any app."}
                </p>
                <div className="card" style={{ padding: 14, gap: 10 }}>
                  <div className="feature-title">Verbatim Keyboard</div>
                  <div className="feature-desc">
                    Use voice + built-in ABC keys in WhatsApp, Messages, email, and more.
                  </div>
                  <div style={{ display: "flex", gap: 8 }}>
                    <button
                      type="button"
                      className={`btn small ${kbEnabled ? "done" : "primary"}`}
                      style={{ flex: 1 }}
                      onClick={openKeyboardSettings}
                    >
                      {kbEnabled ? (
                        <>
                          <CheckIcon size={13} /> 1. Enabled
                        </>
                      ) : (
                        "1. Enable"
                      )}
                    </button>
                    <button
                      type="button"
                      className={`btn small ${kbSelected ? "done" : kbEnabled ? "primary" : ""}`}
                      style={{ flex: 1 }}
                      onClick={handleShowKeyboardPicker}
                    >
                      {kbSelected ? (
                        <>
                          <CheckIcon size={13} /> 2. Active
                        </>
                      ) : (
                        "2. Switch"
                      )}
                    </button>
                  </div>
                </div>
                {(kbEnabled || kbSelected) && (
                  <div className="notice-banner" style={{ textAlign: "center" }}>
                    {kbEnabled && kbSelected
                      ? "Verbatim Keyboard is active and ready."
                      : "Verbatim Keyboard is enabled. Tap 2. Switch to select it."}
                  </div>
                )}
              </>
            )}

            {onboardingStep === 3 && (
              <>
                <div className="onboarding-badge">
                  <svg width="28" height="28" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9">
                    <path d="M12 2a3 3 0 0 0-3 3v7a3 3 0 0 0 6 0V5a3 3 0 0 0-3-3Z" />
                    <path d="M19 10v2a7 7 0 0 1-14 0v-2" />
                    <line x1="12" x2="12" y1="19" y2="22" />
                  </svg>
                </div>
                <h1 className="sheet-title">Check your microphone</h1>
                <p className="sheet-sub">
                  Say a few words to confirm Verbatim can hear you clearly.
                </p>
                <div className="mic-meter-card-mobile">
                  <div className="row-between" style={{ fontSize: 12.5 }}>
                    <span style={{ color: micHearing ? "var(--text-primary)" : micNoSignal ? "#f87171" : "var(--text-muted)", fontWeight: micHearing ? 600 : 500 }}>
                      {micError
                        ? micError
                        : micHearing
                          ? "Hearing you clearly!"
                          : micNoSignal
                            ? "No sound detected — check your mic or mute switch"
                            : "Speak to test your microphone"}
                    </span>
                    <span style={{ color: "var(--text-muted)" }}>{micLevelPct}%</span>
                  </div>
                  <div className="mic-meter-14" aria-hidden="true">
                    {meterBars.map((h, i) => (
                      <div key={i} className="meter-bar" style={{ height: `${h}px` }} />
                    ))}
                  </div>
                </div>
                {!micReady ? (
                  <button type="button" className="btn" onClick={enableMicTest}>
                    Enable microphone
                  </button>
                ) : (
                  <div className="notice-banner" style={{ textAlign: "center" }}>
                    Microphone is live and ready.
                  </div>
                )}
              </>
            )}

            {onboardingStep === 4 && (
              <>
                <div className="onboarding-badge">
                  <svg width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.9">
                    <path d="M12 20h9" />
                    <path d="M16.5 3.5a2.12 2.12 0 1 1 3 3L7 19l-4 1 1-4Z" />
                  </svg>
                </div>
                <h1 className="sheet-title">Try it out</h1>
                <p className="sheet-sub">
                  Read the line below out loud to see Verbatim clean it up.
                </p>
                <div className="sample-prompt-card">
                  <div className="sample-label">Read this aloud</div>
                  <div className="sample-quote">
                    &ldquo;Um, I&apos;m meeting Alex on Tuesday — wait no, Wednesday — at Starbucks to test my new AirPods Pro.&rdquo;
                  </div>
                </div>
                <div className="sample-box">
                  {!session && onboardingSampleState === "idle" && (
                    <div style={{ display: "flex", flexDirection: "column", gap: 10, textAlign: "center" }}>
                      <div className="feature-desc">
                        Sign in to try live dictation, or see a quick sample preview.
                      </div>
                      <div style={{ display: "flex", gap: 8 }}>
                        <button
                          type="button"
                          className="btn small primary"
                          style={{ flex: 1 }}
                          onClick={() => openBrowserAuth("login")}
                        >
                          Sign in
                        </button>
                        <button
                          type="button"
                          className="btn small"
                          style={{ flex: 1 }}
                          onClick={showOnboardingSamplePreview}
                        >
                          See sample cleanup
                        </button>
                      </div>
                    </div>
                  )}

                  {session && onboardingSampleState === "idle" && (
                    <div className="row-between" style={{ gap: 10 }}>
                      <div className="feature-desc">Tap Record and read the sentence above…</div>
                      <button type="button" className="btn small primary" onClick={startOnboardingSample}>
                        Record
                      </button>
                    </div>
                  )}

                  {onboardingSampleState === "recording" && (
                    <div className="row-between" style={{ gap: 10 }}>
                      <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
                        <div className="sample-wave" aria-hidden="true">
                          {onboardingSampleLevels.map((h, i) => (
                            <span key={i} style={{ height: `${h}px` }} />
                          ))}
                        </div>
                        <span style={{ fontSize: 13.5, fontWeight: 600 }}>Listening…</span>
                      </div>
                      <button type="button" className="btn small primary" onClick={stopOnboardingSample}>
                        Stop &amp; clean up
                      </button>
                    </div>
                  )}

                  {onboardingSampleState === "processing" && (
                    <div className="sample-processing">
                      <span className="sample-spinner" aria-hidden="true" />
                      <span className="feature-desc" style={{ fontSize: 13 }}>
                        Transcribing &amp; cleaning up…
                      </span>
                    </div>
                  )}

                  {onboardingSampleState === "done" && (
                    <div style={{ display: "flex", flexDirection: "column", gap: 8 }}>
                      {onboardingSamplePreview && <div className="sample-label">Sample preview</div>}
                      {onboardingSampleRaw &&
                        onboardingSampleRaw.toLowerCase() !== onboardingSampleClean.toLowerCase() && (
                          <div className="sample-before">
                            <span className="sample-tag">Before</span>
                            <span>{onboardingSampleRaw}</span>
                          </div>
                        )}
                      <div className="sample-after">
                        <span className="sample-tag">After</span>
                        <span>{onboardingSampleClean}</span>
                      </div>
                      <div className="sample-pills">
                        {getOnboardingCleanupBadges(onboardingSampleRaw, onboardingSampleClean).map(
                          (label) => (
                            <span key={label} className="sample-change-pill">
                              {label}
                            </span>
                          )
                        )}
                        {onboardingSampleVerified.map((term) => (
                          <span key={term} className="sample-verified-pill">
                            <CheckIcon size={11} />
                            {term}
                          </span>
                        ))}
                      </div>
                      <div style={{ display: "flex", justifyContent: "flex-end" }}>
                        <button type="button" className="text-link-btn" onClick={resetOnboardingSample}>
                          Try again
                        </button>
                      </div>
                    </div>
                  )}
                </div>
                {onboardingSampleError && <div className="error-banner">{onboardingSampleError}</div>}
              </>
            )}

            {onboardingStep === 5 && (
              <>
                <div className="onboarding-badge">
                  <CheckIcon size={26} />
                </div>
                <h1 className="sheet-title">You&apos;re all set</h1>
                <p className="sheet-sub">
                  {isIOSDevice
                    ? "Switch to the Verbatim keyboard in any app to dictate with zero app switching, web-verified spellings and smart cleanup."
                    : "Switch to the Verbatim keyboard or tap the mic button anytime to dictate, copy clean text, and track your speed and verified spellings."}
                </p>
                <div className="card" style={{ width: "100%", textAlign: "left", marginTop: 10, gap: 10 }}>
                  <div className="row-between">
                    <div>
                      <div className="card-title" style={{ fontSize: 13.5 }}>Translate mode (optional)</div>
                      <div className="card-sub">Speak English and paste in another language</div>
                    </div>
                    <button
                      type="button"
                      className={`btn small${translateEnabled ? " primary" : ""}`}
                      onClick={() => {
                        const next = !translateEnabled;
                        setTranslateEnabled(next);
                        try { localStorage.setItem(TRANSLATE_ENABLED_KEY, next ? "1" : "0"); } catch {}
                      }}
                    >
                      {translateEnabled ? "On" : "Off"}
                    </button>
                  </div>
                  {translateEnabled && (
                    <select
                      className="input"
                      style={{ height: 40, fontSize: 13 }}
                      value={translateLanguage}
                      onChange={(e) => {
                        setTranslateLanguage(e.target.value);
                        try { localStorage.setItem(TRANSLATE_LANGUAGE_KEY, e.target.value); } catch {}
                        syncKeyboardPrefs(manualTerms, document.documentElement.getAttribute("data-theme") === "dark", deviceLabel);
                      }}
                    >
                      {TRANSLATE_LANGUAGES.map((lang) => (
                        <option key={lang} value={lang}>{lang}</option>
                      ))}
                    </select>
                  )}
                  <div style={{ height: 1, background: "var(--border)" }} />
                  <div className="row-between">
                    <div>
                      <div className="card-title" style={{ fontSize: 13.5 }}>Rewrite mode (optional)</div>
                      <div className="card-sub">Edit highlighted text with your voice</div>
                    </div>
                    <button
                      type="button"
                      className={`btn small${rewriteEnabled ? " primary" : ""}`}
                      onClick={() => {
                        const next = !rewriteEnabled;
                        setRewriteEnabled(next);
                        try { localStorage.setItem(REWRITE_ENABLED_KEY, next ? "1" : "0"); } catch {}
                      }}
                    >
                      {rewriteEnabled ? "On" : "Off"}
                    </button>
                  </div>
                </div>
              </>
            )}
          </div>

          <div className="sheet-footer">
            <div className="step-dots">
              {(isReturningPhoneSetup ? [0, 1, 2, 3, 5] : [0, 1, 2, 3, 4, 5]).map((i) => (
                <div key={i} className={`step-dot ${onboardingStep === i ? "active" : ""}`} />
              ))}
            </div>

            {onboardingStep === 0 && (
              <button type="button" className="btn primary" onClick={() => setOnboardingStep(1)}>
                Get started
              </button>
            )}

            {onboardingStep === 1 && (
              <div className="onboarding-nav-row">
                <button type="button" className="btn" onClick={() => setOnboardingStep(0)}>
                  Back
                </button>
                <button
                  type="button"
                  className="btn primary"
                  disabled={!session}
                  onClick={() => setOnboardingStep(2)}
                >
                  Continue
                </button>
              </div>
            )}

            {onboardingStep === 2 && (
              <div className="onboarding-nav-row">
                <button type="button" className="btn" onClick={() => setOnboardingStep(1)}>
                  Back
                </button>
                <button
                  type="button"
                  className={`btn ${kbEnabled ? "primary" : ""}`}
                  onClick={() => setOnboardingStep(3)}
                >
                  {kbEnabled ? "Continue" : "Skip for now"}
                </button>
              </div>
            )}

            {onboardingStep === 3 && (
              <div className="onboarding-nav-row">
                <button
                  type="button"
                  className="btn"
                  onClick={() => {
                    stopMicTest();
                    setOnboardingStep(2);
                  }}
                >
                  Back
                </button>
                <button
                  type="button"
                  className="btn primary"
                  onClick={() => {
                    stopMicTest();
                    setOnboardingStep(isReturningPhoneSetup ? 5 : 4);
                  }}
                >
                  Continue
                </button>
              </div>
            )}

            {onboardingStep === 4 && (
              <div className="onboarding-nav-row">
                <button
                  type="button"
                  className="btn"
                  onClick={() => {
                    resetOnboardingSample();
                    setOnboardingStep(3);
                  }}
                >
                  Back
                </button>
                <button
                  type="button"
                  className={`btn ${onboardingSampleState === "done" ? "primary" : ""}`}
                  onClick={() => {
                    cleanupOnboardingSampleResources();
                    setOnboardingStep(5);
                  }}
                >
                  {onboardingSampleState === "done" ? "Continue" : "Skip for now"}
                </button>
              </div>
            )}

            {onboardingStep === 5 && (
              <div className="onboarding-nav-row">
                <button
                  type="button"
                  className="btn"
                  onClick={() => setOnboardingStep(isReturningPhoneSetup ? 3 : 4)}
                >
                  Back
                </button>
                <button type="button" className="btn primary" onClick={finishOnboarding}>
                  Start using Verbatim
                </button>
              </div>
            )}
          </div>
        </div>
      )}
    </div>
  );
}
