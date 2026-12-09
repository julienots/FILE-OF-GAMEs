import WebSocket from 'ws';
import type { Candle, Instrument, ProviderInfo, Timeframe, CandleSeries } from '../../shared/types';
import { aggregate, bucketFixed, bucketMonth, bucketWeek, fetchJson, ProviderError, type LiveQuote, type MarketProvider, type ProviderSink } from './types';

/**
 * Coinbase Exchange — données de marché publiques (sans clé).
 * Docs vérifiées (2026-12-09) :
 *  - WS  wss://ws-feed.exchange.coinbase.com, canaux `ticker` et `heartbeat` non marqués « authentification requise ».
 *    Abonnement obligatoire dans les 5 s. Numéros de séquence par produit : un saut > 1 = message perdu.
 *  - REST GET /products/{id}/candles : granularités 60, 300, 900, 3600, 21600, 86400 ; 300 bougies max/requête ;
 *    champs [time, low, high, open, close, volume] ; « Historical rate data may be incomplete ».
 *  - Limite REST publique : 10 req/s par IP (rafales 15).
 * Les cotations sont celles d'UNE plateforme (Coinbase Exchange), pas un prix agrégé.
 */
export class CoinbaseProvider implements MarketProvider {
  readonly id = 'coinbase';
  readonly name = 'Coinbase Exchange (flux public)';
  readonly extendedHours = true;
  private ws: WebSocket | null = null;
  private sink: ProviderSink | null = null;
  private subs = new Map<string, Instrument>(); // product_id → instrument
  private seq = new Map<string, number>();
  private connected = false;
  private lastMessageAt: number | null = null;
  private error: string | null = null;
  private backoff = 1000;
  private stopped = false;
  private reconnectTimer: NodeJS.Timeout | null = null;
  private watchdog: NodeJS.Timeout | null = null;
  reconnects = 0;
  gapsDetected = 0;

  constructor(private cfg: { wsUrl: string; restUrl: string }) {}

  info(): ProviderInfo {
    return {
      id: this.id,
      name: this.name,
      configured: true,
      connected: this.connected,
      status: this.connected ? 'DIRECT' : 'INDISPONIBLE',
      lastMessageAt: this.lastMessageAt ? new Date(this.lastMessageAt).toISOString() : null,
      error: this.error,
      docs: 'https://docs.cdp.coinbase.com/exchange/websocket-feed/overview',
      notes: 'Paires d’une plateforme précise (Coinbase Exchange). Canal ticker : dernier prix négocié, meilleur bid/ask, volume 24 h. Aucun carnet complet affiché.',
    };
  }

  start(sink: ProviderSink) {
    this.sink = sink;
    this.stopped = false;
    if (this.subs.size) this.connect();
  }

  stop() {
    this.stopped = true;
    if (this.reconnectTimer) clearTimeout(this.reconnectTimer);
    if (this.watchdog) clearInterval(this.watchdog);
    this.ws?.removeAllListeners();
    this.ws?.terminate();
    this.ws = null;
    this.connected = false;
  }

  staleAfterMs() {
    return 15_000; // heartbeat attendu chaque seconde
  }

  private emitStatus() {
    this.sink?.status(this.info());
  }

  private connect() {
    if (this.stopped || this.ws) return;
    const ws = new WebSocket(this.cfg.wsUrl);
    this.ws = ws;
    ws.on('open', () => {
      this.connected = true;
      this.error = null;
      this.backoff = 1000;
      this.seq.clear();
      this.sendSubscribe([...this.subs.keys()], 'subscribe');
      this.emitStatus();
      // Resynchronisation après (re)connexion : instantané REST pour chaque produit.
      void this.resyncAll('connexion établie');
    });
    ws.on('message', (raw) => this.onMessage(raw.toString()));
    ws.on('error', (e) => {
      this.error = `WebSocket : ${e.message}`;
    });
    ws.on('close', () => {
      this.ws = null;
      const was = this.connected;
      this.connected = false;
      if (!this.error) this.error = 'Connexion fermée';
      if (was) this.emitStatus();
      this.scheduleReconnect();
    });
    if (!this.watchdog) {
      // Aucun message depuis 10 s alors que des produits sont suivis : on force une reconnexion.
      this.watchdog = setInterval(() => {
        if (this.connected && this.subs.size && this.lastMessageAt && Date.now() - this.lastMessageAt > 10_000) {
          this.error = 'Aucun message depuis 10 s';
          this.ws?.terminate();
        }
      }, 2000);
    }
  }

