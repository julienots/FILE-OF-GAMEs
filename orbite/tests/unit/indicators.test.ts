import { describe, it, expect } from 'vitest';
import { sma, ema, rsi, macd, bollinger, atr, sessionVwap, toPercent } from '../../shared/indicators';

const v = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10];
describe('indicateurs', () => {
  it('SMA masque les premières valeurs', () => {
    expect(sma(v, 3)).toEqual([null, null, 2, 3, 4, 5, 6, 7, 8, 9]);
  });
  it('EMA amorcée par SMA', () => {
    const e = ema(v, 3);
    expect(e[1]).toBeNull();
    expect(e[2]).toBe(2);
    expect(e[3]).toBeCloseTo(3);
  });
  it('EMA entièrement masquée si données insuffisantes', () => {
    expect(ema([1, 2], 5).every((x) => x == null)).toBe(true);
  });
  it('RSI = 100 en hausse continue, 0 en baisse continue', () => {
    expect(rsi(v, 5)[9]).toBe(100);
    expect(rsi([...v].reverse(), 5)[9]).toBe(0);
  });
  it('RSI Wilder sur série de référence', () => {
    const closes = [44.34,44.09,44.15,43.61,44.33,44.83,45.10,45.42,45.84,46.08,45.89,46.03,45.61,46.28,46.28];
    expect(rsi(closes, 14)[14]).toBeCloseTo(70.46, 2); // valeur exacte pour ces clôtures arrondies (StockCharts publie 70.53 avec 4 décimales)
  });
  it('MACD sur série constante = 0', () => {
    const m = macd(new Array(60).fill(10));
    expect(m.macd[59]).toBeCloseTo(0);
    expect(m.signal[59]).toBeCloseTo(0);
    expect(m.macd[24]).toBeNull();
  });
  it('Bollinger écart-type population', () => {
    const b = bollinger([2, 4, 4, 4, 5, 5, 7, 9], 8, 2);
    expect(b.mid[7]).toBe(5);
    expect(b.upper[7]).toBe(9);
    expect(b.lower[7]).toBe(1);
  });
  it('ATR', () => {
    const c = Array.from({ length: 20 }, (_, i) => ({ t: i, o: 10, h: 11, l: 9, c: 10, v: 1 }));
    expect(atr(c, 14)[14]).toBeCloseTo(2);
    expect(atr(c, 14)[13]).toBeNull();
  });
  it('VWAP de séance remise à zéro par jour local et masquée sans volume', () => {
    const day1 = Date.UTC(2026, 11, 8, 15) / 1000;
    const day2 = Date.UTC(2026, 11, 9, 15) / 1000;
    const c = [
      { t: day1, o: 1, h: 10, l: 10, c: 10, v: 1 },
      { t: day1 + 60, o: 1, h: 20, l: 20, c: 20, v: 3 },
      { t: day2, o: 1, h: 30, l: 30, c: 30, v: 1 },
      { t: day2 + 60, o: 1, h: 30, l: 30, c: 30, v: null },
    ];
    const w = sessionVwap(c, 'America/New_York');
    expect(w[1]).toBeCloseTo(17.5);
    expect(w[2]).toBe(30);
    expect(w[3]).toBeNull();
  });
  it('comparaison en %', () => {
    expect(toPercent([100, 110, 90])).toEqual([0, 10.000000000000009, -9.999999999999998]);
  });
});
