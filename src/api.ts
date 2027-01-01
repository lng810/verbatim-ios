export const WORKER_BASE_URL =
  "https://spokenly-gemini-search.nglucas810.workers.dev/v1";

export const AUTH_SITE_URL = "https://tryverbatim.app/upgrade.html";

const DEVICE_ID_KEY = "verbatim-mobile-device-id";
const TOKEN_KEY = "verbatim-mobile-session-token";
const BROWSER_NONCE_KEY = "verbatim-mobile-browser-nonce";

export interface UserProfile {
  id: string;
  email: string;
  name?: string | null;
  display_name?: string | null;
  plan: string;
  trial_active?: boolean;
  trial_ends_at?: string | null;
  avatar_url?: string | null;
}

export interface UsageInfo {
  cloud_words: number;
  word_limit: number | null;
  runs: number;
  reset_period?: string | null;
  period_label?: string | null;
}

export interface AuthSession {
  user: UserProfile;
  usage: UsageInfo;
}

export interface ManualTerm {
  term: string;
  hint: string;
}

export interface AutoTerm {
  term: string;
  raw?: string;
  addedAt: number;
}

export interface HistoryItem {
  id: string;
  text: string;
  rawText?: string;
  verifiedTerms: string[];
  words: number;
  durationSec: number;
  wpm: number;
  deviceId?: string;
  deviceName?: string;
  deviceType?: string;
  source?: "dictation" | "file";
  fileName?: string;
  translatedTo?: string;
  rewriteInstruction?: string;
  hasAudio?: boolean;
  audioExpiresAt?: string | null;
  createdAt: number;
}

export interface SyncDailyStat {
  day: string;
  words: number;
  runs: number;
  speech_seconds: number;
}

export interface SyncDeviceStat {
  device_id: string;
  device_type: string;
  display_name: string;
  words: number;
  runs: number;
  updated_at?: string;
}

export interface SyncSnapshot {
  plan: string;
  audio_retention_days?: number;
  product_name_style?: "spoken" | "official";
  app_aware_enabled?: boolean;
  trailing_space_enabled?: boolean;
  history_cleared_at?: string | null;
  stats?: {
    daily: SyncDailyStat[];
    devices: SyncDeviceStat[];
    speaking_wpm?: number | null;
    speaking_words?: number;
    speaking_seconds?: number;
  } | null;
  dictionary: {
    manual: Array<{ term: string; hint?: string }>;
    auto: Array<{ term: string; hint?: string }>;
  } | null;
  history: Array<{
    id: string;
    text: string;
    verified_terms?: string[];
    duration_sec?: number | null;
    device_id?: string | null;
    device_name?: string | null;
    device_type?: string | null;
    source?: string | null;
    file_name?: string | null;
    translated_to?: string | null;
    rewrite_instruction?: string | null;
    raw_text?: string | null;
    has_audio?: boolean;
    audio_expires_at?: string | null;
    created_at: string;
  }> | null;
}

export interface DictateResponse {
  text: string;
  raw_text?: string;
  verified_terms?: string[];
  verified_entries?: Array<{ raw?: string; official?: string }>;
  stt_ms?: number;
  cleanup_ms?: number;
  provider?: string;
}

export interface AndroidUpdateInfo {
  version: string;
  versionCode: number;
  url: string;
  notes?: string;
  pub_date?: string;
}

