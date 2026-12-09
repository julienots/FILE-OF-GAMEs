import type { AssetClass, Candle, CandleSeries, Instrument, ProviderInfo, Timeframe } from '../../shared/types';
import { aggregate, bucketFixed, fetchJson, ProviderError, type LiveQuote, type MarketProvider, type ProviderSink } from './types';

/**
 * Yahoo Finance — API publique NON OFFICIELLE (/v8/finance/chart, /v1/finance/search), sans clé.
 * Vérifiée le 2026-12-09 symbole par symbole (docs/results/yahoo-verification-20261209.txt) :
 * futures de matières premières et d'indices, indices mondiaux, rendements du Trésor US,
 * actions européennes et asiatiques, devises.
 *  - Aucune garantie de service ni de licence : usage personnel. L'API peut changer sans préavis.
 *  - Délai non publié par l'API et variable selon la place (souvent 10 à 20 min pour les futures et
 *    certaines bourses) → statut DIFFÉRÉ systématique, jamais DIRECT.
 *  - Futures : contrat de référence « continu » de Yahoo (échéance proche, roulement géré par Yahoo).
 *  - Prix en cents (USX) ou pence (GBp) convertis en USD / GBP (÷ 100) pour le portefeuille.
 * Interrogation périodique d'un instrument suivi à la fois (pas de streaming), file unique, pause
 * automatique sur 429. ORBITE s'identifie comme tel (User-Agent « orbite ») et ne contourne aucune limite.
 */
const BASE = 'https://query1.finance.yahoo.com';
/** Cadence volontairement basse : une requête à la fois, espacées, aucune rafale. */
const POLL_MS = 4000;
const MIN_GAP_MS = 1500;
/** Pause après un refus « trop de requêtes » (429) : 2 min, doublée à chaque refus, 30 min au plus. */
const BACKOFF_START_MS = 120_000;
const BACKOFF_MAX_MS = 30 * 60_000;

type Def = [symbol: string, name: string, cls: AssetClass, session: string, extra?: Record<string, unknown>];
const FUT = (s: string, n: string, session: string, underlying: string): Def => [s, n, 'future', session, { underlying, contract: 'continu (échéance proche, roulement Yahoo)', tradable: true }];
const IDX = (s: string, n: string, session: string): Def => [s, n, 'index', session, { tradable: false }];

