import { EventEmitter } from 'node:events';
import type { Candle, Freshness, Instrument, ProviderInfo, SessionState, StreamEnvelope } from '../shared/types';
import { computeFreshness } from '../shared/freshness';
import { sessionState } from '../shared/sessions';
import type { Catalog } from './catalog';
import type { LiveQuote, MarketProvider, ProviderSink } from './providers/types';

export interface QuoteView extends LiveQuote {
  freshness: Freshness;
  session: SessionState;
  lastActivityAt: string | null;
}

const RING = 5000;
const UNSUB_GRACE_MS = 30_000;
const STREAMING = new Set(['coinbase', 'simulation']);

/**
 * MarketHub : point unique entre les fournisseurs et les consommateurs (clients SSE, moteurs
 * d'alertes et d'ordres). Un abonnement amont par instrument, partagé (comptage de références).
 * Chaque événement reçoit un numéro de séquence global ; un tampon circulaire permet aux clients
 * de reprendre après une coupure (Last-Event-ID) ou d'être resynchronisés par un instantané.
 */
export class MarketHub extends EventEmitter {
  private providers = new Map<string, MarketProvider>();
  private latest = new Map<string, LiveQuote>();
  private activity = new Map<string, number>();
  private lastFresh = new Map<string, string>();
  private live1m = new Map<string, Candle>();
  private refs = new Map<string, Set<string>>();
  private unsubTimers = new Map<string, NodeJS.Timeout>();
  private providerInfo = new Map<string, ProviderInfo>();
  private ring: (StreamEnvelope & { instrumentId?: string })[] = [];
  private seq = 0;
  private freshTimer: NodeJS.Timeout | null = null;
  now = () => Date.now();

  constructor(private catalog: Catalog) {
    super();
    this.setMaxListeners(1000);
  }

  addProvider(p: MarketProvider) {
    this.providers.set(p.id, p);
    this.providerInfo.set(p.id, p.info());
    const sink: ProviderSink = {
      quote: (q) => this.onQuote(q),
      activity: (id, at) => {
        this.activity.set(id, at);
      },
      status: (info) => {
        const prev = this.providerInfo.get(info.id);
        this.providerInfo.set(info.id, info);
        if (!prev || prev.connected !== info.connected || prev.error !== info.error) this.publish('provider', info);
        this.checkFreshness();
      },
      gap: (ids, reason) => this.publish('resync', { instrumentIds: ids, reason }),
    };
    p.start(sink);
  }

  provider(id: string) {
    return this.providers.get(id) ?? null;
  }

  providers_() {
    return [...this.providers.values()];
  }

  providerInfos(): ProviderInfo[] {
    return [...this.providers.values()].map((p) => p.info());
  }

  start() {
    if (!this.freshTimer) this.freshTimer = setInterval(() => this.checkFreshness(), 2000);
  }

  stop() {
    if (this.freshTimer) clearInterval(this.freshTimer);
    this.freshTimer = null;
    for (const t of this.unsubTimers.values()) clearTimeout(t);
    for (const p of this.providers.values()) p.stop();
  }

  // ------------------------------------------------------------------ abonnements partagés
  acquire(consumer: string, ids: string[]) {
    const toSub: Instrument[] = [];
    for (const id of ids) {
      const inst = this.catalog.get(id);
      if (!inst) continue;
      let set = this.refs.get(id);
      if (!set) this.refs.set(id, (set = new Set()));
      const t = this.unsubTimers.get(id);
      if (t) {
        clearTimeout(t);
        this.unsubTimers.delete(id);
      }
      if (set.size === 0 && !this.isUpstream(id)) toSub.push(inst);
      set.add(consumer);
    }
    this.groupByProvider(toSub, (p, list) => {
      list.forEach((i) => this.upstream.add(i.id));
      p.subscribe(list);
    });
  }

  release(consumer: string, ids?: string[]) {
    const list = ids ?? [...this.refs.keys()];
    for (const id of list) {
      const set = this.refs.get(id);
      if (!set || !set.delete(consumer) || set.size > 0) continue;
      // Délai de grâce : évite de couper/rouvrir l'abonnement amont lors d'un changement d'écran.
      this.unsubTimers.set(
        id,
        setTimeout(() => {
          this.unsubTimers.delete(id);
          if ((this.refs.get(id)?.size ?? 0) > 0) return;
          const inst = this.catalog.get(id);
          if (inst) this.providers.get(inst.provider)?.unsubscribe([inst]);
          this.upstream.delete(id);
        }, UNSUB_GRACE_MS),
      );
    }
  }

  private upstream = new Set<string>();
  private isUpstream(id: string) {
    return this.upstream.has(id);
  }

  subscriberCount(id: string) {
    return this.refs.get(id)?.size ?? 0;
  }
  upstreamCount() {
    return this.upstream.size;
  }