declare global {
  interface Window {
    VerbatimAndroid?: {
      setLightBars?: (light: boolean) => void;
      consumePendingOAuthUrl?: () => string;
      getSessionToken?: () => string;
      setSessionToken?: (token: string) => void;
      getOnboardingDone?: () => boolean;
      setOnboardingDone?: (done: boolean) => void;
      consumePendingOpenSignIn?: () => boolean;
      syncKeyboardState?: (
        sessionToken: string,
        deviceId: string,
        manualTermsJson: string,
        isDark: boolean,
        deviceName: string
      ) => void;
      setTrailingSpaceEnabled?: (enabled: boolean) => void;
      isPhoneRingerNormal?: () => boolean;
      openKeyboardSettings?: () => void;
      showKeyboardPicker?: () => void;
      isKeyboardEnabled?: () => boolean;
      isKeyboardSelected?: () => boolean;
      getFriendlyDeviceName?: () => string;
      getStableDeviceId?: () => string;
      getAppVersionName?: () => string;
      getAppVersionCode?: () => number;
      checkAndroidUpdate?: (reqId: string) => void;
      downloadAndInstallUpdate?: (reqId: string, apkUrl: string) => void;
      nativeHttp?: (reqId: string, method: string, url: string, bodyJson: string) => void;
      uploadAudioBase64?: (
        reqId: string,
        entryId: string,
        audioB64: string,
        mimeType: string
      ) => void;
      downloadAudioBase64?: (reqId: string, entryId: string) => void;
      setKeyboardOptions?: (translateLanguage: string, hapticsEnabled: boolean) => void;
      dictateBase64?: (
        reqId: string,
        audioB64: string,
        mimeType: string,
        ext: string,
        manualTermsJson: string
      ) => void;
    };
  }
}

export function getOnboardingDone(): boolean {
  try {
    if (localStorage.getItem("verbatim-mobile-onboarding-done") === "1") return true;
    const native = Boolean(window.VerbatimAndroid?.getOnboardingDone?.());
    if (native) {
      localStorage.setItem("verbatim-mobile-onboarding-done", "1");
      return true;
    }
  } catch {}
  return false;
}

export function setOnboardingDone(done: boolean) {
  try {
    if (done) {
      localStorage.setItem("verbatim-mobile-onboarding-done", "1");
    } else {
      localStorage.removeItem("verbatim-mobile-onboarding-done");
    }
  } catch {}
  try {
    window.VerbatimAndroid?.setOnboardingDone?.(done);
  } catch {}
}

function callTauriCommand(cmd: string, args: Record<string, unknown> = {}) {
  try {
    const inv = (window as unknown as {
      __TAURI_INTERNALS__?: { invoke?: (c: string, a?: Record<string, unknown>) => Promise<unknown> };
    }).__TAURI_INTERNALS__?.invoke;
    if (typeof inv === "function") {
      inv(cmd, args).catch(() => {});
    }
  } catch {}
}

export function syncKeyboardPrefs(
  manualTerms: ManualTerm[],
  isDark: boolean,
  deviceName = ""
) {
  const token = getSessionToken() || "";
  const deviceId = getDeviceId();
  const manualTermsJson = JSON.stringify(manualTerms);
  try {
    window.VerbatimAndroid?.syncKeyboardState?.(
      token,
      deviceId,
      manualTermsJson,
      isDark,
      deviceName.trim()
    );
  } catch {}
  const translateLanguage = localStorage.getItem("verbatim-translate-language") || "";
  const hapticsEnabled = localStorage.getItem("verbatim-mobile-kb-haptics") !== "false";
  try {
    window.VerbatimAndroid?.setKeyboardOptions?.(translateLanguage, hapticsEnabled);
  } catch {}
  if (!window.VerbatimAndroid) {
    const trailingSpace = localStorage.getItem("verbatim-mobile-trailing-space") === "true";
    callTauriCommand("sync_ios_state", {
      token,
      deviceId,
      manualTermsJson,
      isDark,
      trailingSpace,
      clearToken: false,
      hapticsEnabled,
      translateLanguage,
    });
  }
}

export function openKeyboardSettings() {
  if (window.VerbatimAndroid?.openKeyboardSettings) {
    try {
      window.VerbatimAndroid.openKeyboardSettings();
    } catch {}
    return;
  }
  callTauriCommand("open_ios_settings");
}

