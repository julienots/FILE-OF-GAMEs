import type { Candle } from './types';
import { sma, rsi } from './indicators';
import { evaluateOnBar, maxDrawdown, type ExecModel, type SimOrder } from './sim';

export type Strategy =
  | { kind: 'sma_cross'; fast: number; slow: number }
  | { kind: 'rsi_reversion'; period: number; buyBelow: number; sellAbove: number };

export interface BacktestParams {
  strategy: Strategy;
  initialCash: number;
  positionPct: number; // part du capital engagée à chaque entrée (0–100), sans levier
  model: ExecModel;
}

export interface Trade { entryT: number; entryPx: number; exitT: number | null; exitPx: number | null; qty: number; pnl: number | null; fees: number }

export interface BacktestResult {
  bars: number;
  from: number;
  to: number;
  trades: Trade[];
  tradeCount: number;
  netReturnPct: number;
  buyHoldReturnPct: number;
  maxDrawdownPct: number;
  winRatePct: number | null;
  totalFees: number;
  exposurePct: number;
  equity: { t: number; v: number }[];
}

/**
 * Signal calculé à la CLÔTURE de la bougie i avec les données [0..i] uniquement.
 * Exécution par ordre au marché à l'OUVERTURE de la bougie i+1 (shared/sim evaluateOnBar).
 */
export function signals(c: Candle[], s: Strategy): (1 | -1 | 0)[] {
  const closes = c.map((k) => k.c);
  const out: (1 | -1 | 0)[] = new Array(c.length).fill(0);
  if (s.kind === 'sma_cross') {
    const f = sma(closes, s.fast);
    const sl = sma(closes, s.slow);
    for (let i = 1; i < c.length; i++) {
      if (f[i] == null || sl[i] == null || f[i - 1] == null || sl[i - 1] == null) continue;
      if (f[i - 1]! <= sl[i - 1]! && f[i]! > sl[i]!) out[i] = 1;
      else if (f[i - 1]! >= sl[i - 1]! && f[i]! < sl[i]!) out[i] = -1;
    }
  } else {
    const r = rsi(closes, s.period);
    for (let i = 0; i < c.length; i++) {
      if (r[i] == null) continue;
      if (r[i]! < s.buyBelow) out[i] = 1;
      else if (r[i]! > s.sellAbove) out[i] = -1;
    }
  }
  return out;
}

/** Vérifie l'absence de fuite : les signaux calculés sur un préfixe sont identiques à ceux du jeu complet. */
export function lookaheadCheck(c: Candle[], s: Strategy, cuts = 5): { ok: boolean; checkedCuts: number[] } {
  const full = signals(c, s);
  const checked: number[] = [];
  for (let k = 1; k <= cuts; k++) {
    const cut = Math.floor((c.length * k) / (cuts + 1));
    if (cut < 2) continue;
    const part = signals(c.slice(0, cut), s);
    checked.push(cut);
    for (let i = 0; i < cut; i++) if (part[i] !== full[i]) return { ok: false, checkedCuts: checked };
  }
  return { ok: true, checkedCuts: checked };
}

export function runBacktest(c: Candle[], p: BacktestParams): BacktestResult {
  const sig = signals(c, p.strategy);
  let cash = p.initialCash;
  let qty = 0;
  let fees = 0;
  let barsIn = 0;
  const trades: Trade[] = [];
  const equity: { t: number; v: number }[] = [];
  let pending: SimOrder | null = null;
  for (let i = 0; i < c.length; i++) {
    const bar = c[i];
    if (pending) {
      const r = evaluateOnBar(pending, bar, p.model);
      for (const f of r.fills) {
        const q = Number(f.qty), px = Number(f.price), fee = Number(f.fee);
        fees += fee;
        if (pending.side === 'buy') {
          cash -= q * px + fee;
          qty += q;
          trades.push({ entryT: bar.t, entryPx: px, exitT: null, exitPx: null, qty: q, pnl: null, fees: fee });
        } else {
          cash += q * px - fee;
          qty -= q;
          const t = trades[trades.length - 1];
          t.exitT = bar.t;
          t.exitPx = px;
          t.fees += fee;
          t.pnl = (px - t.entryPx) * q - t.fees;
        }
      }
      pending = null;
    }
    if (qty > 0) barsIn++;
    equity.push({ t: bar.t, v: cash + qty * bar.c });
    if (i === c.length - 1) break; // pas d'ordre après la dernière bougie
    if (sig[i] === 1 && qty === 0) {
      const budget = (cash * Math.min(Math.max(p.positionPct, 0), 100)) / 100;
      const estPx = bar.c * (1 + (p.model.slippageBps + p.model.spreadBps + p.model.feeBps) / 10000);
      const q = Math.floor((budget / estPx) * 1e6) / 1e6;
      if (q > 0) pending = mk('buy', q, bar.t);
    } else if (sig[i] === -1 && qty > 0) pending = mk('sell', qty, bar.t);
  }
  const closed = trades.filter((t) => t.pnl != null);
  const curve = equity.map((e) => e.v);
  return {
    bars: c.length,
    from: c[0]?.t ?? 0,
    to: c[c.length - 1]?.t ?? 0,
    trades,
    tradeCount: closed.length + (trades.length - closed.length),
    netReturnPct: curve.length ? (curve[curve.length - 1] / p.initialCash - 1) * 100 : 0,
    buyHoldReturnPct: c.length ? (c[c.length - 1].c / c[0].o - 1) * 100 : 0,
    maxDrawdownPct: maxDrawdown(curve) * 100,
    winRatePct: closed.length ? (closed.filter((t) => t.pnl! > 0).length / closed.length) * 100 : null,
    totalFees: fees,
    exposurePct: c.length ? (barsIn / c.length) * 100 : 0,
    equity,
  };
}

function mk(side: 'buy' | 'sell', qty: number, t: number): SimOrder {
  return { id: `bt-${t}-${side}`, side, type: 'market', qty: String(qty), filledQty: '0', limitPrice: null, stopPrice: null, status: 'pending', triggered: false, expiresAt: null, createdAt: t * 1000 };
}

/** Grille de réglage sur la période de RÉGLAGE uniquement, puis évaluation sur la période de VALIDATION. */
export function tuneAndValidate(c: Candle[], base: BacktestParams, grid: Strategy[], validationPct: number) {
  const split = Math.floor(c.length * (1 - validationPct / 100));
  const train = c.slice(0, split);
  const valid = c.slice(split);
  const scored = grid.map((s) => ({ strategy: s, result: runBacktest(train, { ...base, strategy: s }) }));
  scored.sort((a, b) => b.result.netReturnPct - a.result.netReturnPct);
  const best = scored[0];
  return {
    split: { trainBars: train.length, validationBars: valid.length, trainFrom: train[0]?.t, trainTo: train[train.length - 1]?.t, validFrom: valid[0]?.t, validTo: valid[valid.length - 1]?.t },
    tuning: scored.map((x) => ({ strategy: x.strategy, netReturnPct: x.result.netReturnPct, trades: x.result.tradeCount })),
    chosen: best.strategy,
    train: best.result,
    validation: valid.length > 1 ? runBacktest(valid, { ...base, strategy: best.strategy }) : null,
  };
}
