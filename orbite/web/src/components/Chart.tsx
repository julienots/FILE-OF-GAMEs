import { useEffect, useMemo, useRef, useState } from 'react';
import {
  createChart, createSeriesMarkers, CandlestickSeries, LineSeries, HistogramSeries, PriceScaleMode, CrosshairMode, LineStyle,
  type IChartApi, type ISeriesApi, type UTCTimestamp, type Time,
} from 'lightweight-charts';
import { api } from '../api';
import { store, useStore } from '../store';
import { sma, ema, rsi, macd, bollinger, atr, sessionVwap, type Line } from '../../../shared/indicators';
import type { Candle } from '../../../shared/types';
import { fmtNum, fmtPrice } from '../format';
import { usePrefs } from '../prefs';
import { ErrorBox, Loading } from './Status';

export const syncBus = new EventTarget();
const TF_SEC: Record<string, number> = { '1m': 60, '5m': 300, '15m': 900, '1h': 3600, '4h': 14400, '1d': 86400, '1w': 604800, '1M': 2592000 };
const COLORS = { up: '#3fb950', down: '#f85149', text: '#c9d4df', grid: '#1e2731', sma: '#e0a030', ema: '#58a6ff', bb: '#8b98a5', vwap: '#d2a8ff', cmp: ['#58a6ff', '#e0a030', '#d2a8ff', '#56d4dd'] };

export interface ChartProps {
  instrumentId: string;
  tf: string;
  type: 'candles' | 'line';
  log: boolean;
  indicators: Record<string, boolean>;
  compare?: string[];
  syncId?: string; // graphiques synchronisés (même groupe)
  drawTool?: 'hline' | 'trend' | 'zone' | 'note' | null;
  onDrawn?: () => void;
  /** Mode replay : bougies fournies, aucune donnée chargée ni mise à jour en direct. */
  staticCandles?: Candle[];
  height?: number;
  decimals?: number;
  timezone?: string;
}

const toLine = (c: Candle[], vals: Line) => c.map((k, i) => (vals[i] == null ? { time: k.t as UTCTimestamp } : { time: k.t as UTCTimestamp, value: vals[i] as number }));