export function showKeyboardPicker() {
  if (window.VerbatimAndroid?.showKeyboardPicker) {
    try {
      window.VerbatimAndroid.showKeyboardPicker();
    } catch {}
    return;
  }
  callTauriCommand("open_ios_settings");
}

export function isKeyboardEnabled(): boolean {
  try {
    return Boolean(window.VerbatimAndroid?.isKeyboardEnabled?.());
  } catch {
    return false;
  }
}

export function isKeyboardSelected(): boolean {
  try {
    return Boolean(window.VerbatimAndroid?.isKeyboardSelected?.());
  } catch {
    return false;
  }
}

export function getFriendlyDeviceName(): string {
  try {
    return window.VerbatimAndroid?.getFriendlyDeviceName?.()?.trim() || "";
  } catch {
    return "";
  }
}

export function getAppVersionInfo(): { version: string; versionCode: number } {
  try {
    const version = window.VerbatimAndroid?.getAppVersionName?.() || "0.1.1";
    const versionCode = Number(window.VerbatimAndroid?.getAppVersionCode?.() || 0);
    return { version, versionCode };
  } catch {
    return { version: "0.1.1", versionCode: 0 };
  }
}

export async function checkAndroidUpdate(): Promise<AndroidUpdateInfo | null> {
  if (!window.VerbatimAndroid?.checkAndroidUpdate) return null;
  const reqId = `upd-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`;
  const raw = await new Promise<{ ok: boolean; payload: string }>((resolve) => {
    const handler = (ev: Event) => {
      const d = (ev as CustomEvent<{ reqId: string; ok: boolean; payload: string }>).detail;
      if (!d || d.reqId !== reqId) return;
      window.removeEventListener("verbatim-update-check-result", handler);
      resolve({ ok: Boolean(d.ok), payload: d.payload || "" });
    };
    window.addEventListener("verbatim-update-check-result", handler);
    window.VerbatimAndroid!.checkAndroidUpdate!(reqId);
  });
  if (!raw.ok) return null;
  try {
    const info = JSON.parse(raw.payload) as AndroidUpdateInfo;
    if (!info || !info.url || !info.version) return null;
    return info;
  } catch {
    return null;
  }
}

export async function downloadAndInstallUpdate(
  apkUrl: string,
  onProgress?: (percent: number) => void
): Promise<{ ok: boolean; needsPermission?: boolean; message: string }> {
  if (!window.VerbatimAndroid?.downloadAndInstallUpdate) {
    return { ok: false, message: "Updater is only available inside the Android app." };
  }
  const reqId = `inst-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`;
  return await new Promise((resolve) => {
    const progressHandler = (ev: Event) => {
      const d = (ev as CustomEvent<{ reqId: string; percent: number }>).detail;
      if (!d || d.reqId !== reqId) return;
      onProgress?.(d.percent);
    };
    const doneHandler = (ev: Event) => {
      const d = (
        ev as CustomEvent<{
          reqId: string;
          ok: boolean;
          needsPermission?: boolean;
          message?: string;
        }>
      ).detail;
      if (!d || d.reqId !== reqId) return;
      window.removeEventListener("verbatim-update-progress", progressHandler);
      window.removeEventListener("verbatim-update-install-result", doneHandler);
      resolve({
        ok: Boolean(d.ok),
        needsPermission: Boolean(d.needsPermission),
        message: d.message || (d.ok ? "Opening installer…" : "Update failed."),
      });
    };
    window.addEventListener("verbatim-update-progress", progressHandler);
    window.addEventListener("verbatim-update-install-result", doneHandler);
    window.VerbatimAndroid!.downloadAndInstallUpdate!(reqId, apkUrl);
  });
}

export function syncSystemBars(isDark: boolean) {
  try {
    window.VerbatimAndroid?.setLightBars?.(!isDark);
  } catch {}
}

