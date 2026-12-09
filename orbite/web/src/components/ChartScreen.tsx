import { useEffect, useState } from 'react';
import { api } from '../api';
import { usePrefs } from '../prefs';
import { Chart, INDICATORS, TF_LABEL, TIMEFRAMES } from './Chart';
import { QuoteHeader, useInstrument } from './Instrument';

/** Écran graphique : barre d'outils + 1 à 4 graphiques synchronisés. */
export function ChartScreen({ id, count = 1, onPick }: { id: string; count?: number; onPick?: (id: string) => void }) {
  const { prefs, update } = usePrefs();
  const c = prefs.chart;
  const set = (p: Partial<typeof c>) => update({ chart: { ...c, ...p } });
  const [tool, setTool] = useState<'hline' | 'trend' | 'zone' | 'note' | null>(null);
  const [cmpQuery, setCmpQuery] = useState('');
  const [cmpResults, setCmpResults] = useState<any[]>([]);
  const { inst } = useInstrument(id);
  const extra = (prefs.layout.charts as unknown as string[] | undefined) ?? [];
  const ids = [id, ...extra.filter((x) => x !== id)].slice(0, count);
  while (ids.length < count) ids.push(id);

  useEffect(() => {
    if (!cmpQuery.trim()) return setCmpResults([]);
    const t = setTimeout(() => api(`/api/market/search?q=${encodeURIComponent(cmpQuery)}`).then((r) => setCmpResults(r.results.slice(0, 6))).catch(() => {}), 250);
    return () => clearTimeout(t);
  }, [cmpQuery]);

  return (
    <section className="chart-screen">
      <div className="toolbar" role="toolbar" aria-label="Options du graphique">
        <div className="seg" role="group" aria-label="Unité de temps">
          {TIMEFRAMES.map((tf) => (
            <button key={tf} className={c.tf === tf ? 'on' : ''} aria-pressed={c.tf === tf} onClick={() => set({ tf })}>{TF_LABEL[tf]}</button>
          ))}
        </div>
        <div className="seg" role="group" aria-label="Type">
          <button className={c.type === 'candles' ? 'on' : ''} onClick={() => set({ type: 'candles' })}>Bougies</button>
          <button className={c.type === 'line' ? 'on' : ''} onClick={() => set({ type: 'line' })}>Courbe</button>
          <button className={c.log ? 'on' : ''} aria-pressed={c.log} onClick={() => set({ log: !c.log })}>Log</button>
        </div>
        <details className="menu">
          <summary>Indicateurs</summary>
          {INDICATORS.map(([k, label]) => (
            <label key={k} className="chk"><input type="checkbox" checked={!!c.indicators[k]} onChange={(e) => set({ indicators: { ...c.indicators, [k]: e.target.checked } })} /> {label}</label>
          ))}
        </details>
        <details className="menu">
          <summary>Comparer{c.compare.length ? ` (${c.compare.length})` : ''}</summary>
          <input type="search" placeholder="Ajouter un actif…" value={cmpQuery} onChange={(e) => setCmpQuery(e.target.value)} />
          {cmpResults.map((r) => (
            <button key={r.id} className="btn small ghost" onClick={() => { set({ compare: [...new Set([...c.compare, r.id])].slice(0, 4) }); setCmpQuery(''); }}>{r.symbol} · {r.venueName}</button>
          ))}
          {c.compare.map((x) => (
            <div key={x} className="row">{x} <button className="btn small ghost" onClick={() => set({ compare: c.compare.filter((y) => y !== x) })}>×</button></div>
          ))}
        </details>
        <details className="menu">
          <summary>Dessins{tool ? ' (actif)' : ''}</summary>
        <div className="seg wrap" role="group" aria-label="Dessins">
          {(['hline', 'trend', 'zone', 'note'] as const).map((t) => (
            <button key={t} className={tool === t ? 'on' : ''} aria-pressed={tool === t} onClick={() => setTool(tool === t ? null : t)}>{t === 'hline' ? 'Niveau' : t === 'trend' ? 'Tendance' : t === 'zone' ? 'Zone' : 'Note'}</button>
          ))}
        </div>
        </details>
      </div>
      {count === 1 ? (
        <>
          <Chart instrumentId={id} tf={c.tf} type={c.type} log={c.log} indicators={c.indicators} compare={c.compare} drawTool={tool} onDrawn={() => setTool(null)} decimals={inst?.priceDecimals} height={window.innerHeight < 700 ? 300 : 380} />
        </>
      ) : (
        <div className={`chart-grid n${count}`}>
          {ids.map((cid, k) => (
            <div key={k} className="chart-cell">
              <ChartCellHeader id={cid} onChange={(nid) => { const next = [...ids]; next[k] = nid; update({ layout: { ...prefs.layout, charts: next as any } }); if (k === 0) onPick?.(nid); }} />
              <Chart instrumentId={cid} tf={c.tf} type={c.type} log={c.log} indicators={c.indicators} syncId="desk" drawTool={k === 0 ? tool : null} onDrawn={() => setTool(null)} height={count > 2 ? 230 : 320} />
            </div>
          ))}
        </div>
      )}
    </section>
  );
}

function ChartCellHeader({ id, onChange }: { id: string; onChange: (id: string) => void }) {
  const [q, setQ] = useState('');
  const [res, setRes] = useState<any[]>([]);
  useEffect(() => {
    if (!q) return setRes([]);
    const t = setTimeout(() => api(`/api/market/search?q=${encodeURIComponent(q)}`).then((r) => setRes(r.results.slice(0, 5))).catch(() => {}), 250);
    return () => clearTimeout(t);
  }, [q]);
  return (
    <div className="cell-head">
      <QuoteHeader id={id} mini />
      <details className="menu">
        <summary>Changer</summary>
        <input type="search" value={q} onChange={(e) => setQ(e.target.value)} placeholder="Instrument…" />
        {res.map((r) => <button key={r.id} className="btn small ghost" onClick={() => { onChange(r.id); setQ(''); }}>{r.symbol} · {r.venueName}</button>)}
      </details>
    </div>
  );
}
