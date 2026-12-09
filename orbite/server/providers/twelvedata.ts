import type { AssetClass, Candle, CandleSeries, DataStatus, Instrument, ProviderInfo, Timeframe } from '../../shared/types';
import { localToUtcSeconds } from '../../shared/sessions';
import { fetchJson, ProviderError, type LiveQuote, type MarketProvider, type ProviderSink } from './types';
import { venueFor } from './venues';

/**
 * Twelve Data — REST (docs vérifiées 2026-12-09, https://twelvedata.com/docs ; /pricing).
 *  - /quote, /time_series : 1 crédit par symbole ; /symbol_search : 1 crédit.
 *  - Offre gratuite Basic : 8 crédits/min et 800/jour ; « Real-time US equities and ETFs, forex, crypto ».
 *    Basic n'est PAS licencié pour un usage commercial ni pour l'affichage à des tiers.
 *  - Temps réel non-US : offres Pro (EU) et supérieures ; places précises non confirmées → statut DIFFÉRÉ
 *    tant qu'une place n'est pas listée dans TWELVEDATA_REALTIME_EXCHANGES.
 *  - time_series : `adjust` = all | splits | dividends | none (défaut splits). ORBITE demande `splits`.
 *  - Clé « demo » : vérifiée manuellement le 2026-12-09 pour AAPL, QQQ, EUR/USD, BTC/USD uniquement.
 * Le flux est interrogé (polling) : la cotation n'est pas « streaming », l'intervalle est affiché.
 */
export const DEMO_SYMBOLS = ['AAPL', 'QQQ', 'EUR/USD', 'BTC/USD'];

class CreditBucket {
  private used: number[] = [];
  constructor(private perMinute: number) {}
  available(now = Date.now()) {
    this.used = this.used.filter((t) => now - t < 60_000);
    return this.perMinute - this.used.length;
  }
  take(n = 1) {
    if (this.available() < n) return false;
    for (let i = 0; i < n; i++) this.used.push(Date.now());
    return true;
  }
}

export class TwelveDataProvider implements MarketProvider {
  readonly id = 'twelvedata';
  readonly name = 'Twelve Data (REST)';
  readonly extendedHours = false;
  private sink: ProviderSink | null = null;
  private subs = new Map<string, Instrument>();
  private timer: NodeJS.Timeout | null = null;
  private bucket: CreditBucket;
  private lastOk: number | null = null;
  private error: string | null = null;
  private connected = false;
  private rr = 0;
  private candleCache = new Map<string, { at: number; s: CandleSeries }>();
  readonly isDemo: boolean;
  private key: string;

  constructor(private cfg: { apiKey: string | null; creditsPerMinute: number; realtimeExchanges: string[]; restUrl: string }) {
    this.isDemo = !cfg.apiKey;
    this.key = cfg.apiKey ?? 'demo';
    // Garder ~25 % des crédits pour l'historique et la recherche.
    this.bucket = new CreditBucket(cfg.creditsPerMinute);
  }

  info(): ProviderInfo {
    return {
      id: this.id,
      name: this.name,
      configured: !this.isDemo,
      connected: this.connected,
      status: this.connected ? 'DIRECT' : 'INDISPONIBLE',
      lastMessageAt: this.lastOk ? new Date(this.lastOk).toISOString() : null,
      error: this.error,
      docs: 'https://twelvedata.com/docs',
      notes: this.isDemo
        ? 'Clé de démonstration officielle (apikey=demo) : seuls AAPL, QQQ, EUR/USD et BTC/USD répondent. Ajoutez TWELVEDATA_API_KEY pour élargir.'
        : `Clé configurée. Budget ${this.cfg.creditsPerMinute} crédits/min. Interrogation périodique, pas de streaming.`,
    };
  }

  /** Intervalle d'interrogation : chaque instrument suivi est rafraîchi au plus une fois par cycle. */
  pollIntervalMs() {
    const budget = Math.max(1, Math.floor(this.cfg.creditsPerMinute * 0.75));
    return Math.max(15_000, Math.ceil(60_000 / budget));
  }

  staleAfterMs() {
    // Un instrument sur N est interrogé à chaque cycle : âge maximal ≈ N × intervalle.
    return Math.max(this.subs.size, 1) * this.pollIntervalMs() * 2 + 30_000;
  }

  start(sink: ProviderSink) {
    this.sink = sink;
    if (!this.timer) this.timer = setInterval(() => void this.pollOne(), this.pollIntervalMs());
  }

  stop() {
    if (this.timer) clearInterval(this.timer);
    this.timer = null;
  }