/** Catalogue vérifié : chaque symbole a répondu avec une cotation le 2026-12-09. */
export const YAHOO_CATALOG: Def[] = [
  // Métaux
  FUT('GC=F', 'Or (future COMEX)', 'CME_GLOBEX', 'Or'),
  FUT('SI=F', 'Argent (future COMEX)', 'CME_GLOBEX', 'Argent'),
  FUT('PL=F', 'Platine (future NYMEX)', 'CME_GLOBEX', 'Platine'),
  FUT('PA=F', 'Palladium (future NYMEX)', 'CME_GLOBEX', 'Palladium'),
  FUT('HG=F', 'Cuivre (future COMEX)', 'CME_GLOBEX', 'Cuivre'),
  // Énergie
  FUT('CL=F', 'Pétrole WTI (future NYMEX)', 'CME_GLOBEX', 'Pétrole WTI'),
  FUT('BZ=F', 'Pétrole Brent (future NYMEX)', 'CME_GLOBEX', 'Pétrole Brent'),
  FUT('NG=F', 'Gaz naturel (future NYMEX)', 'CME_GLOBEX', 'Gaz naturel Henry Hub'),
  FUT('RB=F', 'Essence RBOB (future NYMEX)', 'CME_GLOBEX', 'Essence RBOB'),
  FUT('HO=F', 'Fioul domestique (future NYMEX)', 'CME_GLOBEX', 'Fioul'),
  // Agriculture
  FUT('ZW=F', 'Blé (future CBOT)', 'CBOT_GRAINS', 'Blé SRW'),
  FUT('ZC=F', 'Maïs (future CBOT)', 'CBOT_GRAINS', 'Maïs'),
  FUT('ZS=F', 'Soja (future CBOT)', 'CBOT_GRAINS', 'Soja'),
  FUT('KC=F', 'Café arabica (future ICE)', 'ICE_SOFTS', 'Café'),
  FUT('SB=F', 'Sucre n°11 (future ICE)', 'ICE_SOFTS', 'Sucre'),
  FUT('CC=F', 'Cacao (future ICE)', 'ICE_SOFTS', 'Cacao'),
  // Futures sur indices
  FUT('ES=F', 'E-mini S&P 500 (future CME)', 'CME_GLOBEX', 'S&P 500'),
  FUT('NQ=F', 'E-mini Nasdaq 100 (future CME)', 'CME_GLOBEX', 'Nasdaq 100'),
  FUT('YM=F', 'Mini Dow Jones (future CBOT)', 'CME_GLOBEX', 'Dow Jones'),
  // Indices
  IDX('^FCHI', 'CAC 40', 'EURONEXT'),
  IDX('^GDAXI', 'DAX', 'XETRA'),
  IDX('^STOXX50E', 'Euro Stoxx 50', 'XETRA'),
  IDX('^FTSE', 'FTSE 100', 'LSE'),
  IDX('^AEX', 'AEX', 'EURONEXT'),
  IDX('^IBEX', 'IBEX 35', 'BME'),
  IDX('FTSEMIB.MI', 'FTSE MIB', 'BORSA_IT'),
  IDX('^SSMI', 'SMI', 'SIX'),
  IDX('^GSPC', 'S&P 500', 'US_EQUITY'),
  IDX('^IXIC', 'Nasdaq Composite', 'US_EQUITY'),
  IDX('^DJI', 'Dow Jones Industrial Average', 'US_EQUITY'),
  IDX('^RUT', 'Russell 2000', 'US_EQUITY'),
  IDX('^VIX', 'VIX (volatilité implicite S&P 500)', 'US_EQUITY'),
  IDX('^N225', 'Nikkei 225', 'TSE'),
  IDX('^HSI', 'Hang Seng', 'HKEX'),
  IDX('000001.SS', 'SSE Composite (Shanghai)', 'SSE'),
  IDX('^BSESN', 'Sensex (Bombay)', 'BSE_IN'),
  IDX('^KS11', 'KOSPI (Séoul)', 'KRX'),
  IDX('^AXJO', 'S&P/ASX 200 (Sydney)', 'ASX'),
  IDX('^GSPTSE', 'S&P/TSX (Toronto)', 'TSX'),
  IDX('^BVSP', 'Ibovespa (São Paulo)', 'B3'),
  // Taux (rendements en %)
  ['^IRX', 'Rendement bon du Trésor US 13 semaines (%)', 'rate', 'US_EQUITY', { tradable: false, unit: '%' }],
  ['^FVX', 'Rendement Trésor US 5 ans (%)', 'rate', 'US_EQUITY', { tradable: false, unit: '%' }],
  ['^TNX', 'Rendement Trésor US 10 ans (%)', 'rate', 'US_EQUITY', { tradable: false, unit: '%' }],
  ['^TYX', 'Rendement Trésor US 30 ans (%)', 'rate', 'US_EQUITY', { tradable: false, unit: '%' }],
  // Actions Europe / Asie
  ['MC.PA', 'LVMH', 'equity', 'EURONEXT'],
  ['TTE.PA', 'TotalEnergies', 'equity', 'EURONEXT'],
  ['AIR.PA', 'Airbus', 'equity', 'EURONEXT'],
  ['OR.PA', "L'Oréal", 'equity', 'EURONEXT'],
  ['SAN.PA', 'Sanofi', 'equity', 'EURONEXT'],
  ['BNP.PA', 'BNP Paribas', 'equity', 'EURONEXT'],
  ['RMS.PA', 'Hermès', 'equity', 'EURONEXT'],
  ['SU.PA', 'Schneider Electric', 'equity', 'EURONEXT'],
  ['AI.PA', 'Air Liquide', 'equity', 'EURONEXT'],
  ['SAP.DE', 'SAP', 'equity', 'XETRA'],
  ['SIE.DE', 'Siemens', 'equity', 'XETRA'],
  ['ALV.DE', 'Allianz', 'equity', 'XETRA'],
  ['ASML.AS', 'ASML', 'equity', 'EURONEXT'],
  ['NESN.SW', 'Nestlé', 'equity', 'SIX'],
  ['NOVN.SW', 'Novartis', 'equity', 'SIX'],
  ['SHEL.L', 'Shell', 'equity', 'LSE'],
  ['AZN.L', 'AstraZeneca', 'equity', 'LSE'],
  ['HSBA.L', 'HSBC', 'equity', 'LSE'],
  ['7203.T', 'Toyota', 'equity', 'TSE'],
  ['6758.T', 'Sony', 'equity', 'TSE'],
  ['0700.HK', 'Tencent', 'equity', 'HKEX'],
  ['9988.HK', 'Alibaba (Hong Kong)', 'equity', 'HKEX'],
  // Devises (prix indicatifs)
  ['GBPUSD=X', 'Livre / Dollar US', 'fx', 'FX_24_5'],
  ['USDJPY=X', 'Dollar US / Yen', 'fx', 'FX_24_5'],
  ['USDCHF=X', 'Dollar US / Franc suisse', 'fx', 'FX_24_5'],
  ['EURGBP=X', 'Euro / Livre', 'fx', 'FX_24_5'],
  ['EURCHF=X', 'Euro / Franc suisse', 'fx', 'FX_24_5'],
  ['AUDUSD=X', 'Dollar australien / Dollar US', 'fx', 'FX_24_5'],
  ['USDCAD=X', 'Dollar US / Dollar canadien', 'fx', 'FX_24_5'],
];

