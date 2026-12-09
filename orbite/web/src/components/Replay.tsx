import { useEffect, useRef, useState } from 'react';
import { api } from '../api';
import { ALERT_KIND, fmtNum, fmtPrice, fmtTime, ORDER_STATUS, ORDER_TYPE } from '../format';
import { usePrefs } from '../prefs';
import { Chart } from './Chart';
import { OrderTicket } from './OrderTicket';
import { Empty, ErrorBox, SimBanner } from './Status';

/** Replay : bougies figées côté serveur, jamais d'index au-delà du curseur ; portefeuille distinct. */
export function Replay({ id }: { id: string | null }) {
  const { prefs } = usePrefs();
  const [sessions, setSessions] = useState<any[]>([]);
  const [st, setSt] = useState<any>(null);
  const [tf, setTf] = useState('1h');
  const [cash, setCash] = useState('10000');
  const [err, setErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [playing, setPlaying] = useState(false);
  const [speed, setSpeed] = useState(1000);
  const [fired, setFired] = useState<any[]>([]);
  const [ak, setAk] = useState('price_above');
  const [at, setAt] = useState('');
  const stepping = useRef(false);

  const list = () => api('/api/replay').then((r) => setSessions(r.sessions)).catch(() => {});
  useEffect(() => void list(), []);

  const create = async () => {
    if (!id) return;
    setBusy(true);
    setErr(null);
    try {
      setSt(await api('/api/replay', { body: { instrumentId: id, timeframe: tf, bars: 300, warmup: 50, cash } }));
      setFired([]);
      void list();
    } catch (e) {
      setErr((e as Error).message);
    } finally {
      setBusy(false);
    }
  };
  const open = async (sid: string) => setSt(await api(`/api/replay/${sid}`));
  const step = async (n = 1) => {
    if (!st || stepping.current) return;
    stepping.current = true;
    try {
      const r = await api(`/api/replay/${st.session.id}/step`, { body: { n } });
      setSt(r);
      if (r.fired?.length) setFired((f) => [...r.fired, ...f]);
      if (r.session.ended) setPlaying(false);
    } catch (e) {
      setErr((e as Error).message);
      setPlaying(false);
    } finally {
      stepping.current = false;
    }
  };
  useEffect(() => {
    if (!playing) return;
    const t = setInterval(() => void step(1), speed);
    return () => clearInterval(t);
  }, [playing, speed, st?.session.id]);

  const addAlert = async () => {
    const v = Number(at.replace(',', '.'));
    if (!(v > 0)) return setErr('Seuil invalide');
    setSt(await api(`/api/replay/${st.session.id}/alerts`, { body: { kind: ak, threshold: v } }));
    setAt('');
  };
  const del = async () => {
    if (!confirm('Supprimer cette session de replay et son portefeuille ?')) return;
    await api(`/api/replay/${st.session.id}`, { method: 'DELETE' });
    setSt(null);
    void list();
  };

  if (!st)
    return (
      <section className="replay">
        <h2>Replay historique</h2>
        <SimBanner label="REPLAY — portefeuille virtuel séparé, aucune bougie future visible" />
        <p className="hint">Les bougies sont figées au lancement. Le serveur ne transmet jamais une bougie postérieure au curseur ; un ordre passé au curseur n’est évalué qu’à partir de la bougie suivante.</p>
        <ErrorBox error={err} />
        <div className="form grid2">
          <label>Instrument<input value={id ?? ''} readOnly /></label>
          <label>Unité<select value={tf} onChange={(e) => setTf(e.target.value)}>{['1m', '5m', '15m', '1h', '4h', '1d'].map((x) => <option key={x}>{x}</option>)}</select></label>
          <label>Solde virtuel<input inputMode="decimal" value={cash} onChange={(e) => setCash(e.target.value)} /></label>
        </div>
        <button className="btn primary" onClick={create} disabled={!id || busy}>{busy ? 'Chargement des bougies…' : 'Lancer un replay'}</button>
        {sessions.length > 0 && (
          <>
            <h3>Sessions précédentes</h3>
            <ul className="list">
              {sessions.map((s) => (
                <li key={s.id}><button className="link" onClick={() => open(s.id)}>{s.instrument_id} · {s.timeframe} · bougie {s.cursor_index + 1}/{s.candle_count} · {fmtTime(s.created_at, prefs.timezone, true)}</button></li>
              ))}
            </ul>
          </>
        )}
      </section>
    );

  const s = st.session;
  const last = st.candles[st.candles.length - 1];
  const pf = st.portfolio;
  return (
    <section className="replay">
      <SimBanner label="REPLAY — portefeuille virtuel séparé, aucune bougie future visible" />
      <div className="row wrap">
        <b>{st.instrument?.symbol}</b> <span className="badge">{s.timeframe}</span>
        <span>Bougie {s.cursor + 1} / {s.total}</span>
        <span>{last ? fmtTime(new Date(last.t * 1000).toISOString(), prefs.timezone, true) : ''}</span>
        <span className="hint">Source : {s.source?.provider} ({s.source?.status}){s.source?.adjusted ? ', ajusté des divisions' : ''}</span>
      </div>
      <div className="row wrap">
        <button className="btn small" onClick={() => setPlaying(!playing)} disabled={s.ended}>{playing ? 'Pause' : 'Lecture'}</button>
        <button className="btn small" onClick={() => step(1)} disabled={s.ended || playing}>+1</button>
        <button className="btn small" onClick={() => step(10)} disabled={s.ended || playing}>+10</button>
        <select value={speed} onChange={(e) => setSpeed(Number(e.target.value))} aria-label="Vitesse">
          <option value={2000}>Lent</option><option value={1000}>Normal</option><option value={300}>Rapide</option>
        </select>
        <button className="btn small ghost" onClick={() => setSt(null)}>Sessions</button>
        <button className="btn small ghost" onClick={del}>Supprimer</button>
      </div>
      {s.ended && <p className="warn">Fin du replay : toutes les bougies ont été révélées.</p>}
      <ErrorBox error={err} />
      <Chart instrumentId={s.instrumentId} tf={s.timeframe} type={prefs.chart.type} log={prefs.chart.log} indicators={prefs.chart.indicators} staticCandles={st.candles} height={320} decimals={st.instrument?.priceDecimals} timezone={prefs.timezone} />
      <div className="cols">
        <div className="card">
          <h3>Portefeuille du replay</h3>
          {pf && (
            <>
              <p>Valeur : <b>{pf.valuation.equity == null ? 'valorisation incomplète' : `${fmtPrice(pf.valuation.equity, 2)} ${pf.account.baseCurrency}`}</b> (départ {fmtPrice(pf.account.initialCash, 2)})</p>
              <p>Espèces : {Object.entries(pf.cash).map(([c, v]) => `${fmtNum(v as string, 2)} ${c}`).join(', ')}</p>
              {pf.positions.filter((p: any) => p.open).map((p: any) => (
                <p key={p.instrumentId}>{fmtNum(p.qty, 8)} {p.instrument?.symbol ?? p.instrumentId} · PRU {fmtPrice(p.avgCost)} · latente {fmtNum(p.unrealizedPnl, 2)} · réalisée {fmtNum(p.realizedPnl, 2)}</p>
              ))}
            </>
          )}
          <h4>Ordres</h4>
          {!st.orders.length && <Empty>Aucun ordre dans ce replay.</Empty>}
          <ul className="list">
            {st.orders.map((o: any) => (
              <li key={o.id}>
                {o.side === 'buy' ? 'Achat' : 'Vente'} {fmtNum(o.qty, 8)} {ORDER_TYPE[o.type]} {o.limit_price ? `@ ${fmtPrice(o.limit_price)}` : ''} — <b>{ORDER_STATUS[o.status]}</b> {o.reject_reason ? `(${o.reject_reason})` : ''} <small>soumis à la bougie {Number(o.replay_idx) + 1}</small>
              </li>
            ))}
          </ul>
        </div>
        <div className="card">
          {!s.ended && <OrderTicket id={s.instrumentId} replaySession={s.id} onDone={(r) => r && setSt(r)} />}
          <h4>Alertes du replay</h4>
          <div className="row">
            <select value={ak} onChange={(e) => setAk(e.target.value)}>{['price_above', 'price_below', 'cross_up', 'cross_down'].map((k) => <option key={k} value={k}>{ALERT_KIND[k]}</option>)}</select>
            <input inputMode="decimal" value={at} onChange={(e) => setAt(e.target.value)} placeholder="Seuil" />
            <button className="btn small" onClick={addAlert}>Ajouter</button>
          </div>
          <ul className="list">
            {s.alerts.map((a: any) => <li key={a.id}>{ALERT_KIND[a.kind]} {a.threshold} — {a.active ? 'active' : a.fired ? `déclenchée bougie ${a.fired.idx + 1}` : 'inactive'}</li>)}
            {fired.map((f) => <li key={f.alertId + f.idx} className="up">{f.message}</li>)}
          </ul>
        </div>
      </div>
    </section>
  );
}