  private scheduleReconnect() {
    if (this.stopped || this.reconnectTimer || !this.subs.size) return;
    const delay = this.backoff;
    this.backoff = Math.min(this.backoff * 2, 30_000);
    this.reconnectTimer = setTimeout(() => {
      this.reconnectTimer = null;
      this.reconnects++;
      this.connect();
    }, delay);
  }

  private sendSubscribe(ids: string[], type: 'subscribe' | 'unsubscribe') {
    if (!ids.length || !this.ws || this.ws.readyState !== WebSocket.OPEN) return;
    this.ws.send(JSON.stringify({ type, product_ids: ids, channels: ['ticker', 'heartbeat'] }));
  }

  private checkSeq(productId: string, seq: number | undefined): boolean {
    // Renvoie false pour un message en double ou hors d'ordre (séquence ≤ dernière vue).
    // NB : la séquence Coinbase couvre tous les messages du produit (y compris des canaux non suivis),
    // un saut sur ticker n'est donc pas à lui seul une preuve de perte.
    if (typeof seq !== 'number') return true;
    const prev = this.seq.get(productId);
    if (prev != null && seq <= prev) return false;
    this.seq.set(productId, seq);
    return true;
  }

  private lastResync = new Map<string, number>();

  private lastTradeId = new Map<string, number>();

  private onMessage(text: string) {
    this.lastMessageAt = Date.now();
    let m: any;
    try {
      m = JSON.parse(text);
    } catch {
      return;
    }
    const inst = m.product_id ? this.subs.get(m.product_id) : undefined;
    if (m.type === 'ticker' && inst) {
      if (!this.checkSeq(m.product_id, m.sequence)) return;
      if (typeof m.trade_id === 'number') this.lastTradeId.set(m.product_id, m.trade_id);
      this.sink?.quote(this.toQuote(inst, m));
    } else if (m.type === 'heartbeat' && inst) {
      // Le heartbeat porte last_trade_id : s'il dépasse le dernier trade reçu, des ticks ont été perdus.
      const seen = this.lastTradeId.get(m.product_id);
      // Le ticker peut regrouper plusieurs transactions : on vérifie par un instantané REST, au plus
      // une fois toutes les 30 s par produit (limite publique 10 req/s).
      if (typeof m.last_trade_id === 'number' && seen != null && m.last_trade_id > seen) {
        this.lastTradeId.set(m.product_id, m.last_trade_id);
        const last = this.lastResync.get(m.product_id) ?? 0;
        if (Date.now() - last > 30_000) {
          this.lastResync.set(m.product_id, Date.now());
          this.gapsDetected++;
          void this.snapshot(inst).then((q) => q && this.sink?.quote(q)).catch(() => {});
        }
      } else if (typeof m.last_trade_id === 'number' && seen == null) {
        this.lastTradeId.set(m.product_id, m.last_trade_id);
      }
      this.sink?.activity(inst.id, Date.now());
    } else if (m.type === 'error') {
      this.error = `Coinbase : ${m.message ?? 'erreur'} ${m.reason ?? ''}`.trim();
      this.emitStatus();
    }
  }

  private toQuote(inst: Instrument, m: any): LiveQuote {
    return {
      instrumentId: inst.id,
      last: m.price ?? null,
      bid: m.best_bid ?? null,
      ask: m.best_ask ?? null,
      indicative: null,
      open24h: m.open_24h ?? null,
      prevClose: null,
      volume: m.volume_24h ?? null,
      quoteTime: m.time ?? new Date().toISOString(),
      receivedAt: new Date().toISOString(),
      status: 'DIRECT',
      provider: this.id,
      eventId: m.trade_id != null ? `trade:${m.trade_id}` : null,
      tradeSize: m.last_size ?? null,
    };
  }

  private async resync(inst: Instrument, reason: string) {
    const q = await this.snapshot(inst).catch(() => null);
    if (q) this.sink?.quote(q);
    this.sink?.gap([inst.id], reason);
  }

  private async resyncAll(reason: string) {
    for (const inst of this.subs.values()) await this.resync(inst, reason);
  }

  subscribe(list: Instrument[]) {
    const fresh = list.filter((i) => !this.subs.has(i.providerSymbol));
    for (const i of fresh) this.subs.set(i.providerSymbol, i);
    if (!fresh.length) return;
    if (!this.ws) this.connect();
    else this.sendSubscribe(fresh.map((i) => i.providerSymbol), 'subscribe');
  }