/** Symboles lisibles (le code Yahoo reste dans le nom, donc cherchable). */
const LABEL: Record<string, string> = {
  'GC=F': 'OR', 'SI=F': 'ARGENT', 'PL=F': 'PLATINE', 'PA=F': 'PALLADIUM', 'HG=F': 'CUIVRE', 'CL=F': 'WTI', 'BZ=F': 'BRENT', 'NG=F': 'GAZ NAT',
  'RB=F': 'ESSENCE', 'HO=F': 'FIOUL', 'ZW=F': 'BLÉ', 'ZC=F': 'MAÏS', 'ZS=F': 'SOJA', 'KC=F': 'CAFÉ', 'SB=F': 'SUCRE', 'CC=F': 'CACAO',
  'ES=F': 'ES S&P 500', 'NQ=F': 'NQ NASDAQ 100', 'YM=F': 'YM DOW',
  '^FCHI': 'CAC 40', '^GDAXI': 'DAX', '^STOXX50E': 'EURO STOXX 50', '^FTSE': 'FTSE 100', '^AEX': 'AEX', '^IBEX': 'IBEX 35', 'FTSEMIB.MI': 'FTSE MIB',
  '^SSMI': 'SMI', '^GSPC': 'S&P 500', '^IXIC': 'NASDAQ', '^DJI': 'DOW JONES', '^RUT': 'RUSSELL 2000', '^VIX': 'VIX', '^N225': 'NIKKEI 225',
  '^HSI': 'HANG SENG', '000001.SS': 'SHANGHAI', '^BSESN': 'SENSEX', '^KS11': 'KOSPI', '^AXJO': 'ASX 200', '^GSPTSE': 'TSX', '^BVSP': 'IBOVESPA',
  '^IRX': 'US 3M', '^FVX': 'US 5A', '^TNX': 'US 10A', '^TYX': 'US 30A',
};