  subscribe(list: Instrument[]) {
    for (const i of list) {
      if (this.subs.has(i.id)) continue;
      this.subs.set(i.id, i);
      void this.snapshot(i).then((q) => q && this.sink?.quote(q)).catch(() => {});
    }
  }

  unsubscribe(list: Instrument[]) {
    for (const i of list) this.subs.delete(i.id);
  }

  private async pollOne() {
    const all = [...this.subs.values()];
    if (!all.length) return;
    const inst = all[this.rr++ % all.length];
    try {
      const q = await this.snapshot(inst);
      if (q) this.sink?.quote(q);
    } catch {
      /* état déjà mis à jour dans request() */
    }
  }

  private statusFor(exchange: string | undefined): DataStatus {
    return this.cfg.realtimeExchanges.includes((exchange ?? '').toUpperCase()) ? 'DIRECT' : 'DIFFERE';
  }

  private async request(path: string, params: Record<string, string>, credits = 1): Promise<any> {
    if (!this.bucket.take(credits)) throw new ProviderError(this.id, 'Budget de crédits Twelve Data atteint pour cette minute');
    const qs = new URLSearchParams(params).toString();
    try {
      const body = await fetchJson(`${this.cfg.restUrl}${path}?${qs}`, { headers: { Authorization: `apikey ${this.key}` } });
      if (body && body.status === 'error') throw Object.assign(new Error(body.message ?? 'erreur'), { status: body.code });
      this.lastOk = Date.now();
      this.connected = true;
      this.error = null;
      this.sink?.status(this.info());
      return body;
    } catch (e) {
      const status = (e as any).status;
      this.error = status === 401 || status === 403 ? `Accès refusé (${status}) : ${(e as Error).message.slice(0, 160)}` : status === 429 ? 'Limite de débit fournisseur atteinte (429)' : `Erreur : ${(e as Error).message.slice(0, 160)}`;
      if (status !== 401 && status !== 403) this.connected = false; // un symbole hors droits ne coupe pas le flux
      this.sink?.status(this.info());
      throw new ProviderError(this.id, this.error, status);
    }
  }

  private symParams(i: Instrument): Record<string, string> {
    const p: Record<string, string> = { symbol: i.providerSymbol };
    if (i.venue && !['FOREX', 'CRYPTO'].includes(i.venue) && i.venue !== 'UNKNOWN') p.mic_code = i.venue;
    return p;
  }

  async snapshot(i: Instrument): Promise<LiveQuote | null> {
    const q = await this.request('/quote', this.symParams(i));
    const lastAt = q.last_quote_at ?? q.timestamp;
    const isFx = i.assetClass === 'fx';
    const price = q.close ?? null;
    return {
      instrumentId: i.id,
      // FX : pas de « dernier prix négocié » sur un marché de gré à gré → prix indicatif.
      last: isFx ? null : price,
      bid: null,
      ask: null,
      indicative: isFx ? price : null,
      open24h: q.open ?? null,
      prevClose: q.previous_close ?? null,
      volume: q.volume ?? null,
      quoteTime: lastAt ? new Date(lastAt * 1000).toISOString() : new Date().toISOString(),
      receivedAt: new Date().toISOString(),
      status: this.statusFor(q.exchange ?? i.venue),
      provider: this.id,
      eventId: `${i.providerSymbol}:${lastAt}:${price}`,
    };
  }

  async candles(i: Instrument, tf: Timeframe, limit: number): Promise<CandleSeries> {
    const key = `${i.id}|${tf}|${limit}`;
    const ttl = tf === '1m' ? 60_000 : 300_000;
    const hit = this.candleCache.get(key);
    if (hit && Date.now() - hit.at < ttl) return hit.s;
    const interval: Record<Timeframe, string> = { '1m': '1min', '5m': '5min', '15m': '15min', '1h': '1h', '4h': '4h', '1d': '1day', '1w': '1week', '1M': '1month' };
    const body = await this.request('/time_series', { ...this.symParams(i), interval: interval[tf], outputsize: String(Math.min(limit, 5000)), order: 'asc', adjust: 'splits', timezone: 'UTC' });
    // Horodatages demandés explicitement en UTC (le fuseau par défaut dépend du compte fournisseur).
    const tz = 'UTC';
    const candles: Candle[] = (body.values ?? []).map((v: any) => ({
      t: localToUtcSeconds(v.datetime, tz),
      o: Number(v.open),
      h: Number(v.high),
      l: Number(v.low),
      c: Number(v.close),
      v: v.volume != null && v.volume !== '' ? Number(v.volume) : null,
    }));
    candles.sort((a, b) => a.t - b.t);
    const s: CandleSeries = {
      instrumentId: i.id,
      timeframe: tf,
      candles,
      adjusted: i.assetClass === 'fx' || i.assetClass.startsWith('crypto') ? 'not_applicable' : 'adjusted',
      provider: this.id,
      status: this.statusFor(body.meta?.exchange ?? i.venue),
      note: i.assetClass === 'fx' || i.assetClass.startsWith('crypto') ? undefined : 'Cours ajustés des divisions d’actions (adjust=splits), non ajustés des dividendes.',
    };
    this.candleCache.set(key, { at: Date.now(), s });
    return s;
  }

