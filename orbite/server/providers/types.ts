import type { Candle, CandleSeries, Instrument, ProviderInfo, Quote, Timeframe } from '../../shared/types';

export interface LiveQuote extends Quote {
  tradeSize?: string | null;
}

export interface ProviderSink {
  quote(q: LiveQuote): void;
  /** Preuve de vie du flux pour un instrument (heartbeat fournisseur) sans nouveau prix. */
  activity(instrumentId: string, atMs: number): void;
  status(info: ProviderInfo): void;
  /** Le fournisseur a détecté une perte d'événements : les clients doivent se resynchroniser. */
  gap(instrumentIds: string[], reason: string): void;
}

export interface MarketProvider {
  readonly id: string;
  readonly name: string;
  readonly extendedHours: boolean;
  info(): ProviderInfo;
  start(sink: ProviderSink): void;
  stop(): void;
  subscribe(instruments: Instrument[]): void;
  unsubscribe(instruments: Instrument[]): void;
  /** Délai sans activité au-delà duquel la donnée est jugée obsolète pendant une séance active. */
  staleAfterMs(i: Instrument): number;
  candles(i: Instrument, tf: Timeframe, limit: number): Promise<CandleSeries>;
  snapshot(i: Instrument): Promise<LiveQuote | null>;
  search?(q: string): Promise<Instrument[]>;
  catalog?(): Promise<Instrument[]>;
  /** Outil de vérification : provoque une coupure du flux (ENABLE_DEV_TOOLS uniquement). */
  forceDisconnect?(): void;
}

export class ProviderError extends Error {
  constructor(
    public provider: string,
    message: string,
    public httpStatus?: number,
  ) {
    super(message);
  }
}

/** Agrège des bougies vers une unité supérieure (ex. 1h → 4h, 1d → 1w / 1M). */
export function aggregate(candles: Candle[], bucket: (t: number) => number): Candle[] {
  const out: Candle[] = [];
  for (const k of candles) {
    const b = bucket(k.t);
    const last = out[out.length - 1];
    if (last && last.t === b) {
      last.h = Math.max(last.h, k.h);
      last.l = Math.min(last.l, k.l);
      last.c = k.c;
      last.v = last.v == null || k.v == null ? null : last.v + k.v;
    } else out.push({ t: b, o: k.o, h: k.h, l: k.l, c: k.c, v: k.v });
  }
  return out;
}

export const bucketFixed = (sec: number) => (t: number) => Math.floor(t / sec) * sec;
export const bucketWeek = (t: number) => {
  const d = new Date(t * 1000);
  const dow = (d.getUTCDay() + 6) % 7; // lundi = 0
  return Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate() - dow) / 1000;
};
export const bucketMonth = (t: number) => {
  const d = new Date(t * 1000);
  return Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), 1) / 1000;
};

export async function fetchJson(url: string, init: RequestInit & { timeoutMs?: number } = {}): Promise<any> {
  const ctl = new AbortController();
  const timer = setTimeout(() => ctl.abort(), init.timeoutMs ?? 10000);
  try {
    const r = await fetch(url, { ...init, signal: ctl.signal, headers: { 'User-Agent': 'orbite/0.1', Accept: 'application/json', ...(init.headers ?? {}) } });
    const text = await r.text();
    let body: any = null;
    try {
      body = text ? JSON.parse(text) : null;
    } catch {
      body = { raw: text.slice(0, 200) };
    }
    if (!r.ok) {
      const err = new Error(body?.message ?? `HTTP ${r.status}`) as Error & { status?: number };
      err.status = r.status;
      throw err;
    }
    return body;
  } finally {
    clearTimeout(timer);
  }
}
