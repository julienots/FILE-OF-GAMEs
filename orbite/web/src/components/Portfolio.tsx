import { useEffect, useRef, useState } from 'react';
import { createChart, LineSeries, type UTCTimestamp } from 'lightweight-charts';
import { api } from '../api';
import { fmtNum, fmtPrice, fmtTime, ORDER_STATUS, ORDER_TYPE } from '../format';
import { usePrefs } from '../prefs';
import { useStore } from '../store';
import { Empty, ErrorBox, Loading, SimBanner } from './Status';

export function Portfolio({ onOpen }: { onOpen: (id: string) => void }) {
  const [p, setP] = useState<any>(null);
  const [orders, setOrders] = useState<any[]>([]);
  const [err, setErr] = useState<string | null>(null);
  const [showClosed, setShowClosed] = useState(false);
  const { prefs } = usePrefs();
  const s = useStore();
  const reload = async () => {
    try {
      const [pf, o] = await Promise.all([api('/api/sim/portfolio'), api('/api/sim/orders')]);
      setP(pf);
      setOrders(o.orders);
      setErr(null);
    } catch (e) {
      setErr((e as Error).message);
    }
  };
  useEffect(() => {
    void reload();
    const t = setInterval(reload, prefs.dataSaver ? 30_000 : 10_000);
    return () => clearInterval(t);
  }, [s.orderVersion, prefs.dataSaver]);
  const reset = async () => {
    const cash = prompt('Nouveau solde virtuel (efface positions et ordres)', p?.account.initialCash ?? '100000');
    if (!cash) return;
    const cur = prompt('Devise de base (USD, EUR, GBP, CHF, JPY)', p?.account.baseCurrency ?? 'USD');
    if (!cur) return;
    try {
      setP(await api('/api/sim/reset', { body: { cash, currency: cur.toUpperCase() } }));
      setOrders([]);
    } catch (e) {
      setErr((e as Error).message);
    }
  };
  if (!p) return err ? <ErrorBox error={err} onRetry={reload} /> : <Loading />;
  const v = p.valuation;
  const open = p.positions.filter((x: any) => x.open);
  const closed = p.positions.filter((x: any) => !x.open);
  return (
    <section className="portfolio">
      <SimBanner label={`SIMULATION — solde virtuel initial ${fmtNum(p.account.initialCash, 2)} ${p.account.baseCurrency}`} />
      <ErrorBox error={err} onRetry={reload} />
      <div className="kpis">
        <div><span>Valeur nette</span><b>{v.equity != null ? `${fmtPrice(v.equity)} ${p.account.baseCurrency}` : 'incomplète'}</b></div>
        <div><span>Performance nette</span><b className={Number(p.performance.netReturnPct) >= 0 ? 'up' : 'down'}>{p.performance.netReturnPct != null ? `${p.performance.netReturnPct} %` : '—'}</b></div>
        <div><span>Drawdown max</span><b>{p.performance.maxDrawdownPct != null ? `${p.performance.maxDrawdownPct} %` : '—'}</b></div>
      </div>
      {v.incomplete && (
        <p className="warn">
          Valorisation incomplète : {v.missingRates.length ? `taux de conversion manquant pour ${v.missingRates.join(', ')}` : ''}
          {v.missingRates.length && p.positions.some((x: any) => x.open && x.price == null) ? ' ; ' : ''}
          {p.positions.some((x: any) => x.open && x.price == null) ? 'prix indisponible pour une position' : ''}.
          Aucun total converti n’est affiché plutôt qu’un total faux.
        </p>
      )}
      <h3>Par devise</h3>
      <table className="tbl">
        <thead><tr><th>Devise</th><th>Liquidités</th><th>Valeur positions</th><th>P&L latent</th><th>P&L réalisé</th></tr></thead>
        <tbody>
          {Object.entries(v.byCurrency).map(([c, b]: any) => (
            <tr key={c}><td>{c}</td><td>{fmtNum(b.cash, 2)}</td><td>{fmtNum(b.marketValue, 2)}</td><td className={Number(b.unrealized) >= 0 ? 'up' : 'down'}>{fmtNum(b.unrealized, 2)}</td><td className={Number(b.realized) >= 0 ? 'up' : 'down'}>{fmtNum(b.realized, 2)}</td></tr>
          ))}
        </tbody>
      </table>
      <EquityCurve points={p.performance.points} />
      <h3>Positions ouvertes</h3>
      {!open.length && <Empty>Aucune position ouverte.</Empty>}
      <table className="tbl">
        <thead><tr><th>Instrument</th><th>Qté</th><th>Coût moyen</th><th>Prix</th><th>Exposition</th><th>Latent</th></tr></thead>
        <tbody>
          {open.map((x: any) => (
            <tr key={x.instrumentId} onClick={() => onOpen(x.instrumentId)} className="clickable">
              <td>{x.instrument?.symbol}<small> {x.instrument?.venueName}</small>{x.quote && x.quote.freshness !== 'fresh' && <span className={`badge fr-${x.quote.freshness}`}>!</span>}</td>
              <td>{fmtNum(x.qty, 8)}</td><td>{fmtPrice(x.avgCost, x.instrument?.priceDecimals)}</td><td>{fmtPrice(x.price, x.instrument?.priceDecimals)}</td>
              <td>{x.marketValue != null ? `${fmtNum(x.marketValue, 2)} ${x.currency}` : 'prix indisponible'}</td>
              <td className={Number(x.unrealizedPnl) >= 0 ? 'up' : 'down'}>{x.unrealizedPnl != null ? fmtNum(x.unrealizedPnl, 2) : '—'}</td>
            </tr>
          ))}
        </tbody>
      </table>
      <label className="chk"><input type="checkbox" checked={showClosed} onChange={(e) => setShowClosed(e.target.checked)} /> Positions fermées ({closed.length})</label>
      {showClosed && (
        <table className="tbl"><tbody>{closed.map((x: any) => <tr key={x.instrumentId}><td>{x.instrument?.symbol}</td><td>P&L réalisé {fmtNum(x.realizedPnl, 2)} {x.currency}</td></tr>)}</tbody></table>
      )}
      <h3>Ordres</h3>
      {!orders.length && <Empty>Aucun ordre.</Empty>}
      <ul className="list">
        {orders.map((o) => (
          <li key={o.id}>
            <div>
              <b className={o.side === 'buy' ? 'up' : 'down'}>{o.side === 'buy' ? 'Achat' : 'Vente'}</b> {fmtNum(o.qty, 8)} {o.instrument?.symbol} · {ORDER_TYPE[o.type]}
              {o.limit_price ? ` lim. ${fmtPrice(o.limit_price)}` : ''}{o.stop_price ? ` stop ${fmtPrice(o.stop_price)}` : ''}
            </div>
            <div className="row">
              <span className={`badge os-${o.status}`}>{ORDER_STATUS[o.status]}</span>
              {Number(o.filled_qty) > 0 && <small>exécuté {fmtNum(o.filled_qty, 8)} à {fmtPrice(o.avg_fill_price)} · frais {fmtNum(o.fees, 4)}</small>}
              <small>{fmtTime(o.created_at, prefs.timezone, true)}</small>
              {(o.reject_reason || o.note) && <small className="warn">{o.reject_reason ?? o.note}</small>}
              {['pending', 'partially_filled'].includes(o.status) && <button className="btn small" onClick={() => api(`/api/sim/orders/${o.id}`, { method: 'DELETE' }).then(reload).catch((e) => setErr(e.message))}>Annuler</button>}
            </div>
          </li>
        ))}
      </ul>
      <button className="btn ghost" onClick={reset}>Réinitialiser le solde virtuel…</button>
      <BrokerStatus />
    </section>
  );
}

