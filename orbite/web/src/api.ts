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
const isNativeShell = () => !!(window as any).Capacitor?.isNativePlatform?.() || location.protocol === 'capacitor:';

export function serverUrl(): string {
  const v = safeGet(LS_SERVER);
  if (v) return v.replace(/\/$/, '');
  if (isNativeShell()) return (import.meta.env.VITE_DEFAULT_SERVER as string | undefined)?.replace(/\/$/, '') ?? '';
  return '';
}
export const setServerUrl = (u: string) => safeSet(LS_SERVER, u.trim() || null);
export const needsServerConfig = () => isNativeShell() && !serverUrl();

export const token = () => safeGet(LS_TOKEN);
export const setToken = (t: string | null) => safeSet(LS_TOKEN, t);

export class ApiError extends Error {
  constructor(public status: number, message: string, public details?: string[]) {
    super(message);
  }
}

export async function api<T = any>(path: string, opts: { method?: string; body?: unknown; signal?: AbortSignal; raw?: boolean } = {}): Promise<T> {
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
