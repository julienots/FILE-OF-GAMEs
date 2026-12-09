// Types partagés client/serveur. Aucune donnée inventée ici : seulement des structures.

export type AssetClass =
  | 'equity'
  | 'etf'
  | 'index'
  | 'fx'
  | 'crypto_pair' // paire sur une plateforme précise (ex. BTC-USD sur Coinbase Exchange)
  | 'crypto_aggregate' // cotation agrégée multi-plateformes
  | 'commodity_spot'
  | 'future'
  | 'option'
  | 'bond'
  | 'rate';

/** Statut des données tel qu'affiché à l'utilisateur. */
export type DataStatus = 'DIRECT' | 'DIFFERE' | 'FIN_DE_JOURNEE' | 'SIMULATION' | 'INDISPONIBLE';

export const DATA_STATUS_LABEL: Record<DataStatus, string> = {
  DIRECT: 'DIRECT',
  DIFFERE: 'DIFFÉRÉ',
  FIN_DE_JOURNEE: 'FIN DE JOURNÉE',
  SIMULATION: 'SIMULATION',
  INDISPONIBLE: 'INDISPONIBLE',
};

export type SessionState = 'open' | 'closed' | 'pre' | 'post' | 'break' | 'always_open' | 'unknown';

export const SESSION_LABEL: Record<SessionState, string> = {
  open: 'Séance ouverte',
  closed: 'Marché fermé',
  pre: 'Préouverture',
  post: 'Après-Bourse',
  break: 'Pause méridienne',
  always_open: 'Marché continu 24/7',
  unknown: 'Séance inconnue',
};

/** Fraîcheur calculée à partir des horaires de séance et de l'âge de la dernière mise à jour. */
export type Freshness = 'fresh' | 'stale' | 'interrupted' | 'closed_market' | 'no_data';

export const FRESHNESS_LABEL: Record<Freshness, string> = {
  fresh: 'À jour',
  stale: 'Donnée obsolète',
  interrupted: 'Flux interrompu',
  closed_market: 'Dernière cotation (marché fermé)',
  no_data: 'Aucune donnée',
};

export interface Instrument {
  id: string; // identifiant interne stable, ex. "coinbase:BTC-USD" ou "twelvedata:AAPL:XNGS"
  symbol: string; // symbole d'affichage (peut entrer en collision entre places)
  name: string;
  assetClass: AssetClass;
  venue: string; // code MIC ou plateforme (XNAS, XPAR, COINBASE…)
  venueName: string;
  currency: string; // devise de cotation
  provider: string; // fournisseur de données
  providerSymbol: string; // identifiant chez le fournisseur
  priceDecimals: number;
  quantityDecimals: number;
  timezone: string;
  sessionTemplate: string; // clé dans SESSION_TEMPLATES
  baseAsset?: string | null;
  quoteAsset?: string | null;
  // Dérivés
  underlyingId?: string | null;
  expiry?: string | null; // ISO date
  multiplier?: string | null;
  // Obligations
  maturity?: string | null;
  meta?: Record<string, unknown>;
}

export interface Quote {
  instrumentId: string;
  last: string | null; // dernier prix négocié (null si non fourni)
  bid: string | null;
  ask: string | null;
  indicative: string | null; // prix indicatif (ex. mid ou cotation non négociée)
  open24h?: string | null;
  prevClose?: string | null;
  volume?: string | null; // seulement si le fournisseur le fournit
  quoteTime: string; // ISO UTC : horodatage fournisseur
  receivedAt: string; // ISO UTC : réception par ORBITE
  status: DataStatus;
  provider: string;
  eventId?: string | null; // identifiant fournisseur (trade_id…) pour la déduplication
}

export interface Candle {
  t: number; // début de bougie, secondes epoch UTC
  o: number;
  h: number;
  l: number;
  c: number;
  v: number | null; // null si volume indisponible
}

export type Timeframe = '1m' | '5m' | '15m' | '1h' | '4h' | '1d' | '1w' | '1M';
export const TIMEFRAME_SECONDS: Record<Timeframe, number> = {
  '1m': 60,
  '5m': 300,
  '15m': 900,
  '1h': 3600,
  '4h': 14400,
  '1d': 86400,
  '1w': 604800,
  '1M': 2592000,
};

export interface CandleSeries {
  instrumentId: string;
  timeframe: Timeframe;
  candles: Candle[];
  adjusted: 'adjusted' | 'unadjusted' | 'not_applicable' | 'unknown';
  provider: string;
  status: DataStatus;
  note?: string;
}

export interface ProviderInfo {
  id: string;
  name: string;
  configured: boolean;
  connected: boolean;
  status: DataStatus;
  lastMessageAt: string | null;
  error: string | null;
  docs: string;
  notes: string;
}

export type OrderSide = 'buy' | 'sell';
export type OrderType = 'market' | 'limit' | 'stop' | 'stop_limit';
export type OrderStatus = 'pending' | 'partially_filled' | 'filled' | 'cancelled' | 'expired' | 'rejected';

export interface StreamEnvelope {
  seq: number;
  type: 'snapshot' | 'quote' | 'candle' | 'provider' | 'alert' | 'order' | 'resync' | 'heartbeat';
  data: unknown;
}