function EquityCurve({ points }: { points: any[] }) {
  const el = useRef<HTMLDivElement>(null);
  const pts = points.filter((x) => x.equity != null);
  useEffect(() => {
    if (!el.current || pts.length < 2) return;
    const chart = createChart(el.current, { autoSize: true, layout: { background: { color: 'transparent' }, textColor: '#c9d4df' }, grid: { vertLines: { visible: false }, horzLines: { color: '#1e2731' } }, timeScale: { timeVisible: true } });
    const seen = new Set<number>();
    chart.addSeries(LineSeries, { color: '#56d4dd', lineWidth: 2 }).setData(
      pts.map((x) => ({ time: Math.floor(Date.parse(x.t) / 1000) as UTCTimestamp, value: Number(x.equity) })).filter((x) => !seen.has(x.time) && seen.add(x.time)),
    );
    chart.timeScale().fitContent();
    return () => chart.remove();
  }, [pts.length]);
  if (pts.length < 2) return <p className="hint">Courbe de performance : apparaît après plusieurs relevés (à chaque exécution et chaque minute avec positions ouvertes).</p>;
  return <div ref={el} className="equity" style={{ height: 160 }} aria-label="Courbe de valeur nette" />;
}

function BrokerStatus() {
  const [b, setB] = useState<any>(null);
  useEffect(() => {
    api('/api/broker/status').then(setB).catch((e) => setB({ connected: false, reason: e.message }));
  }, []);
  if (!b) return null;
  return (
    <div className="card broker">
      <h3>Courtage réel <span className={`badge ${b.connected ? 'st-DIRECT' : ''}`}>{b.connected ? `connecté (${b.environment === 'paper' ? 'BAC À SABLE' : 'ARGENT RÉEL'})` : 'non connecté'}</span></h3>
      <p className="hint">{b.connected ? `Compte ${b.account?.status}, liquidités ${b.account?.cash} ${b.account?.currency}. Levier : ${b.leverage}.` : b.reason}</p>
      <p className="hint">Module indépendant de la simulation. L’ouverture du compte, l’éligibilité et les contrôles d’identité relèvent du courtier.</p>
    </div>
  );
}
