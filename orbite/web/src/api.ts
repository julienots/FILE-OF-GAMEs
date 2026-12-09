// Client HTTP. L'URL du serveur est configurable (APK / autre hôte) ; par défaut même origine.
const LS_SERVER = 'orbite.server';
const LS_TOKEN = 'orbite.token';

const safeGet = (k: string) => {
  try {
    return localStorage.getItem(k);
  } catch {
    return null;
  }
};
const safeSet = (k: string, v: string | null) => {
  try {
    if (v == null) localStorage.removeItem(k);
    else localStorage.setItem(k, v);
  } catch {
    /* stockage indisponible */
  }
};

// Application Android (Capacitor) : l'interface est servie localement, le serveur ORBITE est distant.
// Détection figée au démarrage : le chargement ultérieur de @capacitor/core (moteur embarqué)
// remplace window.Capacitor, ce qui ne doit pas faire basculer le mode en cours de route.
const NATIVE = !!(window as any).Capacitor?.isNativePlatform?.() || location.protocol === 'capacitor:';
const isNativeShell = () => NATIVE;

export function serverUrl(): string {
  const v = safeGet(LS_SERVER);
  if (v) return v.replace(/\/$/, '');
  if (isNativeShell()) return (import.meta.env.VITE_DEFAULT_SERVER as string | undefined)?.replace(/\/$/, '') ?? '';
  return '';
}
export const setServerUrl = (u: string) => safeSet(LS_SERVER, u.trim() || null);
export const needsServerConfig = () => false; // l'APK fonctionne sans serveur (mode local)
export const isNative = () => isNativeShell();

/**
 * Mode « local » : le moteur ORBITE tourne dans l'application (aucun serveur à héberger).
 * Par défaut dans l'APK tant qu'aucun serveur n'est configuré ; forçable avec ?mode=local|remote.
 */
const LS_MODE = 'orbite.mode';
try {
  const m = new URLSearchParams(location.search).get('mode');
  if (m === 'local' || m === 'remote') localStorage.setItem(LS_MODE, m);
} catch {
  /* ignore */
}
export const isLocalMode = () => {
  const m = safeGet(LS_MODE);
  if (m === 'local') return true;
  if (m === 'remote') return false;
  // APK : autonome tant que l'utilisateur n'a pas choisi explicitement un serveur (une adresse
  // saisie dans l'ancienne version, sans choix de mode, ne doit plus imposer l'écran de connexion).
  return isNativeShell();
};
export const setMode = (m: 'local' | 'remote') => safeSet(LS_MODE, m);

export const token = () => (isLocalMode() ? 'local' : safeGet(LS_TOKEN));
export const setToken = (t: string | null) => safeSet(LS_TOKEN, t);

export class ApiError extends Error {
  constructor(public status: number, message: string, public details?: string[]) {
    super(message);
  }
}

async function localApi<T>(path: string, opts: { method?: string; body?: unknown; text?: boolean }): Promise<T> {
  let localRuntime: typeof import('./local/runtime').localRuntime;
  try {
    ({ localRuntime } = await import('./local/runtime'));
  } catch (e) {
    // Module introuvable : interface périmée servie par un ancien cache. Purge puis rechargement (une fois).
    if (!sessionStorage.getItem('orbite.purged')) {
      sessionStorage.setItem('orbite.purged', '1');
      for (const r of (await navigator.serviceWorker?.getRegistrations()) ?? []) await r.unregister();
      if ('caches' in window) for (const k of await caches.keys()) await caches.delete(k);
      location.reload();
      await new Promise(() => {});
    }
    throw new ApiError(0, `Interface périmée en cache : désinstallez puis réinstallez ORBITE. (${(e as Error).message})`);
  }
  let rt;
  try {
    rt = await localRuntime();
  } catch (e) {
    throw new ApiError(0, `Le moteur embarqué n’a pas pu démarrer : ${(e as Error).message}`);
  }
  const r = await rt.handle(opts.method ?? (opts.body !== undefined ? 'POST' : 'GET'), path, opts.body);
  if (r.status >= 400) {
    const b = (r.body ?? {}) as any;
    throw new ApiError(r.status, b.error ?? `Erreur ${r.status}`, b.details);
  }
  return (opts.text ? String(r.body ?? '') : r.body) as T;
}

/** Réponse texte (export CSV), dans les deux modes. */
export async function apiText(path: string): Promise<string> {
  if (isLocalMode()) return localApi<string>(path, { text: true });
  const r = await fetch(serverUrl() + path, { headers: token() ? { Authorization: `Bearer ${token()}` } : {} });
  if (!r.ok) throw new ApiError(r.status, `Erreur ${r.status}`);
  return r.text();
}

export async function api<T = any>(path: string, opts: { method?: string; body?: unknown; signal?: AbortSignal; raw?: boolean } = {}): Promise<T> {
  if (isLocalMode()) return localApi<T>(path, opts);
  let r: Response;
  try {
    r = await fetch(serverUrl() + path, {
      method: opts.method ?? (opts.body !== undefined ? 'POST' : 'GET'),
      headers: { ...(opts.body !== undefined ? { 'Content-Type': 'application/json' } : {}), ...(token() ? { Authorization: `Bearer ${token()}` } : {}) },
      body: opts.body !== undefined ? JSON.stringify(opts.body) : undefined,
      signal: opts.signal,
    });
  } catch (e) {
    if ((e as Error).name === 'AbortError') throw e;
    throw new ApiError(0, navigator.onLine ? 'Serveur ORBITE injoignable. Vérifiez l’adresse du serveur et votre connexion.' : 'Hors ligne : aucune connexion réseau.');
  }
  if (opts.raw) return r as unknown as T;
  const j = await r.json().catch(() => ({}));
  if (!r.ok) {
    if (r.status === 401 && token()) {
      setToken(null);
      window.dispatchEvent(new Event('orbite:logout'));
    }
    throw new ApiError(r.status, j.error ?? `Erreur ${r.status}`, j.details);
  }
  return j as T;
}

export const newRef = () => (crypto.randomUUID ? crypto.randomUUID() : `${Date.now()}-${Math.random().toString(36).slice(2)}`);
