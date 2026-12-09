import Decimal from 'decimal.js';
import type { OrderSide, OrderStatus, OrderType, Candle } from './types';

/**
 * MODÈLE DE SIMULATION D'EXÉCUTION (documenté dans docs/SIMULATION.md)
 *
 * Exécution sur flux de cotations (mode principal) :
 *  - Un ordre ne s'exécute QUE si la cotation est exploitable (fraîche). Sinon il reste en attente
 *    avec le motif « flux obsolète ».
 *  - Marché : achat au ask, vente au bid. Si bid/ask absents, dernier prix ± demi-spread modélisé.
 *    Puis slippage défavorable de `slippageBps`.
 *  - Limite : achat si ask ≤ limite (vente si bid ≥ limite), prix = meilleur des deux sans dépasser la limite.
 *    Si le flux fournit la taille de la dernière transaction ET que `partialFromTradeSize` est actif,
 *    la quantité exécutée par tick est plafonnée à cette taille → exécutions partielles.
 *  - Stop : déclenché quand le dernier prix (ou le mid) franchit le stop, puis traité comme un ordre
 *    au marché (stop) ou à cours limité (stop_limit).
 *  - Frais : max(minFee, notionnel × feeBps / 10 000), dans la devise de l'instrument.
 *
 * Exécution sur bougies OHLC (replay et backtest) :
 *  - L'ordre des événements à l'intérieur d'une bougie est INCONNU. Convention pessimiste :
 *    un ordre au marché s'exécute à l'ouverture de la bougie SUIVANT sa soumission ;
 *    une limite d'achat ne s'exécute que si le plus bas TOUCHE la limite, au prix limite (ou à
 *    l'ouverture si elle est déjà meilleure) ; un stop s'exécute au pire entre le stop et l'ouverture.
 *  - Si un stop_limit est déclenché et que sa limite est aussi atteinte dans la même bougie,
 *    on ne peut pas savoir si la limite a été touchée APRÈS le déclenchement : l'ordre est seulement
 *    déclenché, son exécution est reportée à la bougie suivante.
 */

export interface ExecModel {
  spreadBps: number; // utilisé seulement si bid/ask indisponibles
  slippageBps: number;
  feeBps: number;
  minFee: string;
  partialFromTradeSize: boolean;
}

export const DEFAULT_MODEL: ExecModel = { spreadBps: 10, slippageBps: 5, feeBps: 10, minFee: '0', partialFromTradeSize: true };

export interface SimOrder {
  id: string;
  side: OrderSide;
  type: OrderType;
  qty: string;
  filledQty: string;
  limitPrice: string | null;
  stopPrice: string | null;
  status: OrderStatus;
  triggered: boolean;
  expiresAt: number | null; // ms
  createdAt: number; // ms
}

export interface Tick {
  last: string | null;
  bid: string | null;
  ask: string | null;
  tradeSize?: string | null;
  timeMs: number;
  executable: boolean;
}

export interface Fill {
  qty: string;
  price: string;
  fee: string;
}

export interface EvalResult {
  fills: Fill[];
  status: OrderStatus;
  triggered: boolean;
  note: string | null;
}

const D = (x: Decimal.Value) => new Decimal(x);
const bps = (n: number) => D(n).div(10000);

export function feeFor(notional: Decimal, m: ExecModel): Decimal {
  return Decimal.max(D(m.minFee), notional.mul(bps(m.feeBps)));
}

function refPrices(t: Tick, m: ExecModel): { bid: Decimal; ask: Decimal; mark: Decimal } | null {
  if (t.bid && t.ask) {
    const bid = D(t.bid);
    const ask = D(t.ask);
    return { bid, ask, mark: t.last ? D(t.last) : bid.add(ask).div(2) };
  }
  if (!t.last) return null;
  const last = D(t.last);
  const half = last.mul(bps(m.spreadBps)).div(2);
  return { bid: last.sub(half), ask: last.add(half), mark: last };
}

function remaining(o: SimOrder) {
  return D(o.qty).sub(D(o.filledQty));
}

function mkFill(qty: Decimal, price: Decimal, m: ExecModel): Fill {
  return { qty: qty.toString(), price: price.toString(), fee: feeFor(qty.mul(price), m).toString() };
}

function finalStatus(o: SimOrder, filledNow: Decimal): OrderStatus {
  const totalFilled = D(o.filledQty).add(filledNow);
  if (totalFilled.gte(D(o.qty))) return 'filled';
  if (totalFilled.gt(0)) return 'partially_filled';
  return o.status;
}