export function getDeviceId(): string {
  try {
    const stable = window.VerbatimAndroid?.getStableDeviceId?.()?.trim();
    if (stable) {
      if (localStorage.getItem(DEVICE_ID_KEY) !== stable) {
        localStorage.setItem(DEVICE_ID_KEY, stable);
      }
      return stable;
    }
  } catch {}
  let id = localStorage.getItem(DEVICE_ID_KEY);
  if (!id) {
    const isIOS =
      typeof navigator !== "undefined" &&
      (/iPad|iPhone|iPod/i.test(navigator.userAgent) ||
        (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1));
    const prefix = isIOS ? "ios" : "android";
    id =
      typeof crypto !== "undefined" && "randomUUID" in crypto
        ? `${prefix}-${crypto.randomUUID()}`
        : `${prefix}-${Date.now()}-${Math.random().toString(36).slice(2, 10)}`;
    localStorage.setItem(DEVICE_ID_KEY, id);
  }
  return id;
}

export function getSessionToken(): string | null {
  try {
    const local = localStorage.getItem(TOKEN_KEY);
    if (local && local.trim()) return local;
    const native = window.VerbatimAndroid?.getSessionToken?.()?.trim() || "";
    if (native) {
      localStorage.setItem(TOKEN_KEY, native);
      return native;
    }
  } catch {}
  return localStorage.getItem(TOKEN_KEY);
}

export function setSessionToken(token: string | null) {
  if (token) {
    localStorage.setItem(TOKEN_KEY, token);
  } else {
    localStorage.removeItem(TOKEN_KEY);
  }
  try {
    window.VerbatimAndroid?.setSessionToken?.(token || "");
  } catch {}
  try {
    const manualRaw = localStorage.getItem("verbatim-mobile-manual-terms") || "[]";
    const isDark = document.documentElement.getAttribute("data-theme") !== "light";
    const deviceLabel = localStorage.getItem("verbatim-mobile-device-label") || "";
    window.VerbatimAndroid?.syncKeyboardState?.(
      token || "",
      getDeviceId(),
      manualRaw,
      isDark,
      deviceLabel.trim()
    );
  } catch {}
  if (!window.VerbatimAndroid) {
    const manualRaw = localStorage.getItem("verbatim-mobile-manual-terms") || "[]";
    const isDark = document.documentElement.getAttribute("data-theme") !== "light";
    const trailingSpace = localStorage.getItem("verbatim-mobile-trailing-space") === "true";
    callTauriCommand("sync_ios_state", {
      token: token || "",
      deviceId: getDeviceId(),
      manualTermsJson: manualRaw,
      isDark,
      trailingSpace,
      clearToken: !token,
    });
  }
}

function getHeaders(extra: Record<string, string> = {}): Record<string, string> {
  const token = getSessionToken();
  const headers: Record<string, string> = {
    "X-Verbatim-Device-Id": getDeviceId(),
    ...extra,
  };
  if (token) {
    headers["Authorization"] = `Bearer ${token}`;
  }
  return headers;
}

async function parseErrorMessage(res: Response): Promise<string> {
  try {
    const data = await res.json();
    if (typeof data?.error === "string") return data.error;
    if (typeof data?.error?.message === "string") return data.error.message;
    if (typeof data?.message === "string") return data.message;
  } catch {}
  return `Request failed (${res.status})`;
}

async function apiJsonRequest(
  method: "GET" | "POST" | "DELETE",
  path: string,
  body?: unknown
): Promise<{ status: number; ok: boolean; text: string }> {
  const url = `${WORKER_BASE_URL}${path}`;
  const bodyJson = body !== undefined ? JSON.stringify(body) : "";
  if (window.VerbatimAndroid?.nativeHttp) {
    const reqId = `h-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`;
    return new Promise((resolve) => {
      const handler = (ev: Event) => {
        const detail = (ev as CustomEvent<{ reqId: string; status: number; payload: string }>).detail;
        if (!detail || detail.reqId !== reqId) return;
        window.removeEventListener("verbatim-http-result", handler);
        resolve({
          status: detail.status,
          ok: detail.status >= 200 && detail.status < 300,
          text: detail.payload || "",
        });
      };
      window.addEventListener("verbatim-http-result", handler);
      window.VerbatimAndroid!.nativeHttp!(reqId, method, url, bodyJson);
    });
  }

  const res = await fetch(url, {
    method,
    headers: getHeaders(body !== undefined ? { "Content-Type": "application/json" } : {}),
    body: body !== undefined ? bodyJson : undefined,
  });
  return { status: res.status, ok: res.ok, text: await res.text() };
}

