import type { Candle, CandleSeries, Instrument, ProviderInfo, Timeframe } from '../../shared/types';
import { TIMEFRAME_SECONDS } from '../../shared/types';
import type { LiveQuote, MarketProvider, ProviderSink } from './types';

/**
 * Fournisseur de SIMULATION. Toutes ses cotations portent le statut SIMULATION et des instruments
 * dont le symbole commence par « SIM- » sur la place « SIMULATION » : elles ne peuvent pas être
 * confondues avec une cotation réelle. Sert aux scénarios contrôlés (tests, démonstration hors ligne).
 */
export class DemoProvider implements MarketProvider {
  readonly id = 'simulation';
  readonly name = 'Générateur de simulation ORBITE';
  readonly extendedHours = true;
  private sink: ProviderSink | null = null;
  private subs = new Map<string, Instrument>();
  private timer: NodeJS.Timeout | null = null;
  private prices = new Map<string, number>();
  private n = 0;
  private paused = false;
  autoTick: boolean;

  constructor(opts: { autoTick?: boolean } = {}) {
    this.autoTick = opts.autoTick ?? true;
  }

  info(): ProviderInfo {
    return {
      id: this.id,
      name: this.name,
      configured: true,
      connected: !this.paused,
      status: 'SIMULATION',
      lastMessageAt: null,
      error: this.paused ? 'Coupure simulée' : null,
      docs: 'docs/SIMULATION.md',
      notes: 'Données générées (marche aléatoire). Jamais présentées comme une cotation réelle.',
    };
  }

  catalogSync(): Instrument[] {
    return [
      { id: 'simulation:SIM-ALPHA', symbol: 'SIM-ALPHA', name: 'Actif simulé Alpha', assetClass: 'equity', venue: 'SIMULATION', venueName: 'Simulation ORBITE', currency: 'USD', provider: this.id, providerSymbol: 'SIM-ALPHA', priceDecimals: 2, quantityDecimals: 4, timezone: 'UTC', sessionTemplate: 'CRYPTO_24_7' },
      { id: 'simulation:SIM-BETA', symbol: 'SIM-BETA', name: 'Actif simulé Bêta', assetClass: 'equity', venue: 'SIMULATION', venueName: 'Simulation ORBITE', currency: 'EUR', provider: this.id, providerSymbol: 'SIM-BETA', priceDecimals: 2, quantityDecimals: 4, timezone: 'UTC', sessionTemplate: 'CRYPTO_24_7' },
    ];
  }

  async catalog() {
    return this.catalogSync();
  }

  start(sink: ProviderSink) {
    this.sink = sink;
    if (this.autoTick && !this.timer) this.timer = setInterval(() => this.tickAll(), 1000);
  }
  stop() {
    if (this.timer) clearInterval(this.timer);
    this.timer = null;
  }
  staleAfterMs() {
    return 5000;
  }
  subscribe(list: Instrument[]) {
    for (const i of list) this.subs.set(i.id, i);
  }
  unsubscribe(list: Instrument[]) {
    for (const i of list) this.subs.delete(i.id);
  }

  private tickAll() {
    if (this.paused) return;
    for (const i of this.subs.values()) {
      const p = this.prices.get(i.id) ?? 100;
      const next = Math.max(1, p * (1 + (Math.random() - 0.5) * 0.002));
      this.push(i.id, next);
    }
  }

  /** Injecte une cotation contrôlée (tests / outils de vérification). */
  push(instrumentId: string, price: number, eventId?: string, timeMs = Date.now()) {
    if (this.paused) return;
    this.prices.set(instrumentId, price);
    const px = price.toFixed(2);
    const q: LiveQuote = {
      instrumentId,
      last: px,
      bid: (price - 0.01).toFixed(2),
      ask: (price + 0.01).toFixed(2),
      indicative: null,
      volume: null,
      quoteTime: new Date(timeMs).toISOString(),
      receivedAt: new Date().toISOString(),
      status: 'SIMULATION',
      provider: this.id,
      eventId: eventId ?? `sim:${++this.n}`,
      tradeSize: null,
    };
    this.sink?.quote(q);
  }

  setPaused(p: boolean) {
    this.paused = p;
    this.sink?.status(this.info());
    if (!p) for (const id of this.subs.keys()) this.sink?.gap([id], 'reprise après coupure simulée');
  }

  forceDisconnect() {
    this.setPaused(true);
    setTimeout(() => this.setPaused(false), 8000);
  }

  async snapshot(i: Instrument): Promise<LiveQuote | null> {
    const p = this.prices.get(i.id);
    if (p == null) return null;
    return { instrumentId: i.id, last: p.toFixed(2), bid: null, ask: null, indicative: null, quoteTime: new Date().toISOString(), receivedAt: new Date().toISOString(), status: 'SIMULATION', provider: this.id };
  }

  /** Historique déterministe (graine = symbole) pour les replays et backtests de démonstration. */
  async candles(i: Instrument, tf: Timeframe, limit: number): Promise<CandleSeries> {
    const step = TIMEFRAME_SECONDS[tf];
    const end = Math.floor(Date.now() / 1000 / step) * step;
    let seed = [...i.symbol].reduce((a, c) => a * 31 + c.charCodeAt(0), 7) >>> 0;
    const rnd = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 2 ** 32);
    let p = 100;
    const out: Candle[] = [];
    for (let k = limit - 1; k >= 0; k--) {
      const o = p;
      const c = Math.max(1, o * (1 + (rnd() - 0.5) * 0.03 + 0.0005));
      const h = Math.max(o, c) * (1 + rnd() * 0.01);
      const l = Math.min(o, c) * (1 - rnd() * 0.01);
      out.push({ t: end - k * step, o: +o.toFixed(2), h: +h.toFixed(2), l: +l.toFixed(2), c: +c.toFixed(2), v: Math.round(1000 + rnd() * 9000) });
      p = c;
    }
    // Raccord avec le cours simulé courant : l'historique se termine au dernier prix diffusé,
    // sinon le cours simulé repart de la dernière clôture générée (pas de saut artificiel).
    const live = this.prices.get(i.id);
    const last = out[out.length - 1]?.c;
    if (live != null && last) {
      const f = live / last;
      for (const k of out) {
        k.o = +(k.o * f).toFixed(2);
        k.h = +(k.h * f).toFixed(2);
        k.l = +(k.l * f).toFixed(2);
        k.c = +(k.c * f).toFixed(2);
      }
    } else if (last) this.prices.set(i.id, last);
    return { instrumentId: i.id, timeframe: tf, candles: out, adjusted: 'not_applicable', provider: this.id, status: 'SIMULATION', note: 'Historique généré : SIMULATION.' };
  }
}