/** Évalue un ordre actif contre une cotation. Pure : ne modifie pas l'ordre. */
export function evaluateOnTick(o: SimOrder, t: Tick, m: ExecModel = DEFAULT_MODEL): EvalResult {
  const none = (note: string | null = null): EvalResult => ({ fills: [], status: o.status, triggered: o.triggered, note });
  if (o.status !== 'pending' && o.status !== 'partially_filled') return none();
  if (o.expiresAt != null && t.timeMs >= o.expiresAt) return { fills: [], status: 'expired', triggered: o.triggered, note: 'Ordre expiré' };
  if (!t.executable) return none('Exécution bloquée : flux obsolète ou interrompu');
  const p = refPrices(t, m);
  if (!p) return none('Aucun prix exploitable');
  const rem = remaining(o);
  if (rem.lte(0)) return none();
  const buy = o.side === 'buy';
  let triggered = o.triggered;
  let type: OrderType = o.type;
  if (type === 'stop' || type === 'stop_limit') {
    if (!triggered) {
      const stop = D(o.stopPrice!);
      triggered = buy ? p.mark.gte(stop) : p.mark.lte(stop);
      if (!triggered) return none();
    }
    type = type === 'stop' ? 'market' : 'limit';
  }
  const capQty = (q: Decimal) =>
    m.partialFromTradeSize && t.tradeSize && type === 'limit' ? Decimal.min(q, D(t.tradeSize)) : q;
  if (type === 'market') {
    const base = buy ? p.ask : p.bid;
    const price = buy ? base.mul(D(1).add(bps(m.slippageBps))) : base.mul(D(1).sub(bps(m.slippageBps)));
    return { fills: [mkFill(rem, price, m)], status: 'filled', triggered, note: null };
  }
  const limit = D(o.limitPrice!);
  if (buy ? p.ask.lte(limit) : p.bid.gte(limit)) {
    const price = buy ? Decimal.min(limit, p.ask) : Decimal.max(limit, p.bid);
    const q = capQty(rem);
    return { fills: [mkFill(q, price, m)], status: finalStatus(o, q), triggered, note: null };
  }
  return { fills: [], status: o.status, triggered, note: null };
}

/**
 * Évalue un ordre sur une bougie OHLC (replay / backtest). `bar` doit être la bougie qui suit
 * strictement la soumission de l'ordre (aucune information future n'est utilisée).
 */
export function evaluateOnBar(o: SimOrder, bar: Candle, m: ExecModel = DEFAULT_MODEL): EvalResult {
  const none = (note: string | null = null): EvalResult => ({ fills: [], status: o.status, triggered: o.triggered, note });
  if (o.status !== 'pending' && o.status !== 'partially_filled') return none();
  const barEnd = bar.t * 1000;
  if (o.expiresAt != null && barEnd >= o.expiresAt) return { fills: [], status: 'expired', triggered: o.triggered, note: 'Ordre expiré' };
  const rem = remaining(o);
  const buy = o.side === 'buy';
  const half = bps(m.spreadBps).div(2);
  const slip = bps(m.slippageBps);
  const adverse = (px: Decimal) => (buy ? px.mul(D(1).add(half).add(slip)) : px.mul(D(1).sub(half).sub(slip)));
  const O = D(bar.o), H = D(bar.h), L = D(bar.l);
  if (o.type === 'market') {
    return { fills: [mkFill(rem, adverse(O), m)], status: 'filled', triggered: o.triggered, note: 'Exécuté à l’ouverture de la bougie suivante (OHLC)' };
  }
  if (o.type === 'limit' || (o.type === 'stop_limit' && o.triggered)) {
    const limit = D(o.limitPrice!);
    const touched = buy ? L.lte(limit) : H.gte(limit);
    if (!touched) return none();
    const price = buy ? Decimal.min(limit, O) : Decimal.max(limit, O);
    return { fills: [mkFill(rem, price, m)], status: 'filled', triggered: o.triggered, note: null };
  }
  // stop / stop_limit non déclenché
  const stop = D(o.stopPrice!);
  const hit = buy ? H.gte(stop) : L.lte(stop);
  if (!hit) return none();
  if (o.type === 'stop') {
    const base = buy ? Decimal.max(stop, O) : Decimal.min(stop, O);
    return { fills: [mkFill(rem, adverse(base), m)], status: 'filled', triggered: true, note: 'Stop déclenché (pire prix entre stop et ouverture)' };
  }
  return { fills: [], status: o.status, triggered: true, note: 'Stop-limite déclenché ; exécution évaluée à partir de la bougie suivante (ordre intra-bougie inconnu)' };
}

// ---------------------------------------------------------------- Portefeuille

export interface Position {
  instrumentId: string;
  currency: string;
  qty: string;
  avgCost: string; // coût moyen pondéré (frais inclus)
  realizedPnl: string;
}

export interface Ledger {
  cash: Record<string, string>;
  positions: Record<string, Position>;
}

export interface FillApplication {
  instrumentId: string;
  currency: string;
  side: OrderSide;
  qty: string;
  price: string;
  fee: string;
}

export class SimRejection extends Error {}