export async function restoreIosSessionIfNeeded(): Promise<string> {
  if (window.VerbatimAndroid) return getSessionToken() || "";
  const existing = getSessionToken() || "";
  if (existing) return existing;
  try {
    const inv = (window as unknown as {
      __TAURI_INTERNALS__?: { invoke?: (c: string, a?: Record<string, unknown>) => Promise<unknown> };
    }).__TAURI_INTERNALS__?.invoke;
    if (typeof inv === "function") {
      const saved = String((await inv("get_ios_session_token")) || "").trim();
      if (saved) {
        localStorage.setItem(TOKEN_KEY, saved);
        return saved;
      }
    }
  } catch {}
  return "";
}

export async function fetchAuthMe(): Promise<AuthSession | null> {
  if (!getSessionToken()) {
    await restoreIosSessionIfNeeded();
  }
  if (!getSessionToken()) return null;
  const res = await apiJsonRequest("GET", "/auth/me");
  if (res.status === 401) {
    setSessionToken(null);
    return null;
  }
  if (!res.ok) {
    throw new Error(res.text || `Request failed (${res.status})`);
  }
  return JSON.parse(res.text) as AuthSession;
}

function randomNonce(): string {
  const buf = new Uint8Array(18);
  crypto.getRandomValues(buf);
  return Array.from(buf, (b) => b.toString(16).padStart(2, "0")).join("");
}

export function buildBrowserAuthUrl(mode: "login" | "signup"): string {
  const nonce = randomNonce();
  localStorage.setItem(BROWSER_NONCE_KEY, nonce);
  const url = new URL(AUTH_SITE_URL);
  url.searchParams.set("mode", mode);
  url.searchParams.set("source", "android");
  url.searchParams.set("nonce", nonce);
  return url.toString();
}

export async function completeBrowserAuthCallback(
  callbackUrl: string
): Promise<AuthSession> {
  const parsed = new URL(callbackUrl);
  const token = parsed.searchParams.get("token") || "";
  const nonce = parsed.searchParams.get("nonce") || "";
  const error = parsed.searchParams.get("error") || "";

  const savedNonce = localStorage.getItem(BROWSER_NONCE_KEY) || "";
  localStorage.removeItem(BROWSER_NONCE_KEY);

  if (error) {
    throw new Error(error === "access_denied" ? "__CANCELLED__" : "Sign-in was cancelled or failed.");
  }
  if (!token || !savedNonce || nonce !== savedNonce) {
    throw new Error("Sign-in link expired. Please try again.");
  }

  setSessionToken(token);
  const session = await fetchAuthMe();
  if (!session) {
    setSessionToken(null);
    throw new Error("Could not verify your account session. Please try again.");
  }
  return session;
}

export async function logoutSession(): Promise<void> {
  try {
    if (getSessionToken()) {
      await fetch(`${WORKER_BASE_URL}/auth/logout`, {
        method: "POST",
        headers: getHeaders(),
      });
    }
  } catch {}
  setSessionToken(null);
}

export async function pullCloudSync(): Promise<SyncSnapshot | null> {
  if (!getSessionToken()) return null;
  const res = await apiJsonRequest("GET", "/sync");
  if (!res.ok) return null;
  return JSON.parse(res.text) as SyncSnapshot;
}

