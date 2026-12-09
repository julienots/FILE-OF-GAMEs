import { useEffect, useState } from 'react';
import { api } from '../api';
import { CLASS_LABEL, fmtPrice } from '../format';
import { DataBadge, ErrorBox, SessionBadge } from './Status';

export function Search({ onOpen, onAdd }: { onOpen: (id: string) => void; onAdd: (id: string) => void }) {
  const [q, setQ] = useState('');
  const [res, setRes] = useState<any[]>([]);
  const [err, setErr] = useState<string | null>(null);
  const [remoteErr, setRemoteErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const run = async (remote = false) => {
    if (!q.trim()) return setRes([]);
    setBusy(true);
    setErr(null);
    try {
      const r = await api(`/api/market/search?q=${encodeURIComponent(q.trim())}${remote ? '&remote=1' : ''}`);
      setRes(r.results);
      setRemoteErr(r.remoteError);
    } catch (e) {
      setErr((e as Error).message);
    } finally {
      setBusy(false);
    }
  };
  useEffect(() => {
    const t = setTimeout(() => void run(false), 250);
    return () => clearTimeout(t);
  }, [q]);
  return (
    <section className="search">
      <div className="search-bar">
        <input type="search" inputMode="search" placeholder="Rechercher : BTC, AAPL, EUR/USD, Airbus…" value={q} onChange={(e) => setQ(e.target.value)} aria-label="Rechercher un instrument" />
        <button className="btn" onClick={() => run(true)} disabled={busy || !q.trim()} title="Interroge Twelve Data (consomme 1 crédit)">Étendre</button>
      </div>
      <p className="hint">Recherche locale dans le catalogue vérifié. « Étendre » interroge Twelve Data : les places hors clé démo restent marquées tant qu’aucune cotation n’a été reçue.</p>
      <ErrorBox error={err} />
      {remoteErr && <p className="warn">Recherche fournisseur : {remoteErr}</p>}
      <ul className="results">
        {res.map((r) => (
          <li key={r.id}>
            <button className="result" onClick={() => onOpen(r.id)}>
              <span className="sym">{r.symbol}</span>
              <span className="name">{r.name}</span>
              <span className="meta">
                {CLASS_LABEL[r.assetClass] ?? r.assetClass} · {r.venueName} · {r.currency} · {r.providerName}
              </span>
              <span className="row">
                <DataBadge status={r.quote?.status ?? 'INDISPONIBLE'} />
                <SessionBadge s={r.session} />
                {r.collision && <span className="badge warn" title="Même symbole sur plusieurs places : vérifiez la place et la devise">Homonyme</span>}
                {r.quote?.last || r.quote?.indicative ? <span className="px">{fmtPrice(r.quote.last ?? r.quote.indicative, r.priceDecimals)}</span> : null}
              </span>
            </button>
            <button className="btn small" onClick={() => onAdd(r.id)} aria-label={`Ajouter ${r.symbol} à la watchlist`}>+ Liste</button>
          </li>
        ))}
        {q && !busy && !res.length && <li className="empty">Aucun résultat dans le catalogue. Essayez « Étendre ».</li>}
      </ul>
    </section>
  );
}
