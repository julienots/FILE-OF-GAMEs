import { createContext, useCallback, useContext, useEffect, useRef, useState } from 'react';
import { api } from './api';
import { tzDefault } from './format';

export interface Prefs {
  timezone: string;
  dataSaver: boolean; // rafraîchissement réduit (mobile / batterie)
  chart: { tf: string; type: 'candles' | 'line'; log: boolean; indicators: Record<string, boolean>; compare: string[] };
  layout: Record<string, number[] | number | string>;
  selected: string | null;
  desktopCharts: number;
}

export const DEFAULT_PREFS: Prefs = {
  timezone: tzDefault(),
  dataSaver: false,
  chart: { tf: '1h', type: 'candles', log: false, indicators: { sma: true, ema: false, bollinger: false, vwap: false, rsi: false, macd: false, atr: false }, compare: [] },
  layout: {},
  selected: 'coinbase:BTC-USD',
  desktopCharts: 2,
};

const Ctx = createContext<{ prefs: Prefs; update: (p: Partial<Prefs>) => void; loaded: boolean }>({ prefs: DEFAULT_PREFS, update: () => {}, loaded: false });

/** Préférences et disposition sauvegardées PAR COMPTE côté serveur (debounce 800 ms). */
export function PrefsProvider({ children }: { children: React.ReactNode }) {
  const [prefs, setPrefs] = useState<Prefs>(DEFAULT_PREFS);
  const [loaded, setLoaded] = useState(false);
  const timer = useRef<number | null>(null);
  useEffect(() => {
    api('/api/preferences')
      .then((r) => setPrefs({ ...DEFAULT_PREFS, ...r.preferences, chart: { ...DEFAULT_PREFS.chart, ...(r.preferences.chart ?? {}) } }))
      .catch(() => {})
      .finally(() => setLoaded(true));
  }, []);
  const update = useCallback((p: Partial<Prefs>) => {
    setPrefs((prev) => {
      const next = { ...prev, ...p };
      if (timer.current) clearTimeout(timer.current);
      timer.current = window.setTimeout(() => void api('/api/preferences', { method: 'PUT', body: next }).catch(() => {}), 800);
      return next;
    });
  }, []);
  return <Ctx.Provider value={{ prefs, update, loaded }}>{children}</Ctx.Provider>;
}

export const usePrefs = () => useContext(Ctx);