export async function upsertCloudDictionary(
  kind: "manual" | "auto",
  entries: Array<{ term: string; hint?: string }>
): Promise<boolean> {
  if (!getSessionToken() || entries.length === 0) return false;
  const res = await apiJsonRequest("POST", "/sync/dictionary", {
    kind,
    action: "upsert",
    entries,
  });
  return res.ok;
}

export async function deleteCloudDictionary(
  kind: "manual" | "auto",
  term: string
): Promise<boolean> {
  if (!getSessionToken() || !term.trim()) return false;
  const res = await apiJsonRequest("POST", "/sync/dictionary", {
    kind,
    action: "delete",
    term,
  });
  return res.ok;
}

export async function upsertCloudHistory(
  entries: HistoryItem[],
  unlimited = false
): Promise<boolean> {
  if (!getSessionToken() || entries.length === 0) return false;
  const payload = (unlimited ? entries : entries.slice(0, 100)).map((e) => ({
    id: e.id,
    text: e.text,
    verified_terms: e.verifiedTerms,
    duration_sec: e.durationSec > 0 ? e.durationSec : null,
    device_id: e.deviceId || getDeviceId(),
    device_name: e.deviceName || (window.VerbatimAndroid ? "Android" : "iPhone"),
    device_type: e.deviceType || "Phone",
    source: e.source || "dictation",
    file_name: e.fileName || null,
    translated_to: e.translatedTo || null,
    rewrite_instruction: e.rewriteInstruction || null,
    raw_text: e.rawText || null,
    created_at: new Date(e.createdAt).toISOString(),
  }));
  const res = await apiJsonRequest("POST", "/sync/history", {
    action: "upsert",
    entries: payload,
  });
  return res.ok;
}

export async function deleteCloudHistory(id: string): Promise<boolean> {
  if (!getSessionToken() || !id) return false;
  const res = await apiJsonRequest("POST", "/sync/history", {
    action: "delete",
    id,
  });
  return res.ok;
}

export async function clearCloudHistory(): Promise<boolean> {
  if (!getSessionToken()) return false;
  const res = await apiJsonRequest("POST", "/sync/history", {
    action: "clear",
  });
  return res.ok;
}

export async function uploadCloudAudio(
  entryId: string,
  audioBlob: Blob
): Promise<{ ok: boolean; audio_expires_at?: string }> {
  if (!getSessionToken() || !entryId || !audioBlob.size) return { ok: false };
  const mime = (audioBlob.type || "audio/webm").split(";")[0].trim() || "audio/webm";
  if (window.VerbatimAndroid?.uploadAudioBase64) {
    const audioB64 = await blobToBase64(audioBlob);
    const reqId = `up-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`;
    return await new Promise((resolve) => {
      const handler = (ev: Event) => {
        const d = (ev as CustomEvent<{ reqId: string; ok: boolean; payload: string }>).detail;
        if (!d || d.reqId !== reqId) return;
        window.removeEventListener("verbatim-audio-upload-result", handler);
        if (d.ok) {
          try {
            const parsed = JSON.parse(d.payload || "{}") as { audio_expires_at?: string };
            resolve({ ok: true, audio_expires_at: parsed.audio_expires_at });
          } catch {
            resolve({ ok: true });
          }
        } else {
          resolve({ ok: false });
        }
      };
      window.addEventListener("verbatim-audio-upload-result", handler);
      window.VerbatimAndroid!.uploadAudioBase64!(reqId, entryId, audioB64, mime);
    });
  }
  try {
    const res = await fetch(`${WORKER_BASE_URL}/sync/audio/${encodeURIComponent(entryId)}`, {
      method: "PUT",
      headers: {
        ...getHeaders(),
        "Content-Type": mime,
      },
      body: audioBlob,
    });
    if (!res.ok) return { ok: false };
    const data = (await res.json()) as { audio_expires_at?: string };
    return { ok: true, audio_expires_at: data.audio_expires_at };
  } catch {
    return { ok: false };
  }
}