  private groupByProvider(list: Instrument[], fn: (p: MarketProvider, l: Instrument[]) => void) {
    const by = new Map<string, Instrument[]>();
    for (const i of list) (by.get(i.provider) ?? by.set(i.provider, []).get(i.provider)!).push(i);
    for (const [pid, l] of by) {
      const p = this.providers.get(pid);
      if (p) fn(p, l);
    }
  }

  // ------------------------------------------------------------------ données
  private onQuote(q: LiveQuote) {
    const prev = this.latest.get(q.instrumentId);
    // Un même événement fournisseur reçu deux fois (ex. ticker WS + instantané REST) n'est publié qu'une fois.
    if (prev && q.eventId && prev.eventId === q.eventId) return;
    // Rejet des cotations plus anciennes que celle déjà connue (désordre).
    if (prev && Date.parse(q.quoteTime) < Date.parse(prev.quoteTime)) return;
    this.latest.set(q.instrumentId, q);
    this.activity.set(q.instrumentId, this.now());
    const view = this.view(q.instrumentId)!;
    this.lastFresh.set(q.instrumentId, view.freshness);
    this.publish('quote', view, q.instrumentId);
    this.emit('quote', view);
    if (STREAMING.has(q.provider)) this.updateLiveCandle(q);
  }

  private updateLiveCandle(q: LiveQuote) {
    const px = Number(q.last ?? q.indicative);
    if (!isFinite(px)) return;
    const t = Math.floor(Date.parse(q.quoteTime) / 60000) * 60;
    // Coinbase : volume = somme des tailles des transactions reçues par WebSocket (un instantané REST
    // n'ajoute rien). Simulation : pas de volume.
    const size = q.tradeSize != null ? Number(q.tradeSize) : q.provider === 'coinbase' ? 0 : null;
    let c = this.live1m.get(q.instrumentId);
    if (!c || c.t !== t) {
      if (c && c.t > t) return;
      c = { t, o: px, h: px, l: px, c: px, v: size };
      this.live1m.set(q.instrumentId, c);
    } else {
      c.h = Math.max(c.h, px);
      c.l = Math.min(c.l, px);
      c.c = px;
      c.v = c.v == null || size == null ? null : c.v + size;
    }
    this.publish('candle', { instrumentId: q.instrumentId, timeframe: '1m', candle: { ...c }, volumeSource: size == null ? null : 'taille des transactions reçues' }, q.instrumentId);
  }

  view(id: string): QuoteView | null {
    const inst = this.catalog.get(id);
    const q = this.latest.get(id);
    if (!inst) return null;
    const p = this.providers.get(inst.provider);
    const info = this.providerInfo.get(inst.provider);
    const session = sessionState(inst.sessionTemplate, new Date(this.now()));
    const act = this.activity.get(id) ?? null;
    const freshness = computeFreshness({
      lastActivityMs: act,
      nowMs: this.now(),
      session,
      staleAfterMs: p ? p.staleAfterMs(inst) : 60_000,
      providerConnected: info?.connected ?? false,
      extendedHours: p?.extendedHours,
    });
    const base: LiveQuote = q ?? {
      instrumentId: id,
      last: null,
      bid: null,
      ask: null,
      indicative: null,
      quoteTime: new Date(0).toISOString(),
      receivedAt: new Date(0).toISOString(),
      status: 'INDISPONIBLE',
      provider: inst.provider,
    };
    return { ...base, status: q ? base.status : 'INDISPONIBLE', freshness, session, lastActivityAt: act ? new Date(act).toISOString() : null };
  }

  liveCandle(id: string) {
    return this.live1m.get(id) ?? null;
  }

  checkFreshness() {
    for (const id of this.refs.keys()) {
      if (!this.subscriberCount(id)) continue;
      const v = this.view(id);
      if (!v) continue;
      if (this.lastFresh.get(id) !== v.freshness) {
        this.lastFresh.set(id, v.freshness);
        this.publish('quote', v, id);
        this.emit('freshness', v);
      }
    }
  }

  // ------------------------------------------------------------------ bus d'événements séquencé
  publish(type: StreamEnvelope['type'], data: unknown, instrumentId?: string) {
    const env = { seq: ++this.seq, type, data, instrumentId };
    this.ring.push(env);
    if (this.ring.length > RING) this.ring.splice(0, this.ring.length - RING);
    this.emit('event', env);
    return env;
  }

  currentSeq() {
    return this.seq;
  }

  /** Événements depuis `afterSeq` ; null si le tampon ne les contient plus (→ instantané complet). */
  since(afterSeq: number): (StreamEnvelope & { instrumentId?: string })[] | null {
    if (afterSeq >= this.seq) return [];
    const first = this.ring[0]?.seq ?? this.seq + 1;
    if (afterSeq + 1 < first) return null;
    return this.ring.filter((e) => e.seq > afterSeq);
  }

  /** Test/dev : injecte une cotation comme si elle venait d'un fournisseur. */
  ingest(q: LiveQuote) {
    this.onQuote(q);
  }
}
