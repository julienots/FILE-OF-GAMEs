import { useState } from 'react';
import { api } from '../api';
import { fmtNum } from '../format';
import { ErrorBox } from './Status';

export function Backtest({ id }: { id: string | null }) {
  const [tf, setTf] = useState('1h');
  const [kind, setKind] = useState<'sma_cross' | 'rsi_reversion'>('sma_cross');
  const [fast, setFast] = useState('10');
  const [slow, setSlow] = useState('30');
  const [grid, setGrid] = useState(true);
  const [fee, setFee] = useState('10');
  const [slip, setSlip] = useState('5');
  const [valPct, setValPct] = useState('30');
  const [r, setR] = useState<any>(null);
  const [err, setErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  if (!id) return null;
  const run = async () => {
    setBusy(true);
    setErr(null);
    try {
      const strategy = kind === 'sma_cross' ? { kind, fast: Number(fast), slow: Number(slow) } : { kind, period: 14, buyBelow: Number(fast), sellAbove: Number(slow) };
      const g = grid
        ? kind === 'sma_cross'
          ? [5, 10, 20].flatMap((f) => [30, 50].map((s) => ({ kind, fast: f, slow: s })))
          : [25, 30].flatMap((b) => [65, 70].map((s) => ({ kind, period: 14, buyBelow: b, sellAbove: s })))
        : undefined;
      setR(await api('/api/backtest', { body: { instrumentId: id, timeframe: tf, bars: 1000, strategy, grid: g, validationPct: Number(valPct), feeBps: Number(fee), slippageBps: Number(slip) } }));
    } catch (e) {
      setErr((e as Error).message);
    } finally {
      setBusy(false);
    }
  };
  const Sum = ({ t, s }: { t: string; s: any }) =>
    s ? (
      <tr><td>{t}</td><td>{s.from.slice(0, 10)} → {s.to.slice(0, 10)}</td><td>{s.trades}</td><td className={s.netReturnPct >= 0 ? 'up' : 'down'}>{s.netReturnPct} %</td><td>{s.buyHoldReturnPct} %</td><td>{s.maxDrawdownPct} %</td><td>{s.winRatePct ?? '—'} %</td><td>{fmtNum(s.totalFees, 2)}</td></tr>
    ) : null;
  return (
    <section className="card backtest">
      <h3>Backtest <small>{id}</small></h3>
      <div className="form grid2">
        <label>Unité<select value={tf} onChange={(e) => setTf(e.target.value)}>{['5m', '15m', '1h', '4h', '1d'].map((x) => <option key={x}>{x}</option>)}</select></label>
        <label>Règle<select value={kind} onChange={(e) => setKind(e.target.value as any)}><option value="sma_cross">Croisement de moyennes</option><option value="rsi_reversion">RSI : retour à la moyenne</option></select></label>
        <label>{kind === 'sma_cross' ? 'SMA rapide' : 'Achat si RSI <'}<input inputMode="numeric" value={fast} onChange={(e) => setFast(e.target.value)} /></label>
        <label>{kind === 'sma_cross' ? 'SMA lente' : 'Vente si RSI >'}<input inputMode="numeric" value={slow} onChange={(e) => setSlow(e.target.value)} /></label>
        <label>Frais (pb)<input inputMode="numeric" value={fee} onChange={(e) => setFee(e.target.value)} /></label>
        <label>Slippage (pb)<input inputMode="numeric" value={slip} onChange={(e) => setSlip(e.target.value)} /></label>
        <label>Validation (%)<input inputMode="numeric" value={valPct} onChange={(e) => setValPct(e.target.value)} /></label>
        <label className="chk"><input type="checkbox" checked={grid} onChange={(e) => setGrid(e.target.checked)} /> Réglage par grille (période de réglage seulement)</label>
      </div>
      <button className="btn primary small" onClick={run} disabled={busy}>{busy ? 'Calcul…' : 'Lancer'}</button>
      <ErrorBox error={err} />
      {r?.insufficient && <p className="warn">{r.message}</p>}
      {r && !r.insufficient && (
        <div className="bt-result">
          <p className="warn">Résultat simulé sur données passées : ce n’est ni une prévision ni une promesse de rendement.</p>
          <p>Univers : {r.universe.instrument.symbol} ({r.universe.instrument.venueName}), données {r.universe.dataStatus}, {r.universe.provider}. Période {r.period.from.slice(0, 16)} → {r.period.to.slice(0, 16)}, {r.period.bars} bougies {r.period.timeframe}.</p>
          <p>Règle retenue : {JSON.stringify(r.rules.chosen)}. {r.rules.execution}</p>
          <p>Coûts : frais {r.costs.feeBps} pb, slippage {r.costs.slippageBps} pb, spread {r.costs.spreadBps} pb.</p>
          <p>Contrôle de fuite de données futures : <b className={r.lookahead.ok ? 'up' : 'down'}>{r.lookahead.ok ? 'aucune fuite détectée' : 'FUITE DÉTECTÉE'}</b> ({r.lookahead.method})</p>
          <table className="tbl small">
            <thead><tr><th>Période</th><th>Dates</th><th>Trades</th><th>Net</th><th>Achat-conservation</th><th>Drawdown</th><th>Gagnants</th><th>Frais</th></tr></thead>
            <tbody><Sum t="Réglage" s={r.train} /><Sum t="Validation" s={r.validation} /><Sum t="Complète" s={r.full} /></tbody>
          </table>
          <details><summary>Limites du jeu de données</summary><ul>{r.limits.map((l: string) => <li key={l}>{l}</li>)}</ul></details>
        </div>
      )}
    </section>
  );
}