export async function downloadCloudAudio(entryId: string): Promise<Blob> {
  if (!getSessionToken() || !entryId) {
    throw new Error("Sign in to play cloud recordings.");
  }
  if (window.VerbatimAndroid?.downloadAudioBase64) {
    const reqId = `dl-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`;
    return await new Promise<Blob>((resolve, reject) => {
      const handler = (ev: Event) => {
        const d = (
          ev as CustomEvent<{
            reqId: string;
            ok: boolean;
            contentType?: string;
            audioB64?: string;
            error?: string;
          }>
        ).detail;
        if (!d || d.reqId !== reqId) return;
        window.removeEventListener("verbatim-audio-download-result", handler);
        if (!d.ok || !d.audioB64) {
          reject(new Error(d.error || "Audio clip not available."));
          return;
        }
        try {
          const bin = atob(d.audioB64);
          const bytes = new Uint8Array(bin.length);
          for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
          resolve(new Blob([bytes], { type: d.contentType || "audio/webm" }));
        } catch {
          reject(new Error("Could not decode audio clip."));
        }
      };
      window.addEventListener("verbatim-audio-download-result", handler);
      window.VerbatimAndroid!.downloadAudioBase64!(reqId, entryId);
    });
  }
  const res = await fetch(`${WORKER_BASE_URL}/sync/audio/${encodeURIComponent(entryId)}`, {
    method: "GET",
    headers: getHeaders(),
  });
  if (!res.ok) {
    throw new Error("Audio clip is unavailable or expired.");
  }
  return await res.blob();
}

export async function deleteCloudAudio(entryId: string): Promise<boolean> {
  if (!getSessionToken() || !entryId) return false;
  const res = await apiJsonRequest("DELETE", `/sync/audio/${encodeURIComponent(entryId)}`);
  return res.ok;
}

