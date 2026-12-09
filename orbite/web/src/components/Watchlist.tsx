import { useEffect, useMemo, useState } from 'react';
import { api } from '../api';
import { store, useStore } from '../store';
import { fmtPct, fmtPrice } from '../format';
import { DataBadge, Empty, ErrorBox, FreshBadge } from './Status';

export function changeOf(q: any, inst: any): { pct: number | null; period: string } {
  const px = Number(q?.last ?? q?.indicative);
  if (!q || !isFinite(px)) return { pct: null, period: '' };
  if (q.open24h && inst?.provider === 'coinbase') return { pct: (px / Number(q.open24h) - 1) * 100, period: '24 h' };
  if (q.prevClose) return { pct: (px / Number(q.prevClose) - 1) * 100, period: 'veille' };
  return { pct: null, period: '' };
}

export function useWatchlists() {
  const [lists, setLists] = useState<any[]>([]);
  const [err, setErr] = useState<string | null>(null);
  const reload = () => api('/api/watchlists').then((r) => setLists(r.watchlists)).catch((e) => setErr(e.message));
  useEffect(() => {
    void reload();
    const h = () => void reload();
    window.addEventListener('orbite:watchlist', h);
    return () => window.removeEventListener('orbite:watchlist', h);
  }, []);
  return { lists, err, reload };
}

export async function addToWatchlist(instrumentId: string) {
  const r = await api('/api/watchlists');
  const wl = r.watchlists[0];
  await api(`/api/watchlists/${wl.id}/items`, { body: { instrumentId } });
  window.dispatchEvent(new Event('orbite:watchlist'));
}

export function Watchlist({ selected, onOpen }: { selected: string | null; onOpen: (id: string) => void }) {
  const { lists, err, reload } = useWatchlists();
  const [active, setActive] = useState(0);
  const [sort, setSort] = useState<'manual' | 'symbol' | 'change'>('manual');
  const [favOnly, setFavOnly] = useState(false);
  const s = useStore();
  const wl = lists[active] ?? lists[0];
  const ids = useMemo(() => (wl?.items ?? []).map((i: any) => i.instrumentId), [wl]);
  useEffect(() => store.want(ids), [ids.join()]);
  let items = (wl?.items ?? []).filter((i: any) => !favOnly || i.favorite);
  if (sort === 'symbol') items = [...items].sort((a: any, b: any) => a.instrument.symbol.localeCompare(b.instrument.symbol));
  if (sort === 'change') items = [...items].sort((a: any, b: any) => (changeOf(s.quotes.get(b.instrumentId), b.instrument).pct ?? -1e9) - (changeOf(s.quotes.get(a.instrumentId), a.instrument).pct ?? -1e9));

  const toggleFav = async (it: any) => {
    await api(`/api/watchlists/${wl.id}/items`, { body: { instrumentId: it.instrumentId, favorite: !it.favorite } });
    void reload();
  };
  const remove = async (it: any) => {
    await api(`/api/watchlists/${wl.id}/items/${encodeURIComponent(it.instrumentId)}`, { method: 'DELETE' });
    void reload();
  };
  const newList = async () => {
    const name = prompt('Nom de la nouvelle liste');
    if (!name) return;
    await api('/api/watchlists', { body: { name } });
    await reload();
    setActive(lists.length);
  };

  return (
    <section className="watchlist" aria-label="Watchlist">
      <ErrorBox error={err} onRetry={reload} />
      <div className="wl-head">
        <select value={active} onChange={(e) => setActive(Number(e.target.value))} aria-label="Liste">
          {lists.map((l, k) => <option key={l.id} value={k}>{l.name} ({l.items.length})</option>)}
        </select>
        <button className="btn small" onClick={newList}>Nouvelle</button>
        <select value={sort} onChange={(e) => setSort(e.target.value as any)} aria-label="Tri">
          <option value="manual">Ordre manuel</option>
          <option value="symbol">Symbole</option>
          <option value="change">Variation</option>
        </select>
        <label className="chk"><input type="checkbox" checked={favOnly} onChange={(e) => setFavOnly(e.target.checked)} /> Favoris</label>
      </div>
      {wl && !items.length && <Empty>Liste vide. Recherchez un instrument puis « + Liste ».</Empty>}
      <ul className="wl-items">
        {items.map((it: any) => {
          const q = s.quotes.get(it.instrumentId);
          const inst = it.instrument;
          const ch = changeOf(q, inst);
          return (
            <li key={it.instrumentId} className={it.instrumentId === selected ? 'sel' : ''}>
              <button className="fav" aria-label={it.favorite ? 'Retirer des favoris' : 'Ajouter aux favoris'} aria-pressed={it.favorite} onClick={() => toggleFav(it)}>
                <svg viewBox="0 0 20 20" width="18" height="18" aria-hidden="true"><path d="M10 2l2.4 5 5.4.6-4 3.7 1.1 5.4L10 14l-4.9 2.7 1.1-5.4-4-3.7 5.4-.6z" fill={it.favorite ? 'currentColor' : 'none'} stroke="currentColor" strokeWidth="1.5" /></svg>
              </button>
              <button className="wl-main" onClick={() => onOpen(it.instrumentId)}>
                <span className="sym">{inst?.symbol}</span>
                <span className="meta">{inst?.venueName} · {inst?.currency}</span>
                <span className="px">{fmtPrice(q?.last ?? q?.indicative, inst?.priceDecimals)}</span>
                <span className={`chg ${ch.pct == null ? '' : ch.pct >= 0 ? 'up' : 'down'}`} title={ch.period ? `Période : ${ch.period}` : 'Variation indisponible'}>
                  {fmtPct(ch.pct)}{ch.period && <small> {ch.period}</small>}
                </span>
                <span className="row">
                  {q ? <DataBadge status={q.status} /> : <span className="badge">…</span>}
                  {q && <FreshBadge q={q} />}
                </span>
              </button>
              <button className="btn small ghost" onClick={() => remove(it)} aria-label={`Retirer ${inst?.symbol}`}>×</button>
            </li>
          );
        })}
      </ul>
    </section>
  );
}
