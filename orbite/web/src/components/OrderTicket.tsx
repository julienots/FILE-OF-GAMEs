import { useEffect, useState } from 'react';
import { api, newRef } from '../api';
import { useQuote } from '../store';
import { fmtNum, fmtPrice, ORDER_STATUS } from '../format';
import { DataBadge, ErrorBox, FreshBadge, SimBanner } from './Status';
import { useInstrument } from './Instrument';

/** Ticket d'ordre SIMULÉ : quantité ou montant, type, estimation des frais et de l'exposition. */
export function OrderTicket({ id, replaySession, onDone }: { id: string; replaySession?: string; onDone?: (r: any) => void }) {
  const { inst } = useInstrument(id);
  const q = useQuote(replaySession ? null : id);
  const [side, setSide] = useState<'buy' | 'sell'>('buy');
  const [type, setType] = useState<'market' | 'limit' | 'stop' | 'stop_limit'>('market');
  const [mode, setMode] = useState<'qty' | 'amount'>('qty');
  const [val, setVal] = useState('');
  const [limit, setLimit] = useState('');
  const [stop, setStop] = useState('');
  const [tif, setTif] = useState<'gtc' | 'day' | 'ioc'>('gtc');
  const [preview, setPreview] = useState<any>(null);
  const [err, setErr] = useState<string | null>(null);
  const [result, setResult] = useState<any>(null);
  const [busy, setBusy] = useState(false);
  const [confirming, setConfirming] = useState<string | null>(null); // client_ref figé pendant la confirmation

  const body = () => ({
    instrumentId: id,
    side,
    type,
    ...(mode === 'qty' ? { qty: val.replace(',', '.') } : { amount: val.replace(',', '.') }),
    ...(type === 'limit' || type === 'stop_limit' ? { limitPrice: limit.replace(',', '.') } : {}),
    ...(type === 'stop' || type === 'stop_limit' ? { stopPrice: stop.replace(',', '.') } : {}),
    tif,
  });

  useEffect(() => {
    setPreview(null);
    if (replaySession || !val || !/^\d+([.,]\d+)?$/.test(val)) return;
    const t = setTimeout(() => api('/api/sim/preview', { body: body() }).then(setPreview).catch((e) => setPreview({ ok: false, error: e.message })), 300);
    return () => clearTimeout(t);
  }, [id, side, type, mode, val, limit, stop, tif, q?.last]);

  const submit = async () => {
    if (!confirming) return setConfirming(newRef());
    setBusy(true);
    setErr(null);
    try {
      const url = replaySession ? `/api/replay/${replaySession}/orders` : '/api/sim/orders';
      const payload = { ...body(), clientRef: confirming };
      if (replaySession) delete (payload as any).instrumentId;
      const r = await api(url, { body: payload });
      setResult(replaySession ? { order: r.orders?.[0] } : r);
      onDone?.(r);
      setConfirming(null);
      setVal('');
    } catch (e) {
      // Même client_ref conservé : une nouvelle tentative ne crée pas de doublon.
      setErr((e as Error).message);
    } finally {
      setBusy(false);
    }
  };

  if (!inst) return null;
  return (
    <section className="ticket" aria-label="Ticket d’ordre simulé">
      <SimBanner label={replaySession ? 'REPLAY — portefeuille du replay, isolé du principal' : 'SIMULATION — argent virtuel, aucun ordre réel'} />
      {inst?.assetClass === 'future' && (
        <p className="hint">Future simulé simplement : 1 unité = 1 × le cours ({inst.currency}), sans multiplicateur de contrat, sans marge ni levier, sans échéance (contrat continu).</p>
      )}
      <div className="seg big" role="group" aria-label="Sens">
        <button className={side === 'buy' ? 'on buy' : ''} onClick={() => setSide('buy')}>Acheter</button>
        <button className={side === 'sell' ? 'on sell' : ''} onClick={() => setSide('sell')}>Vendre</button>
      </div>
      <label>Type
        <select value={type} onChange={(e) => setType(e.target.value as any)}>
          <option value="market">Au marché</option>
          <option value="limit">À cours limité</option>
          <option value="stop">Stop</option>
          <option value="stop_limit">Stop limite</option>
        </select>
      </label>
      <div className="seg" role="group" aria-label="Saisie">
        <button className={mode === 'qty' ? 'on' : ''} onClick={() => setMode('qty')}>Quantité</button>
        <button className={mode === 'amount' ? 'on' : ''} onClick={() => setMode('amount')}>Montant ({inst.currency})</button>
      </div>
      <label>{mode === 'qty' ? `Quantité (pas ${inst.quantityDecimals} déc.)` : `Montant en ${inst.currency}`}
        <input inputMode="decimal" value={val} onChange={(e) => setVal(e.target.value)} placeholder="0" />
      </label>
      {(type === 'limit' || type === 'stop_limit') && <label>Prix limite ({inst.currency})<input inputMode="decimal" value={limit} onChange={(e) => setLimit(e.target.value)} /></label>}
      {(type === 'stop' || type === 'stop_limit') && <label>Déclenchement ({inst.currency})<input inputMode="decimal" value={stop} onChange={(e) => setStop(e.target.value)} /></label>}
      <label>Validité
        <select value={tif} onChange={(e) => setTif(e.target.value as any)}>
          <option value="gtc">Jusqu’à annulation</option>
          <option value="day">24 heures</option>
          <option value="ioc">Immédiat ou annulé</option>
        </select>
      </label>
      {!replaySession && q && (
        <div className="row">
          <DataBadge status={q.status} /> <FreshBadge q={q} />
          {q.freshness !== 'fresh' && <span className="warn">Exécution bloquée tant qu’une cotation exploitable n’est pas revenue.</span>}
        </div>
      )}
      {preview && (
        <div className="preview">
          {preview.ok === false && preview.error ? <p className="warn">{preview.error}</p> : null}
          {preview.qty && (
            <dl>
              <div><dt>Quantité</dt><dd>{fmtNum(preview.qty, 8)}</dd></div>
              <div><dt>Prix de référence</dt><dd>{fmtPrice(preview.refPrice, inst.priceDecimals)} {preview.currency}</dd></div>
              <div><dt>Notionnel estimé</dt><dd>{preview.notional} {preview.currency}</dd></div>
              <div><dt>Frais estimés</dt><dd>{preview.fee} {preview.currency} <small>({preview.model.feeBps} pb, slippage {preview.model.slippageBps} pb)</small></dd></div>
              <div><dt>Position après</dt><dd>{fmtNum(preview.positionAfter, 8)} · exposition ≈ {preview.exposureAfter} {preview.currency}</dd></div>
              <div><dt>Liquidités {preview.currency}</dt><dd>{fmtNum(preview.cashAvailable, 2)}</dd></div>
            </dl>
          )}
        </div>
      )}
      {confirming && (
        <div className="confirm" role="alertdialog" aria-label="Confirmation">
          <p><b>Confirmer l’ordre SIMULÉ :</b> {side === 'buy' ? 'achat' : 'vente'} {mode === 'qty' ? val : `${val} ${inst.currency} de`} {inst.symbol} ({inst.venueName}), {type === 'market' ? 'au marché' : type}.</p>
          <button className="btn ghost" onClick={() => setConfirming(null)} disabled={busy}>Modifier</button>
        </div>
      )}
      <ErrorBox error={err} />
      <button className={`btn primary ${side}`} onClick={submit} disabled={busy || !val || (!replaySession && preview?.ok === false)}>
        {busy ? 'Envoi…' : confirming ? 'Confirmer (simulation)' : side === 'buy' ? 'Acheter (simulation)' : 'Vendre (simulation)'}
      </button>
      {result?.order && (
        <p className="result-line" role="status">
          Ordre {ORDER_STATUS[result.order.status] ?? result.order.status}
          {result.order.avg_fill_price ? ` à ${fmtPrice(result.order.avg_fill_price, inst.priceDecimals)}` : ''}
          {result.order.reject_reason ? ` — ${result.order.reject_reason}` : ''}
          {result.order.note ? ` — ${result.order.note}` : ''}
          {result.duplicate ? ' (déjà reçu : aucun doublon créé)' : ''}
        </p>
      )}
    </section>
  );
}