export async function pushCloudStatsIncrement(
  words: number,
  speechSeconds: number,
  displayName: string
): Promise<boolean> {
  if (!getSessionToken() || words <= 0) return false;
  const now = new Date();
  const day = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, "0")}-${String(now.getDate()).padStart(2, "0")}`;
  const res = await apiJsonRequest("POST", "/sync/stats", {
    mode: "increment",
    day,
    words,
    runs: 1,
    speech_seconds: Math.max(0, speechSeconds),
    device_id: getDeviceId(),
    device_type: "Phone",
    display_name: displayName.trim() || "Android",
  });
  return res.ok;
}

export function getUserRegion(): string {
  try {
    const locale = navigator.language || "";
    const tz = Intl.DateTimeFormat().resolvedOptions().timeZone || "";
    if (locale && tz) return `${locale} (${tz})`;
    return locale || tz;
  } catch {
    return "";
  }
}

function blobToBase64(blob: Blob): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onloadend = () => {
      const result = String(reader.result || "");
      resolve(result.includes(",") ? result.split(",")[1] : result);
    };
    reader.onerror = () => reject(reader.error || new Error("Could not read audio"));
    reader.readAsDataURL(blob);
  });
}

export async function updateCloudSettings(payload: {
  audio_retention_days?: number;
  product_name_style?: "spoken" | "official";
  app_aware_enabled?: boolean;
  trailing_space_enabled?: boolean;
}): Promise<void> {
  const token = getSessionToken();
  if (!token) return;
  await apiJsonRequest("POST", `${WORKER_BASE_URL}/sync/settings`, payload);
}

export async function renameCloudDevice(displayName: string): Promise<void> {
  const token = getSessionToken();
  const trimmed = displayName.trim();
  if (!token || !trimmed) return;
  await apiJsonRequest("POST", "/sync/stats", {
    mode: "rename_device",
    device_id: getDeviceId(),
    display_name: trimmed,
  });
}

export function syncKeyboardTrailingSpace(enabled: boolean): void {
  try {
    if (window.VerbatimAndroid?.setTrailingSpaceEnabled) {
      window.VerbatimAndroid.setTrailingSpaceEnabled(enabled);
    }
  } catch {
    // ignore when running outside Android WebView
  }
}

export interface DictateOptions {
  diarize?: boolean;
  skipCleanup?: boolean;
  translateTo?: string;
  rewriteInstruction?: string;
}

export async function dictateAudio(
  audioBlob: Blob,
  manualTerms: ManualTerm[],
  options?: DictateOptions
): Promise<DictateResponse> {
  const mime = (audioBlob.type || "audio/webm").split(";")[0].trim() || "audio/webm";
  const ext = mime.includes("mp4") || mime.includes("m4a")
    ? "m4a"
    : mime.includes("ogg")
      ? "ogg"
      : "webm";

  // Prefer native Android HTTP upload (avoids WebView FormData/Blob "Failed to fetch" quirk)
  if (!options?.diarize && !options?.skipCleanup && !options?.translateTo && !options?.rewriteInstruction && window.VerbatimAndroid?.dictateBase64) {
    const audioB64 = await blobToBase64(audioBlob);
    const reqId = `d-${Date.now()}-${Math.random().toString(36).slice(2, 8)}`;
    return new Promise<DictateResponse>((resolve, reject) => {
      const handler = (ev: Event) => {
        const detail = (ev as CustomEvent<{ reqId: string; ok: boolean; payload: string }>).detail;
        if (!detail || detail.reqId !== reqId) return;
        window.removeEventListener("verbatim-dictate-result", handler);
        if (detail.ok) {
          try {
            resolve(JSON.parse(detail.payload) as DictateResponse);
          } catch {
            reject(new Error("Invalid server response"));
          }
        } else {
          try {
            const parsed = JSON.parse(detail.payload);
            const msg = parsed?.error?.message || parsed?.error || parsed?.message || detail.payload;
            reject(new Error(String(msg)));
          } catch {
            reject(new Error(detail.payload || "Dictation failed"));
          }
        }
      };
      window.addEventListener("verbatim-dictate-result", handler);
      window.VerbatimAndroid!.dictateBase64!(
        reqId,
        audioB64,
        mime,
        ext,
        JSON.stringify(manualTerms)
      );
    });
  }

  const fd = new FormData();
  fd.append("file", audioBlob, `dictation.${ext}`);
  fd.append("language", "en");
  const region = getUserRegion();
  if (region) fd.append("user_region", region);
  if (manualTerms.length > 0) {
    fd.append("manual_terms", JSON.stringify(manualTerms));
  }
  if (options?.diarize === false) {
    fd.append("speakers", "single");
  } else if (options?.diarize === true) {
    fd.append("speakers", "multi");
  }
  if (options?.skipCleanup) {
    fd.append("skip_cleanup", "true");
  }
  if (options?.translateTo) {
    fd.append("translate_to", options.translateTo);
  }
  if (options?.rewriteInstruction) {
    fd.append("rewrite_instruction", options.rewriteInstruction);
  }
  try {
    const testStt = localStorage.getItem("verbatim-test-cloud-provider");
    if (testStt === "whisper" || testStt === "deepgram") {
      fd.append("stt_provider", testStt);
    }
    const testCleanupModel = localStorage.getItem("verbatim-test-cleanup-model");
    if (testCleanupModel) {
      fd.append("cleanup_model", testCleanupModel);
    }
    const testSearch = localStorage.getItem("verbatim-test-search-provider");
    if (testSearch && testSearch !== "auto") {
      fd.append("search_provider", testSearch);
    }
    if (!options?.skipCleanup && localStorage.getItem("verbatim-test-skip-cleanup") === "true") {
      fd.append("skip_cleanup", "true");
    }
  } catch {}

  const res = await fetch(`${WORKER_BASE_URL}/dictate`, {
    method: "POST",
    headers: getHeaders(),
    body: fd,
  });
  if (!res.ok) {
    throw new Error(await parseErrorMessage(res));
  }
  return res.json();
}