  async search(q: string): Promise<Instrument[]> {
    const body = await this.request('/symbol_search', { symbol: q, outputsize: '30' });
    return (body.data ?? []).map((d: any) => toInstrument(d)).filter(Boolean) as Instrument[];
  }

  /** Instruments de démonstration vérifiés avec la clé « demo ». */
  demoCatalog(): Instrument[] {
    return [
      toInstrument({ symbol: 'AAPL', instrument_name: 'Apple Inc.', exchange: 'NASDAQ', mic_code: 'XNGS', exchange_timezone: 'America/New_York', instrument_type: 'Common Stock', currency: 'USD' })!,
      toInstrument({ symbol: 'QQQ', instrument_name: 'Invesco QQQ Trust, Series 1', exchange: 'NASDAQ', mic_code: 'XNMS', exchange_timezone: 'America/New_York', instrument_type: 'ETF', currency: 'USD' })!,
      toInstrument({ symbol: 'EUR/USD', instrument_name: 'Euro / Dollar US', exchange: 'FOREX', instrument_type: 'Physical Currency', currency: 'USD' })!,
      toInstrument({ symbol: 'BTC/USD', instrument_name: 'Bitcoin / Dollar US (source Twelve Data)', exchange: 'CRYPTO', instrument_type: 'Digital Currency', currency: 'USD' })!,
    ];
  }
}

function classify(type: string | undefined): AssetClass | null {
  const t = (type ?? '').toLowerCase();
  if (t.includes('etf')) return 'etf';
  if (t.includes('index')) return 'index';
  if (t.includes('physical currency')) return 'fx';
  if (t.includes('digital currency')) return 'crypto_aggregate';
  if (t.includes('stock') || t.includes('depositary') || t.includes('reit') || t.includes('preferred')) return 'equity';
  return null;
}

export function toInstrument(d: any): Instrument | null {
  const ac = classify(d.instrument_type);
  if (!ac) return null;
  if (ac === 'fx' || ac === 'crypto_aggregate') {
    const [base, quote] = String(d.symbol).split('/');
    return {
      id: `twelvedata:${d.symbol}`,
      symbol: d.symbol,
      name: d.instrument_name ?? d.symbol,
      assetClass: ac,
      venue: ac === 'fx' ? 'FOREX' : 'CRYPTO',
      venueName: ac === 'fx' ? 'Marché des changes (cotation indicative Twelve Data)' : 'Cotation crypto Twelve Data (plateforme source indiquée par le fournisseur)',
      currency: quote ?? d.currency ?? 'USD',
      provider: 'twelvedata',
      providerSymbol: d.symbol,
      priceDecimals: ac === 'fx' ? 5 : 2,
      quantityDecimals: ac === 'fx' ? 0 : 6,
      timezone: ac === 'fx' ? 'America/New_York' : 'UTC',
      sessionTemplate: ac === 'fx' ? 'FX_24_5' : 'CRYPTO_24_7',
      baseAsset: base ?? null,
      quoteAsset: quote ?? null,
    };
  }
  const v = venueFor(d.mic_code, d.exchange_timezone, d.exchange);
  return {
    id: `twelvedata:${d.symbol}:${v.mic}`,
    symbol: d.symbol,
    name: d.instrument_name ?? d.symbol,
    assetClass: ac,
    venue: v.mic,
    venueName: v.name,
    currency: d.currency ?? 'USD',
    provider: 'twelvedata',
    providerSymbol: d.symbol,
    priceDecimals: ac === 'index' ? 2 : d.currency === 'JPY' ? 0 : 2,
    quantityDecimals: 0,
    timezone: v.timezone,
    sessionTemplate: v.session,
    meta: { country: d.country ?? null, exchange: d.exchange ?? null, tradable: ac !== 'index' },
  };
}