/** Place Yahoo (exchangeName) → MIC, libellé, fuseau, modèle d'horaires. */
const VENUES: Record<string, { mic: string; name: string; tz: string; session: string }> = {
  CMX: { mic: 'XCEC', name: 'COMEX (CME Group)', tz: 'America/New_York', session: 'CME_GLOBEX' },
  NYM: { mic: 'XNYM', name: 'NYMEX (CME Group)', tz: 'America/New_York', session: 'CME_GLOBEX' },
  CBT: { mic: 'XCBT', name: 'CBOT (CME Group)', tz: 'America/Chicago', session: 'CBOT_GRAINS' },
  CME: { mic: 'XCME', name: 'CME', tz: 'America/Chicago', session: 'CME_GLOBEX' },
  NYB: { mic: 'IFUS', name: 'ICE Futures US', tz: 'America/New_York', session: 'ICE_SOFTS' },
  PAR: { mic: 'XPAR', name: 'Euronext Paris', tz: 'Europe/Paris', session: 'EURONEXT' },
  AMS: { mic: 'XAMS', name: 'Euronext Amsterdam', tz: 'Europe/Amsterdam', session: 'EURONEXT' },
  GER: { mic: 'XETR', name: 'Xetra', tz: 'Europe/Berlin', session: 'XETRA' },
  LSE: { mic: 'XLON', name: 'London Stock Exchange', tz: 'Europe/London', session: 'LSE' },
  EBS: { mic: 'XSWX', name: 'SIX Swiss Exchange', tz: 'Europe/Zurich', session: 'SIX' },
  MCE: { mic: 'XMAD', name: 'Bolsa de Madrid', tz: 'Europe/Madrid', session: 'BME' },
  MIL: { mic: 'XMIL', name: 'Borsa Italiana', tz: 'Europe/Rome', session: 'BORSA_IT' },
  JPX: { mic: 'XTKS', name: 'Bourse de Tokyo', tz: 'Asia/Tokyo', session: 'TSE' },
  OSA: { mic: 'XOSE', name: 'Osaka Exchange', tz: 'Asia/Tokyo', session: 'TSE' },
  HKG: { mic: 'XHKG', name: 'Hong Kong Exchanges', tz: 'Asia/Hong_Kong', session: 'HKEX' },
  NMS: { mic: 'XNAS', name: 'Nasdaq', tz: 'America/New_York', session: 'US_EQUITY' },
  NGM: { mic: 'XNAS', name: 'Nasdaq', tz: 'America/New_York', session: 'US_EQUITY' },
  NYQ: { mic: 'XNYS', name: 'NYSE', tz: 'America/New_York', session: 'US_EQUITY' },
  PCX: { mic: 'ARCX', name: 'NYSE Arca', tz: 'America/New_York', session: 'US_EQUITY' },
  CCY: { mic: 'FOREX', name: 'Marché des changes (cotation indicative Yahoo)', tz: 'America/New_York', session: 'FX_24_5' },
};

const toUnits = (ccy: string | null | undefined): { currency: string; div: number } =>
  ccy === 'USX' ? { currency: 'USD', div: 100 } : ccy === 'GBp' || ccy === 'GBX' ? { currency: 'GBP', div: 100 } : ccy === 'ZAc' ? { currency: 'ZAR', div: 100 } : { currency: ccy || 'USD', div: 1 };

function decimalsFor(cls: AssetClass, price: number) {
  if (cls === 'fx') return price < 20 ? 5 : 3;
  if (cls === 'rate') return 3;
  return price < 10 ? 4 : 2;
}

export class YahooProvider implements MarketProvider {
  readonly id = 'yahoo';
  readonly name = 'Yahoo Finance (API publique non officielle)';
  readonly extendedHours = false;
  private sink: ProviderSink | null = null;
  private subs = new Map<string, Instrument>();
  private timer: ReturnType<typeof setInterval> | null = null;
  private rr = 0;
  private lastOk: number | null = null;
  private error: string | null = null;
  private connected = false;
  private candleCache = new Map<string, { at: number; s: CandleSeries }>();
  private fetched = new Set<string>();
  private chain: Promise<unknown> = Promise.resolve();
  private lastCallAt = 0;
  private pausedUntil = 0;
  private backoff = BACKOFF_START_MS;
  /** Injection pour les tests (aucun appel réseau). */
  constructor(private fetcher: (url: string) => Promise<any> = (url) => fetchJson(url, { timeoutMs: 12_000 })) {}

  info(): ProviderInfo {
    return {
      id: this.id,
      name: this.name,
      configured: true,
      connected: this.connected,
      status: this.connected ? 'DIFFERE' : 'INDISPONIBLE',
      lastMessageAt: this.lastOk ? new Date(this.lastOk).toISOString() : null,
      error: this.error,
      docs: 'https://finance.yahoo.com',
      notes: 'API non officielle, sans clé ni garantie, usage personnel. Cotations DIFFÉRÉES (délai variable selon la place). Interrogation périodique.',
    };
  }

  staleAfterMs() {
    return Math.max(this.subs.size, 1) * POLL_MS * 2 + 90_000;
  }

  /** Fin de la pause en cours (429), ou null. */
  pausedUntilMs() {
    return this.pausedUntil > Date.now() ? this.pausedUntil : null;
  }

  start(sink: ProviderSink) {
    this.sink = sink;
    if (!this.timer) this.timer = setInterval(() => void this.pollOne(), POLL_MS);
  }

  stop() {
    if (this.timer) clearInterval(this.timer);
    this.timer = null;
  }