  unsubscribe(list: Instrument[]) {
    const ids = list.map((i) => i.providerSymbol).filter((p) => this.subs.delete(p));
    this.sendSubscribe(ids, 'unsubscribe');
    if (!this.subs.size) {
      this.ws?.close();
    }
  }

  forceDisconnect() {
    this.error = 'Coupure provoquée (outil de vérification)';
    this.ws?.terminate();
  }

  async snapshot(inst: Instrument): Promise<LiveQuote | null> {
    const t = await fetchJson(`${this.cfg.restUrl}/products/${encodeURIComponent(inst.providerSymbol)}/ticker`);
    return {
      instrumentId: inst.id,
      last: t.price ?? null,
      bid: t.bid ?? null,
      ask: t.ask ?? null,
      indicative: null,
      volume: t.volume ?? null,
      quoteTime: t.time ?? new Date().toISOString(),
      receivedAt: new Date().toISOString(),
      status: 'DIRECT',
      provider: this.id,
      eventId: t.trade_id != null ? `trade:${t.trade_id}` : null,
    };
  }

  async candles(inst: Instrument, tf: Timeframe, limit: number): Promise<CandleSeries> {
    const native: Record<string, number> = { '1m': 60, '5m': 300, '15m': 900, '1h': 3600, '4h': 3600, '1d': 86400, '1w': 86400, '1M': 86400 };
    const gran = native[tf];
    const factor = tf === '4h' ? 4 : tf === '1w' ? 7 : tf === '1M' ? 31 : 1;
    let need = Math.min(limit * factor, 1500);
    let end = Math.floor(Date.now() / 1000);
    const raw: Candle[] = [];
    for (let page = 0; page < 5 && need > 0; page++) {
      const n = Math.min(300, need);
      const start = end - n * gran;
      const url = `${this.cfg.restUrl}/products/${encodeURIComponent(inst.providerSymbol)}/candles?granularity=${gran}&start=${new Date(start * 1000).toISOString()}&end=${new Date(end * 1000).toISOString()}`;
      let rows: number[][];
      try {
        rows = await fetchJson(url);
      } catch (e) {
        throw new ProviderError(this.id, `Historique indisponible : ${(e as Error).message}`, (e as any).status);
      }
      if (!Array.isArray(rows) || !rows.length) break;
      for (const r of rows) raw.push({ t: r[0], l: r[1], h: r[2], o: r[3], c: r[4], v: r[5] ?? null });
      need -= n;
      end = start;
    }
    raw.sort((a, b) => a.t - b.t);
    const dedup = raw.filter((k, i) => i === 0 || k.t !== raw[i - 1].t);
    let candles = dedup;
    if (tf === '4h') candles = aggregate(dedup, bucketFixed(14400));
    if (tf === '1w') candles = aggregate(dedup, bucketWeek);
    if (tf === '1M') candles = aggregate(dedup, bucketMonth);
    return {
      instrumentId: inst.id,
      timeframe: tf,
      candles: candles.slice(-limit),
      adjusted: 'not_applicable',
      provider: this.id,
      status: 'DIRECT',
      note: 'Coinbase : aucune bougie publiée sur les intervalles sans transaction ; historique possiblement incomplet.',
    };
  }

  async catalog(): Promise<Instrument[]> {
    const rows: any[] = await fetchJson(`${this.cfg.restUrl}/products`);
    return rows
      .filter((p) => p.status === 'online' && !p.trading_disabled)
      .map((p) => {
        const dec = (s: string) => Math.max(0, (s.split('.')[1] ?? '').replace(/0+$/, '').length || (s.includes('.') ? s.split('.')[1].length : 0));
        return {
          id: `coinbase:${p.id}`,
          symbol: p.id,
          name: `${p.base_currency} / ${p.quote_currency}`,
          assetClass: 'crypto_pair' as const,
          venue: 'COINBASE',
          venueName: 'Coinbase Exchange',
          currency: p.quote_currency,
          provider: this.id,
          providerSymbol: p.id,
          priceDecimals: Math.min(dec(p.quote_increment), 10),
          quantityDecimals: Math.min(dec(p.base_increment), 10),
          timezone: 'UTC',
          sessionTemplate: 'CRYPTO_24_7',
          baseAsset: p.base_currency,
          quoteAsset: p.quote_currency,
          meta: { fx_stablecoin: !!p.fx_stablecoin },
        };
      });
  }
}
