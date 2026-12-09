import type { Candle } from './types';
import { localParts } from './sessions';

/** Valeur nulle = données d'entrée insuffisantes à cet index (l'indicateur est masqué). */
export type Line = (number | null)[];

export function sma(values: number[], period: number): Line {
  const out: Line = new Array(values.length).fill(null);
  if (period <= 0) return out;
  let sum = 0;
  for (let i = 0; i < values.length; i++) {
    sum += values[i];
    if (i >= period) sum -= values[i - period];
    if (i >= period - 1) out[i] = sum / period;
  }
  return out;
}

export function ema(values: number[], period: number): Line {
  const out: Line = new Array(values.length).fill(null);
  if (period <= 0 || values.length < period) return out;
  const k = 2 / (period + 1);
  let prev = values.slice(0, period).reduce((a, b) => a + b, 0) / period; // amorçage par SMA
  out[period - 1] = prev;
  for (let i = period; i < values.length; i++) {
    prev = values[i] * k + prev * (1 - k);
    out[i] = prev;
  }
  return out;
}

/** RSI de Wilder. */
export function rsi(values: number[], period = 14): Line {
  const out: Line = new Array(values.length).fill(null);
  if (values.length <= period) return out;
  let gain = 0;
  let loss = 0;
  for (let i = 1; i <= period; i++) {
    const d = values[i] - values[i - 1];
    if (d >= 0) gain += d;
    else loss -= d;
  }
  let avgG = gain / period;
  let avgL = loss / period;
  const val = () => (avgL === 0 ? (avgG === 0 ? 50 : 100) : 100 - 100 / (1 + avgG / avgL));
  out[period] = val();
  for (let i = period + 1; i < values.length; i++) {
    const d = values[i] - values[i - 1];
    avgG = (avgG * (period - 1) + Math.max(d, 0)) / period;
    avgL = (avgL * (period - 1) + Math.max(-d, 0)) / period;
    out[i] = val();
  }
  return out;
}

export function macd(values: number[], fast = 12, slow = 26, signal = 9): { macd: Line; signal: Line; hist: Line } {
  const ef = ema(values, fast);
  const es = ema(values, slow);
  const m: Line = values.map((_, i) => (ef[i] != null && es[i] != null ? (ef[i] as number) - (es[i] as number) : null));
  const firstIdx = m.findIndex((x) => x != null);
  const sig: Line = new Array(values.length).fill(null);
  if (firstIdx >= 0) {
    const compact = m.slice(firstIdx) as number[];
    const se = ema(compact, signal);
    se.forEach((v, j) => (sig[firstIdx + j] = v));
  }
  const hist: Line = m.map((v, i) => (v != null && sig[i] != null ? v - (sig[i] as number) : null));
  return { macd: m, signal: sig, hist };
}

export function bollinger(values: number[], period = 20, mult = 2): { mid: Line; upper: Line; lower: Line } {
  const mid = sma(values, period);
  const upper: Line = new Array(values.length).fill(null);
  const lower: Line = new Array(values.length).fill(null);
  for (let i = period - 1; i < values.length; i++) {
    const m = mid[i] as number;
    let v = 0;
    for (let j = i - period + 1; j <= i; j++) v += (values[j] - m) ** 2;
    const sd = Math.sqrt(v / period); // écart-type population (convention Bollinger)
    upper[i] = m + mult * sd;
    lower[i] = m - mult * sd;
  }
  return { mid, upper, lower };
}

/** ATR de Wilder. */
export function atr(c: Candle[], period = 14): Line {
  const out: Line = new Array(c.length).fill(null);
  if (c.length <= period) return out;
  const tr = c.map((k, i) =>
    i === 0 ? k.h - k.l : Math.max(k.h - k.l, Math.abs(k.h - c[i - 1].c), Math.abs(k.l - c[i - 1].c)),
  );
  let prev = tr.slice(1, period + 1).reduce((a, b) => a + b, 0) / period;
  out[period] = prev;
  for (let i = period + 1; i < c.length; i++) {
    prev = (prev * (period - 1) + tr[i]) / period;
    out[i] = prev;
  }
  return out;
}

/**
 * VWAP de séance : remis à zéro à chaque nouveau jour LOCAL de la place.
 * Exige un volume réel : si une bougie n'a pas de volume, la VWAP est masquée (null).
 */
export function sessionVwap(c: Candle[], timeZone: string): Line {
  const out: Line = new Array(c.length).fill(null);
  let day = '';
  let pv = 0;
  let vol = 0;
  for (let i = 0; i < c.length; i++) {
    const k = c[i];
    const d = localParts(new Date(k.t * 1000), timeZone).ymd;
    if (d !== day) {
      day = d;
      pv = 0;
      vol = 0;
    }
    if (k.v == null) {
      out[i] = null;
      continue;
    }
    pv += ((k.h + k.l + k.c) / 3) * k.v;
    vol += k.v;
    out[i] = vol > 0 ? pv / vol : null;
  }
  return out;
}

/** Normalise une série en % depuis le premier point commun (comparaison d'actifs). */
export function toPercent(values: number[]): number[] {
  if (!values.length || values[0] === 0) return values.map(() => 0);
  return values.map((v) => (v / values[0] - 1) * 100);
}

export const hasEnough = (line: Line) => line.some((x) => x != null);