  subscribe(list: Instrument[]) {
    // Pas de requête immédiate par instrument (rafale) : la boucle sert d'abord ceux jamais interrogés.
    for (const i of list) this.subs.set(i.id, i);
  }

  unsubscribe(list: Instrument[]) {
    for (const i of list) this.subs.delete(i.id);
  }

  private polling = false;
  private async pollOne() {
    const all = [...this.subs.values()];
    if (!all.length || this.polling || this.pausedUntilMs()) return;
    const inst = all.find((i) => !this.fetched.has(i.id)) ?? all[this.rr++ % all.length];
    this.polling = true;
    this.fetched.add(inst.id);
    try {
      const q = await this.snapshot(inst);
      if (q) this.sink?.quote(q);
    } catch {
      /* état mis à jour dans get() */
    } finally {
      this.polling = false;
    }
  }

  /** File unique : une requête à la fois, au moins MIN_GAP_MS entre deux appels. */
  private get(path: string): Promise<any> {
    const run = async () => {
      const paused = this.pausedUntilMs();
      if (paused) throw new ProviderError(this.id, `Yahoo a demandé une pause (trop de requêtes) : reprise vers ${new Date(paused).toLocaleTimeString('fr-FR', { hour: '2-digit', minute: '2-digit' })}`, 429);
      const wait = this.lastCallAt + MIN_GAP_MS - Date.now();
      if (wait > 0) await new Promise((r) => setTimeout(r, wait));
      this.lastCallAt = Date.now();
      try {
        const body = await this.fetcher(BASE + path);
        this.lastOk = Date.now();
        this.connected = true;
        this.error = null;
        this.backoff = BACKOFF_START_MS;
        this.sink?.status(this.info());
        return body;
      } catch (e) {
        const status = (e as any).status;
        if (status === 404) throw new ProviderError(this.id, 'Symbole inconnu de Yahoo', 404);
        if (status === 429) {
          this.pausedUntil = Date.now() + this.backoff;
          this.error = `Yahoo limite les requêtes (429) : pause de ${Math.round(this.backoff / 60_000)} min, reprise automatique`;
          this.backoff = Math.min(this.backoff * 2, BACKOFF_MAX_MS);
        } else this.error = `Erreur : ${(e as Error).message.slice(0, 160)}`;
        this.connected = false;
        this.sink?.status(this.info());
        throw new ProviderError(this.id, this.error, status);
      }
    };
    const p = this.chain.then(run, run);
    this.chain = p.catch(() => {});
    return p;
  }

  private chart(sym: string, interval: string, range: string) {
    return this.get(`/v8/finance/chart/${encodeURIComponent(sym)}?interval=${interval}&range=${range}&includePrePost=false`);
  }

  async snapshot(i: Instrument): Promise<LiveQuote | null> {
    const body = await this.chart(i.providerSymbol, '1d', '1d');
    const m = body?.chart?.result?.[0]?.meta;
    if (!m || m.regularMarketPrice == null) return null;
    const { div } = toUnits(m.currency);
    const px = String(m.regularMarketPrice / div);
    const isFx = i.assetClass === 'fx';
    const t = (m.regularMarketTime ?? Date.now() / 1000) * 1000;
    return {
      instrumentId: i.id,
      last: isFx ? null : px,
      bid: null,
      ask: null,
      indicative: isFx ? px : null,
      open24h: null,
      prevClose: m.chartPreviousClose != null ? String(m.chartPreviousClose / div) : m.previousClose != null ? String(m.previousClose / div) : null,
      volume: m.regularMarketVolume != null ? String(m.regularMarketVolume) : null,
      quoteTime: new Date(t).toISOString(),
      receivedAt: new Date().toISOString(),
      status: 'DIFFERE',
      provider: this.id,
      eventId: `${i.providerSymbol}:${m.regularMarketTime}:${m.regularMarketPrice}`,
    };
  }

