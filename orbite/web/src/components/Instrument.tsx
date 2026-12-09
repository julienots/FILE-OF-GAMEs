import { useEffect, useState } from 'react';
import { api } from '../api';
import { store, useQuote } from '../store';
import { CLASS_LABEL, fmtAge, fmtNum, fmtPct, fmtPrice, fmtTime } from '../format';
import { usePrefs } from '../prefs';
import { changeOf, addToWatchlist } from './Watchlist';
import { DataBadge, ErrorBox, FreshBadge, Provenance, SessionBadge } from './Status';

export function useInstrument(id: string | null) {
  const [inst, setInst] = useState<any>(null);
  const [provider, setProvider] = useState<any>(null);
  const [err, setErr] = useState<string | null>(null);
  useEffect(() => {
    if (!id) return;
    setErr(null);
    api(`/api/market/instruments/${encodeURIComponent(id)}`)
      .then((r) => {
        setInst(r.instrument);
        setProvider(r.provider);
        store.instruments.set(id, r.instrument);
      })
      .catch((e) => setErr(e.message));
  }, [id]);
  return { inst, provider, err };
}

/** En-tête de cotation : dernier prix négocié, bid, ask, prix indicatif, statut et provenance. */
export function QuoteHeader({ id, compact = false, mini = false }: { id: string; compact?: boolean; mini?: boolean }) {
  const { inst, provider, err } = useInstrument(id);
  const q = useQuote(id);
  useEffect(() => store.want([id]), [id]);
  const [added, setAdded] = useState(false);
  const { prefs } = usePrefs();
  if (err) return <ErrorBox error={err} />;
  if (!inst) return null;
  const ch = changeOf(q, inst);
  const d = inst.priceDecimals;
  const main = q?.last ?? q?.indicative;
  if (mini)
    return (
      <div className="quote-mini" aria-label={`Cotation ${inst.symbol}`}>
        <b>{inst.symbol}</b>
        <span className={`px ${q?.freshness !== 'fresh' ? 'dim' : ''}`}>{fmtPrice(main, d)} {inst.currency}</span>
        <span className={`chg ${ch.pct == null ? '' : ch.pct >= 0 ? 'up' : 'down'}`}>{fmtPct(ch.pct)}</span>
        <DataBadge status={q?.status ?? 'INDISPONIBLE'} />
        {q && <FreshBadge q={q} />}
      </div>
    );
  return (
    <section className={`quote-head ${compact ? 'compact' : ''}`} aria-label={`Cotation ${inst.symbol}`}>
      <div className="qh-top">
        <div>
          <h2>{inst.symbol} <small>{inst.name}</small></h2>
          <div className="row">
            <span className="badge">{CLASS_LABEL[inst.assetClass] ?? inst.assetClass}</span>
            <DataBadge status={q?.status ?? 'INDISPONIBLE'} />
            {q && <FreshBadge q={q} />}
            <SessionBadge s={q?.session ?? inst.session} />
            {inst.meta?.tradable === false && <span className="badge warn">Consultable, non négociable</span>}
            {inst.assetClass === 'future' && <span className="badge">Contrat continu</span>}
          </div>
        </div>
        <div className="qh-price">
          <div className={`big ${q?.freshness !== 'fresh' ? 'dim' : ''}`}>{fmtPrice(main, d)} <small>{inst.currency}</small></div>
          <div className={`chg ${ch.pct == null ? '' : ch.pct >= 0 ? 'up' : 'down'}`}>{fmtPct(ch.pct)} {ch.period && <small className="period">({ch.period === '24 h' ? '24 h glissantes' : 'depuis la clôture précédente'})</small>}</div>
        </div>
      </div>
      <div className="qh-grid">
        <div><span>Dernier négocié</span><b>{q?.last ? fmtPrice(q.last, d) : 'non fourni'}</b></div>
        <div><span>Bid</span><b>{q?.bid ? fmtPrice(q.bid, d) : 'non fourni'}</b></div>
        <div><span>Ask</span><b>{q?.ask ? fmtPrice(q.ask, d) : 'non fourni'}</b></div>
        <div><span>Indicatif</span><b>{q?.indicative ? fmtPrice(q.indicative, d) : '—'}</b></div>
        <div><span>Volume</span><b>{q?.volume ? `${fmtNum(q.volume, 2)}${inst.provider === 'coinbase' ? ' (24 h)' : ' (jour)'}` : 'non fourni'}</b></div>
      </div>
      {!compact && (
        <details className="qh-more" open={window.matchMedia('(min-width: 900px)').matches}>
          <summary>
            Source : {provider?.name ?? inst.provider} · {inst.venueName} · cotation {q ? `${fmtTime(q.quoteTime, prefs.timezone)} (${fmtAge(q.quoteTime) || '—'})` : 'en attente'}
          </summary>
          <Provenance q={q} inst={inst} />
          <p className="hint">
            {inst.sessionSource}. Carnet d’ordres et transactions non affichés : le flux intégré ne les fournit pas.
            {provider?.error ? ` Fournisseur : ${provider.error}.` : ''}
          </p>
          <button className="btn small" onClick={() => addToWatchlist(id).then(() => setAdded(true))} disabled={added}>
            {added ? 'Dans la watchlist' : '+ Watchlist'}
          </button>
        </details>
      )}
    </section>
  );
}