export function Chart(p: ChartProps) {
  const el = useRef<HTMLDivElement>(null);
  const chartRef = useRef<IChartApi | null>(null);
  const mainRef = useRef<ISeriesApi<any> | null>(null);
  const [series, setSeries] = useState<{ candles: Candle[]; meta: any } | null>(null);
  const [cmp, setCmp] = useState<Record<string, Candle[]>>({});
  const [err, setErr] = useState<string | null>(null);
  const [legend, setLegend] = useState<string>('');
  const [drawings, setDrawings] = useState<any[]>([]);
  const [hidden, setHidden] = useState<string[]>([]);
  const pending = useRef<{ t: number; price: number } | null>(null);
  const { prefs } = usePrefs();
  const tz = p.timezone ?? prefs.timezone;
  const s = useStore();

  // Chargement de l'historique
  const load = () => {
    if (p.staticCandles) return;
    setErr(null);
    setSeries(null);
    api(`/api/market/candles/${encodeURIComponent(p.instrumentId)}?tf=${p.tf}&limit=300`)
      .then((r) => setSeries({ candles: r.candles, meta: r }))
      .catch((e) => setErr(e.message));
  };
  useEffect(load, [p.instrumentId, p.tf, !!p.staticCandles]);
  useEffect(() => {
    const h = (e: Event) => {
      if ((e as CustomEvent).detail?.instrumentIds?.includes(p.instrumentId)) load();
    };
    window.addEventListener('orbite:resync', h);
    return () => window.removeEventListener('orbite:resync', h);
  }, [p.instrumentId, p.tf]);
  useEffect(() => {
    const ids = p.compare ?? [];
    if (!ids.length || p.staticCandles) return setCmp({});
    Promise.all(ids.map((id) => api(`/api/market/candles/${encodeURIComponent(id)}?tf=${p.tf}&limit=300`).then((r) => [id, r.candles] as const).catch(() => [id, []] as const))).then((rows) => setCmp(Object.fromEntries(rows)));
  }, [(p.compare ?? []).join(), p.tf]);
  useEffect(() => {
    if (p.staticCandles) return;
    api(`/api/drawings?instrumentId=${encodeURIComponent(p.instrumentId)}`).then((r) => setDrawings(r.drawings)).catch(() => {});
  }, [p.instrumentId]);
  useEffect(() => (p.staticCandles ? undefined : store.want([p.instrumentId])), [p.instrumentId, !!p.staticCandles]);

  const candles = p.staticCandles ?? series?.candles ?? null;

  // Création du graphique
  useEffect(() => {
    if (!el.current || !candles) return;
    const fmtT = (t: Time, withDate: boolean) =>
      new Date((t as number) * 1000).toLocaleString('fr-FR', { timeZone: tz, ...(withDate || TF_SEC[p.tf] >= 86400 ? { day: '2-digit', month: '2-digit' } : {}), ...(TF_SEC[p.tf] < 86400 ? { hour: '2-digit', minute: '2-digit' } : { year: '2-digit' }) });
    const chart = createChart(el.current, {
      autoSize: true,
      layout: { background: { color: 'transparent' }, textColor: COLORS.text, fontSize: 12, panes: { separatorColor: '#2a3540' } },
      grid: { vertLines: { color: COLORS.grid }, horzLines: { color: COLORS.grid } },
      crosshair: { mode: CrosshairMode.Normal },
      rightPriceScale: { mode: p.compare?.length ? PriceScaleMode.Percentage : p.log ? PriceScaleMode.Logarithmic : PriceScaleMode.Normal, borderColor: '#2a3540' },
      timeScale: { timeVisible: TF_SEC[p.tf] < 86400, secondsVisible: false, borderColor: '#2a3540', tickMarkFormatter: (t: Time, kind: number) => {
          const d = new Date((t as number) * 1000);
          // 0 année, 1 mois, 2 jour, 3 heure, 4 heure avec secondes
          if (kind === 0) return d.toLocaleString('fr-FR', { timeZone: tz, year: 'numeric' });
          if (kind === 1) return d.toLocaleString('fr-FR', { timeZone: tz, month: 'short', year: '2-digit' });
          if (kind === 2) return d.toLocaleString('fr-FR', { timeZone: tz, day: '2-digit', month: 'short' });
          return d.toLocaleString('fr-FR', { timeZone: tz, hour: '2-digit', minute: '2-digit' });
        } },
      localization: { locale: 'fr-FR', timeFormatter: (t: Time) => fmtT(t, true), priceFormatter: (v: number) => fmtNum(v, p.decimals ?? (Math.abs(v) >= 1 ? 2 : 6)) },
    });
    chartRef.current = chart;
    const comparing = (p.compare?.length ?? 0) > 0;
    const hiddenNow: string[] = [];
    let main: ISeriesApi<any>;
    if (p.type === 'candles' && !comparing) {
      main = chart.addSeries(CandlestickSeries, { upColor: COLORS.up, downColor: COLORS.down, wickUpColor: COLORS.up, wickDownColor: COLORS.down, borderVisible: false });
      main.setData(candles.map((k) => ({ time: k.t as UTCTimestamp, open: k.o, high: k.h, low: k.l, close: k.c })));
    } else {
      main = chart.addSeries(LineSeries, { color: '#e6edf3', lineWidth: 2 });
      main.setData(candles.map((k) => ({ time: k.t as UTCTimestamp, value: k.c })));
    }
    mainRef.current = main;
    const closes = candles.map((k) => k.c);
    const hasVol = candles.some((k) => k.v != null);
    if (hasVol && !comparing) {
      const vol = chart.addSeries(HistogramSeries, { priceScaleId: 'vol', priceFormat: { type: 'volume' }, lastValueVisible: false, priceLineVisible: false });
      vol.priceScale().applyOptions({ scaleMargins: { top: 0.82, bottom: 0 } });
      vol.setData(candles.map((k) => ({ time: k.t as UTCTimestamp, value: k.v ?? 0, color: k.c >= k.o ? '#3fb95055' : '#f8514955' })));
    }
    const overlay = (name: string, vals: Line, color: string, style = LineStyle.Solid) => {
      if (!vals.some((v) => v != null)) return hiddenNow.push(name);
      chart.addSeries(LineSeries, { color, lineWidth: 1, lineStyle: style, priceLineVisible: false, lastValueVisible: false, crosshairMarkerVisible: false }).setData(toLine(candles, vals));
    };
    if (!comparing) {
      if (p.indicators.sma) overlay('SMA 20', sma(closes, 20), COLORS.sma);
      if (p.indicators.ema) overlay('EMA 50', ema(closes, 50), COLORS.ema);
      if (p.indicators.bollinger) {
        const b = bollinger(closes, 20, 2);
        overlay('Bollinger', b.upper, COLORS.bb, LineStyle.Dashed);
        overlay('Bollinger', b.lower, COLORS.bb, LineStyle.Dashed);
      }
      if (p.indicators.vwap) {
        if (!hasVol || TF_SEC[p.tf] >= 86400) hiddenNow.push('VWAP de séance (volume intrajournalier requis)');
        else overlay('VWAP', sessionVwap(candles, (store.instruments.get(p.instrumentId) as any)?.timezone ?? 'UTC'), COLORS.vwap);
      }
      let pane = 1;
      const sub = (name: string, sets: [Line, string][]) => {
        if (!sets.some(([v]) => v.some((x) => x != null))) return hiddenNow.push(name);
        for (const [v, color] of sets) chart.addSeries(LineSeries, { color, lineWidth: 1, priceLineVisible: false, lastValueVisible: true }, pane).setData(toLine(candles, v));
        pane++;
      };
      if (p.indicators.rsi) sub('RSI 14', [[rsi(closes, 14), COLORS.vwap]]);
      if (p.indicators.macd) {
        const m = macd(closes);
        sub('MACD 12/26/9', [[m.macd, COLORS.ema], [m.signal, COLORS.sma]]);
      }
      if (p.indicators.atr) sub('ATR 14', [[atr(candles, 14), COLORS.bb]]);
    } else {
      // Comparaison : échelle en % depuis le premier point COMMUN à toutes les séries.
      const sets = [candles, ...(p.compare ?? []).map((id) => cmp[id] ?? [])];
      const firstCommon = Math.max(...sets.filter((x) => x.length).map((x) => x[0].t));
      main.setData(candles.filter((k) => k.t >= firstCommon).map((k) => ({ time: k.t as UTCTimestamp, value: k.c })));
      (p.compare ?? []).forEach((id, k) => {
        const c = (cmp[id] ?? []).filter((x) => x.t >= firstCommon);
        if (!c.length) return hiddenNow.push(`${id} (historique indisponible)`);
        chart.addSeries(LineSeries, { color: COLORS.cmp[k % 4], lineWidth: 2, title: id.split(':')[1] }).setData(c.map((x) => ({ time: x.t as UTCTimestamp, value: x.c })));
      });
    }
    setHidden(hiddenNow);

    // Dessins sauvegardés
    const markers: any[] = [];
    for (const d of drawings) {
      if (d.kind === 'hline') main.createPriceLine({ price: d.data.price, color: '#e0a030', lineWidth: 1, lineStyle: LineStyle.Solid, axisLabelVisible: true, title: d.data.text ?? 'Niveau' });
      if (d.kind === 'zone') {
        main.createPriceLine({ price: d.data.price, color: '#56d4dd', lineStyle: LineStyle.Dashed, axisLabelVisible: true, title: 'Zone' });
        main.createPriceLine({ price: d.data.price2, color: '#56d4dd', lineStyle: LineStyle.Dashed, axisLabelVisible: true, title: 'Zone' });
      }
      if (d.kind === 'trend' && d.data.t1 && d.data.t2 && d.data.t1 !== d.data.t2) {
        const pts = [{ time: d.data.t1, value: d.data.price }, { time: d.data.t2, value: d.data.price2 }].sort((a, b) => a.time - b.time);
        chart.addSeries(LineSeries, { color: '#e0a030', lineWidth: 2, priceLineVisible: false, lastValueVisible: false, crosshairMarkerVisible: false }).setData(pts.map((x) => ({ time: x.time as UTCTimestamp, value: x.value })));
      }
      if (d.kind === 'note' && d.data.t1) markers.push({ time: d.data.t1 as UTCTimestamp, position: 'aboveBar', color: '#e0a030', shape: 'circle', text: d.data.text ?? 'Note' });
    }
    if (markers.length) createSeriesMarkers(main, markers.sort((a, b) => a.time - b.time));

    chart.subscribeCrosshairMove((param) => {
      const d = param.seriesData.get(main) as any;
      if (!d) return setLegend('');
      setLegend(d.open != null ? `O ${fmtPrice(d.open, p.decimals)}  H ${fmtPrice(d.high, p.decimals)}  B ${fmtPrice(d.low, p.decimals)}  C ${fmtPrice(d.close, p.decimals)}` : `${fmtPrice(d.value, p.decimals)}`);
      if (p.syncId && param.time) syncBus.dispatchEvent(new CustomEvent(p.syncId, { detail: { from: p.instrumentId + p.tf, time: param.time } }));
    });
    const onRange = () => {
      const r = chart.timeScale().getVisibleRange();
      if (p.syncId && r) syncBus.dispatchEvent(new CustomEvent(`${p.syncId}:range`, { detail: { from: p.instrumentId + p.tf, range: r } }));
    };
    chart.timeScale().subscribeVisibleTimeRangeChange(onRange);
    const onSync = (e: Event) => {
      const { from, time } = (e as CustomEvent).detail;
      if (from === p.instrumentId + p.tf) return;
      const k = candles.find((x) => x.t === time);
      if (k) chart.setCrosshairPosition(k.c, time, main);
    };
    let syncing = false;
    const onSyncRange = (e: Event) => {
      const { from, range } = (e as CustomEvent).detail;
      if (from === p.instrumentId + p.tf || syncing) return;
      syncing = true;
      try {
        chart.timeScale().setVisibleRange(range);
      } catch {
        /* plage hors données */
      }
      syncing = false;
    };
    if (p.syncId) {
      syncBus.addEventListener(p.syncId, onSync);
      syncBus.addEventListener(`${p.syncId}:range`, onSyncRange);
    }
    return () => {
      if (p.syncId) {
        syncBus.removeEventListener(p.syncId, onSync);
        syncBus.removeEventListener(`${p.syncId}:range`, onSyncRange);
      }
      chart.remove();
      chartRef.current = null;
      mainRef.current = null;
    };
  }, [candles, p.type, p.log, JSON.stringify(p.indicators), JSON.stringify(cmp), drawings, tz, p.syncId]);

  // Outils de dessin : clics sur le graphique
  useEffect(() => {
    const chart = chartRef.current;
    const main = mainRef.current;
    if (!chart || !main || !p.drawTool) return;
    const handler = async (param: any) => {
      if (!param.point || !param.time) return;
      const price = main.coordinateToPrice(param.point.y);
      if (price == null) return;
      const save = async (kind: string, data: any) => {
        await api('/api/drawings', { body: { instrumentId: p.instrumentId, kind, data } });
        const r = await api(`/api/drawings?instrumentId=${encodeURIComponent(p.instrumentId)}`);
        setDrawings(r.drawings);
        p.onDrawn?.();
      };
      if (p.drawTool === 'hline') return save('hline', { price });
      if (p.drawTool === 'note') {
        const text = prompt('Texte de la note');
        if (text) await save('note', { price, t1: param.time, text: text.slice(0, 500) });
        return;
      }
      if (!pending.current) {
        pending.current = { t: param.time, price };
        return;
      }
      const a = pending.current;
      pending.current = null;
      if (p.drawTool === 'zone') return save('zone', { price: a.price, price2: price });
      return save('trend', { price: a.price, t1: a.t, price2: price, t2: param.time });
    };
    chart.subscribeClick(handler);
    return () => chart.unsubscribeClick(handler);
  }, [p.drawTool, candles, drawings]);

  // Mise à jour en direct de la dernière bougie (flux continus uniquement)
  const live = s.candles.get(p.instrumentId);
  const q = s.quotes.get(p.instrumentId);
  useEffect(() => {
    const main = mainRef.current;
    if (!main || !candles?.length || p.staticCandles || p.compare?.length) return;
    const step = TF_SEC[p.tf];
    const last = candles[candles.length - 1];
    let src: { t: number; c: number; h: number; l: number } | null = null;
    if (live?.candle) src = { t: live.candle.t, c: live.candle.c, h: live.candle.h, l: live.candle.l };
    else if (q && (q.last || q.indicative) && q.freshness === 'fresh') {
      const px = Number(q.last ?? q.indicative);
      src = { t: Math.floor(Date.parse(q.quoteTime) / 1000), c: px, h: px, l: px };
    }
    if (!src || src.t < last.t) return;
    const bucket = step >= 604800 ? last.t : Math.floor(src.t / step) * step;
    if (bucket === last.t || src.t < last.t + step) {
      last.h = Math.max(last.h, src.h);
      last.l = Math.min(last.l, src.l);
      last.c = src.c;
    } else {
      candles.push({ t: bucket, o: src.c, h: src.h, l: src.l, c: src.c, v: null });
    }
    const k = candles[candles.length - 1];
    try {
      main.update(p.type === 'candles' ? { time: k.t as UTCTimestamp, open: k.o, high: k.h, low: k.l, close: k.c } : { time: k.t as UTCTimestamp, value: k.c });
    } catch {
      /* ordre temporel non monotone : ignoré */
    }
  }, [live?.candle?.c, live?.candle?.t, q?.last, q?.indicative]);

  const deleteDrawing = async (id: string) => {
    await api(`/api/drawings/${id}`, { method: 'DELETE' });
    setDrawings((d) => d.filter((x) => x.id !== id));
  };

  return (
    <div className="chart-wrap">
      <ErrorBox error={err} onRetry={load} />
      {!candles && !err && <Loading label="Chargement de l’historique…" />}
      {candles && !candles.length && <div className="empty">Aucune bougie disponible pour cette unité de temps.</div>}
      {series?.meta && (
        <p className="chart-meta">
          Historique {series.meta.provider} · {series.meta.adjusted === 'adjusted' ? 'ajusté (divisions)' : series.meta.adjusted === 'not_applicable' ? 'ajustement non applicable' : 'non ajusté'}
          {p.compare?.length ? ' · comparaison en % depuis le premier point commun' : ''}
          {series.meta.note ? ` · ${series.meta.note}` : ''}
        </p>
      )}
      {hidden.length > 0 && <p className="hint">Masqué (données insuffisantes) : {[...new Set(hidden)].join(', ')}</p>}
      {p.drawTool && <p className="hint draw-hint">{p.drawTool === 'trend' || p.drawTool === 'zone' ? 'Touchez deux points du graphique.' : 'Touchez le graphique pour placer.'}</p>}
      <div className="chart-box">
        <div className="legend" aria-live="off">{legend}</div>
        <div ref={el} className="chart" style={{ height: p.height ?? 360 }} />
      </div>
      {drawings.length > 0 && !p.staticCandles && (
        <details className="drawings">
          <summary>Annotations ({drawings.length})</summary>
          <ul>
            {drawings.map((d) => (
              <li key={d.id}>
                {d.kind === 'hline' ? 'Niveau' : d.kind === 'trend' ? 'Tendance' : d.kind === 'zone' ? 'Zone' : 'Note'} {fmtPrice(d.data.price, p.decimals)}
                {d.data.price2 != null ? ` → ${fmtPrice(d.data.price2, p.decimals)}` : ''} {d.data.text ? `« ${d.data.text} »` : ''}
                <button className="btn small ghost" onClick={() => deleteDrawing(d.id)}>Supprimer</button>
              </li>
            ))}
          </ul>
        </details>
      )}
    </div>
  );
}

export const TIMEFRAMES = ['1m', '5m', '15m', '1h', '4h', '1d', '1w', '1M'];
export const TF_LABEL: Record<string, string> = { '1m': '1 min', '5m': '5 min', '15m': '15 min', '1h': '1 h', '4h': '4 h', '1d': '1 j', '1w': '1 sem', '1M': '1 mois' };
export const INDICATORS: [string, string][] = [['sma', 'SMA 20'], ['ema', 'EMA 50'], ['bollinger', 'Bollinger'], ['vwap', 'VWAP séance'], ['rsi', 'RSI'], ['macd', 'MACD'], ['atr', 'ATR']];
export const useTfLabel = () => useMemo(() => TF_LABEL, []);