  async candles(i: Instrument, tf: Timeframe, limit: number): Promise<CandleSeries> {
    const key = `${i.id}|${tf}|${limit}`;
    const hit = this.candleCache.get(key);
    if (hit && Date.now() - hit.at < (tf === '1m' ? 60_000 : 300_000)) return hit.s;
    // Profondeurs maximales acceptées par Yahoo selon l'intervalle.
    const plan: Record<Timeframe, [string, string]> = { '1m': ['1m', '5d'], '5m': ['5m', '1mo'], '15m': ['15m', '1mo'], '1h': ['60m', '6mo'], '4h': ['60m', '2y'], '1d': ['1d', '5y'], '1w': ['1wk', '10y'], '1M': ['1mo', 'max'] };
    const [interval, range] = plan[tf];
    const body = await this.chart(i.providerSymbol, interval, range);
    const r = body?.chart?.result?.[0];
    const { div } = toUnits(r?.meta?.currency);
    const ts: number[] = r?.timestamp ?? [];
    const q = r?.indicators?.quote?.[0] ?? {};
    let candles: Candle[] = [];
    for (let k = 0; k < ts.length; k++) {
      const [o, h, l, c] = [q.open?.[k], q.high?.[k], q.low?.[k], q.close?.[k]];
      if ([o, h, l, c].some((x) => x == null || !isFinite(x))) continue; // trous Yahoo : ignorés, jamais inventés
      candles.push({ t: ts[k], o: o / div, h: h / div, l: l / div, c: c / div, v: q.volume?.[k] ?? null });
    }
    if (tf === '4h') candles = aggregate(candles, bucketFixed(4 * 3600));
    candles = candles.slice(-limit);
    const s: CandleSeries = {
      instrumentId: i.id,
      timeframe: tf,
      candles,
      adjusted: i.assetClass === 'equity' || i.assetClass === 'etf' ? 'adjusted' : 'not_applicable',
      provider: this.id,
      status: 'DIFFERE',
      note:
        i.assetClass === 'future'
          ? 'Contrat continu Yahoo : l’historique enchaîne les échéances successives (sauts possibles aux roulements).'
          : i.assetClass === 'equity' || i.assetClass === 'etf'
            ? 'Cours ajustés des divisions, non ajustés des dividendes (Yahoo).'
            : undefined,
    };
    this.candleCache.set(key, { at: Date.now(), s });
    return s;
  }

  /** Recherche Yahoo : seuls les types et places modélisés sont retenus. */
  async search(q: string): Promise<Instrument[]> {
    const body = await this.get(`/v1/finance/search?q=${encodeURIComponent(q)}&quotesCount=20&newsCount=0`);
    const out: Instrument[] = [];
    for (const r of body?.quotes ?? []) {
      const cls: AssetClass | null = ({ EQUITY: 'equity', ETF: 'etf', INDEX: 'index', FUTURE: 'future', CURRENCY: 'fx' } as Record<string, AssetClass>)[r.quoteType] ?? null;
      const v = VENUES[r.exchange];
      if (!cls || !v || !r.symbol) continue;
      out.push(
        build(r.symbol, r.longname ?? r.shortname ?? r.symbol, cls, v.session, cls === 'index' ? { tradable: false } : cls === 'future' ? { contract: 'continu (échéance proche, roulement Yahoo)', tradable: true } : {}, {
          exchange: r.exchange,
          currency: null,
        }),
      );
    }
    return out;
  }

  async catalog(): Promise<Instrument[]> {
    return YAHOO_CATALOG.map(([s, n, cls, session, extra]) => build(s, n, cls, session, extra ?? {}));
  }
}

