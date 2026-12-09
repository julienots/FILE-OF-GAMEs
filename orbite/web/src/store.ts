import { useSyncExternalStore } from 'react';
import type { Instrument } from '../../shared/types';
import { MarketStream, type StreamState } from './stream';
import { isLocalMode } from './api';
import { LocalStream } from './local/stream';

export interface QuoteView {
  instrumentId: string;
  last: string | null;
  bid: string | null;
  ask: string | null;
  indicative: string | null;
  open24h?: string | null;
  prevClose?: string | null;
  volume?: string | null;
  quoteTime: string;
  receivedAt: string;
  status: 'DIRECT' | 'DIFFERE' | 'FIN_DE_JOURNEE' | 'SIMULATION' | 'INDISPONIBLE';
  provider: string;
  freshness: 'fresh' | 'stale' | 'interrupted' | 'closed_market' | 'no_data';
  session: any;
  lastActivityAt: string | null;
}

type Listener = () => void;

/** Magasin des cotations temps réel, alimenté par le flux SSE ; rendu limité par requestAnimationFrame. */
class QuoteStore {
  quotes = new Map<string, QuoteView>();
  candles = new Map<string, any>();
  providers: any[] = [];
  state: StreamState = 'connecting';
  stateInfo = '';
  lastResync: { at: string; reason: string } | null = null;
  alerts: any[] = [];
  orderVersion = 0;
  private listeners = new Set<Listener>();
  private scheduled = false;
  private version = 0;
  private stream: MarketStream | LocalStream | null = null;
  private wanted = new Map<string, number>();
  instruments = new Map<string, Instrument>();

  start(throttle: number) {
    if (this.stream) return;
    this.stream = new (isLocalMode() ? LocalStream : MarketStream)(
      {
        onState: (s, info) => {
          this.state = s;
          this.stateInfo = info ?? '';
          this.bump();
        },
        onEvent: (type, data) => {
          if (type === 'snapshot') {
            for (const q of data.quotes) if (q) this.quotes.set(q.instrumentId, q);
            this.providers = data.providers;
            if (data.reason && data.reason !== 'Connexion') this.lastResync = { at: new Date().toISOString(), reason: data.reason };
          } else if (type === 'quote') this.quotes.set(data.instrumentId, data);
          else if (type === 'candle') this.candles.set(data.instrumentId, data);
          else if (type === 'provider') this.providers = [...this.providers.filter((p) => p.id !== data.id), data];
          else if (type === 'resync') {
            this.lastResync = { at: new Date().toISOString(), reason: data.reason };
            window.dispatchEvent(new CustomEvent('orbite:resync', { detail: data }));
          } else if (type === 'alert') {
            this.alerts = [data, ...this.alerts].slice(0, 20);
            window.dispatchEvent(new CustomEvent('orbite:alert', { detail: data }));
          } else if (type === 'order') {
            this.orderVersion++;
            window.dispatchEvent(new CustomEvent('orbite:order', { detail: data }));
          }
          this.bump();
        },
      },
      throttle,
    );
    this.sync();
  }

  stop() {
    this.stream?.close();
    this.stream = null;
  }

  /** Les écrans déclarent les instruments à suivre ; un seul flux agrège l'ensemble. */
  want(ids: string[]): () => void {
    for (const id of ids) this.wanted.set(id, (this.wanted.get(id) ?? 0) + 1);
    this.sync();
    return () => {
      for (const id of ids) {
        const n = (this.wanted.get(id) ?? 1) - 1;
        if (n <= 0) this.wanted.delete(id);
        else this.wanted.set(id, n);
      }
      this.sync();
    };
  }

  private syncTimer: number | null = null;
  private sync() {
    if (this.syncTimer) clearTimeout(this.syncTimer);
    this.syncTimer = window.setTimeout(() => this.stream?.setIds([...this.wanted.keys()]), 150);
  }

  private bump() {
    if (this.scheduled) return;
    this.scheduled = true;
    requestAnimationFrame(() => {
      this.scheduled = false;
      this.version++;
      this.listeners.forEach((l) => l());
    });
  }

  subscribe = (l: Listener) => {
    this.listeners.add(l);
    return () => this.listeners.delete(l);
  };
  getVersion = () => this.version;
}

export const store = new QuoteStore();
export const useStore = () => {
  useSyncExternalStore(store.subscribe, store.getVersion);
  return store;
};
export const useQuote = (id: string | null | undefined) => {
  useSyncExternalStore(store.subscribe, store.getVersion);
  return id ? store.quotes.get(id) ?? null : null;
};