/** Vérifie si l'ordre est acceptable (fonds / position suffisants). Pas de vente à découvert, pas de levier. */
export function preTradeCheck(l: Ledger, a: { instrumentId: string; currency: string; side: OrderSide; qty: string; estPrice: string }, m: ExecModel = DEFAULT_MODEL): string | null {
  const qty = D(a.qty);
  if (!qty.isFinite() || qty.lte(0)) return 'Quantité invalide';
  if (a.side === 'buy') {
    const notional = qty.mul(D(a.estPrice));
    const need = notional.add(feeFor(notional, m)).mul(D(1).add(bps(m.slippageBps)));
    const have = D(l.cash[a.currency] ?? '0');
    if (have.lt(need)) return `Solde virtuel insuffisant en ${a.currency} (disponible ${have.toFixed(2)}, requis ≈ ${need.toFixed(2)})`;
  } else {
    const pos = D(l.positions[a.instrumentId]?.qty ?? '0');
    if (pos.lt(qty)) return 'Vente à découvert non prise en charge en simulation (position insuffisante)';
  }
  return null;
}

/** Applique une exécution au registre. Retourne un nouveau registre (immutabilité). */
export function applyFill(l: Ledger, f: FillApplication): Ledger {
  const cash = { ...l.cash };
  const positions = { ...l.positions };
  const qty = D(f.qty);
  const price = D(f.price);
  const fee = D(f.fee);
  const cur = D(cash[f.currency] ?? '0');
  const pos = positions[f.instrumentId] ?? { instrumentId: f.instrumentId, currency: f.currency, qty: '0', avgCost: '0', realizedPnl: '0' };
  const pq = D(pos.qty);
  if (f.side === 'buy') {
    const cost = qty.mul(price).add(fee);
    cash[f.currency] = cur.sub(cost).toString();
    const newQty = pq.add(qty);
    const newAvg = pq.mul(D(pos.avgCost)).add(cost).div(newQty);
    positions[f.instrumentId] = { ...pos, qty: newQty.toString(), avgCost: newAvg.toString() };
  } else {
    if (pq.lt(qty)) throw new SimRejection('Position insuffisante');
    const proceeds = qty.mul(price).sub(fee);
    cash[f.currency] = cur.add(proceeds).toString();
    const realized = proceeds.sub(qty.mul(D(pos.avgCost)));
    const newQty = pq.sub(qty);
    positions[f.instrumentId] = {
      ...pos,
      qty: newQty.toString(),
      avgCost: newQty.isZero() ? '0' : pos.avgCost,
      realizedPnl: D(pos.realizedPnl).add(realized).toString(),
    };
  }
  return { cash, positions };
}

export interface Valuation {
  baseCurrency: string;
  equity: string | null; // null si incomplet
  incomplete: boolean;
  missingRates: string[];
  byCurrency: Record<string, { cash: string; marketValue: string; unrealized: string; realized: string }>;
}

/** Valorise le registre. `prices` : dernier prix par instrument ; `fx` : taux devise→base. */
export function valuate(l: Ledger, prices: Record<string, string | null>, fx: Record<string, string | null>, base: string): Valuation {
  const byCurrency: Valuation['byCurrency'] = {};
  const ensure = (c: string) => (byCurrency[c] ??= { cash: '0', marketValue: '0', unrealized: '0', realized: '0' });
  for (const [c, v] of Object.entries(l.cash)) ensure(c).cash = v;
  let incompletePrices = false;
  for (const p of Object.values(l.positions)) {
    const b = ensure(p.currency);
    b.realized = D(b.realized).add(D(p.realizedPnl)).toString();
    if (D(p.qty).isZero()) continue;
    const px = prices[p.instrumentId];
    if (px == null) {
      incompletePrices = true;
      continue;
    }
    const mv = D(p.qty).mul(D(px));
    b.marketValue = D(b.marketValue).add(mv).toString();
    b.unrealized = D(b.unrealized).add(mv.sub(D(p.qty).mul(D(p.avgCost)))).toString();
  }
  const missing: string[] = [];
  let equity = D(0);
  for (const [c, b] of Object.entries(byCurrency)) {
    const total = D(b.cash).add(D(b.marketValue));
    if (c === base) {
      equity = equity.add(total);
      continue;
    }
    if (total.isZero()) continue;
    const rate = fx[c];
    if (rate == null) missing.push(c);
    else equity = equity.add(total.mul(D(rate)));
  }
  const incomplete = missing.length > 0 || incompletePrices;
  return { baseCurrency: base, equity: incomplete ? null : equity.toString(), incomplete, missingRates: missing, byCurrency };
}

/** Drawdown maximal d'une courbe de valeur (fraction négative, ex. -0.12). */
export function maxDrawdown(curve: number[]): number {
  let peak = -Infinity;
  let mdd = 0;
  for (const v of curve) {
    peak = Math.max(peak, v);
    if (peak > 0) mdd = Math.min(mdd, v / peak - 1);
  }
  return mdd;
}