/** Devise et place connues du catalogue (vérifiées le 2026-12-09). */
const KNOWN: Record<string, { exchange: string; currency: string }> = Object.fromEntries(
  `GC=F CMX USD|SI=F CMX USD|PL=F NYM USD|PA=F NYM USD|HG=F CMX USD|CL=F NYM USD|BZ=F NYM USD|NG=F NYM USD|RB=F NYM USD|HO=F NYM USD|ZW=F CBT USX|ZC=F CBT USX|ZS=F CBT USX|KC=F NYB USX|SB=F NYB USX|CC=F NYB USD|ES=F CME USD|NQ=F CME USD|YM=F CBT USD|^FCHI PAR EUR|^GDAXI GER EUR|^STOXX50E STX EUR|^FTSE LSE GBP|^AEX AMS EUR|^IBEX MCE EUR|FTSEMIB.MI MIL EUR|^SSMI EBS CHF|^GSPC IDXUS USD|^IXIC NMS USD|^DJI IDXUS USD|^RUT IDXUS USD|^VIX CBOE USD|^N225 OSA JPY|^HSI HKG HKD|000001.SS SSE CNY|^BSESN BSE INR|^KS11 KSC KRW|^AXJO ASX AUD|^GSPTSE TSI CAD|^BVSP SAO BRL|^IRX CBOE USD|^FVX CBOE USD|^TNX CBOE USD|^TYX CBOE USD|MC.PA PAR EUR|TTE.PA PAR EUR|AIR.PA PAR EUR|OR.PA PAR EUR|SAN.PA PAR EUR|BNP.PA PAR EUR|RMS.PA PAR EUR|SU.PA PAR EUR|AI.PA PAR EUR|SAP.DE GER EUR|SIE.DE GER EUR|ALV.DE GER EUR|ASML.AS AMS EUR|NESN.SW EBS CHF|NOVN.SW EBS CHF|SHEL.L LSE GBp|AZN.L LSE GBp|HSBA.L LSE GBp|7203.T JPX JPY|6758.T JPX JPY|0700.HK HKG HKD|9988.HK HKG HKD|GBPUSD=X CCY USD|USDJPY=X CCY JPY|USDCHF=X CCY CHF|EURGBP=X CCY GBP|EURCHF=X CCY CHF|AUDUSD=X CCY USD|USDCAD=X CCY CAD`
    .split('|')
    .map((x) => {
      const [s, exchange, currency] = x.split(' ');
      return [s, { exchange, currency }];
    }),
);

const EXTRA_VENUES: Record<string, { mic: string; name: string; tz: string }> = {
  SSE: { mic: 'XSHG', name: 'Bourse de Shanghai', tz: 'Asia/Shanghai' },
  BSE: { mic: 'XBOM', name: 'BSE (Bombay)', tz: 'Asia/Kolkata' },
  KSC: { mic: 'XKRX', name: 'Korea Exchange', tz: 'Asia/Seoul' },
  ASX: { mic: 'XASX', name: 'ASX (Sydney)', tz: 'Australia/Sydney' },
  TSI: { mic: 'XTSE', name: 'Bourse de Toronto', tz: 'America/Toronto' },
  SAO: { mic: 'BVMF', name: 'B3 (São Paulo)', tz: 'America/Sao_Paulo' },
  STX: { mic: 'STOXX', name: 'STOXX (indice calculé, composants de la zone euro)', tz: 'Europe/Berlin' },
  IDXUS: { mic: 'INDEX-US', name: 'Indice US (S&P Dow Jones Indices / FTSE Russell)', tz: 'America/New_York' },
  CBOE: { mic: 'XCBO', name: 'Cboe (indices de volatilité et de rendement)', tz: 'America/Chicago' },
};

function build(sym: string, name: string, cls: AssetClass, session: string, extra: Record<string, unknown>, hint?: { exchange: string; currency: string | null }): Instrument {
  const k = KNOWN[sym] ?? (hint ? { exchange: hint.exchange, currency: hint.currency ?? '' } : { exchange: '', currency: '' });
  const v = VENUES[k.exchange] ?? (EXTRA_VENUES[k.exchange] ? { ...EXTRA_VENUES[k.exchange], session } : { mic: 'UNKNOWN', name: k.exchange || 'Place inconnue', tz: 'UTC', session: 'UNKNOWN' });
  const { currency } = toUnits(k.currency || (cls === 'fx' ? sym.slice(3, 6) : 'USD'));
  const fx = cls === 'fx';
  return {
    id: `yahoo:${sym}`,
    symbol: fx ? `${sym.slice(0, 3)}/${sym.slice(3, 6)}` : LABEL[sym] ?? sym,
    name: LABEL[sym] ? `${name} (${sym})` : name,
    assetClass: cls,
    venue: fx ? 'FOREX' : v.mic,
    venueName: fx ? 'Marché des changes (cotation indicative Yahoo)' : v.name,
    currency: fx ? sym.slice(3, 6) : currency,
    provider: 'yahoo',
    providerSymbol: sym,
    priceDecimals: decimalsFor(cls, cls === 'fx' && sym.includes('JPY') ? 150 : 100),
    quantityDecimals: cls === 'fx' ? 0 : cls === 'future' ? 2 : 0,
    timezone: v.tz,
    sessionTemplate: session || v.session,
    baseAsset: fx ? sym.slice(0, 3) : null,
    quoteAsset: fx ? sym.slice(3, 6) : null,
    meta: { source: 'Yahoo Finance (non officiel)', ...extra },
  };
}
