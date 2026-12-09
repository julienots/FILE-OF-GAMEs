import { useEffect, useState } from 'react';
import { api } from '../api';
import { fmtPct, fmtPrice, fmtTime } from '../format';
import { usePrefs } from '../prefs';
import { DataBadge, Empty, ErrorBox, FreshBadge, Loading } from './Status';
import { Search } from './Search';
import { Watchlist, addToWatchlist } from './Watchlist';

type Tab = 'liste' | 'screener' | 'monde' | 'actus' | 'couverture';
const TABS: [Tab, string][] = [['liste', 'Watchlist'], ['screener', 'Screener'], ['monde', 'Monde'], ['actus', 'Actus'], ['couverture', 'Couverture']];

export function Markets({ selected, onOpen }: { selected: string | null; onOpen: (id: string) => void }) {
  const [tab, setTab] = useState<Tab>('liste');
  return (
    <section className="markets">
      <Search onOpen={onOpen} onAdd={(id) => void addToWatchlist(id)} />
      <div className="seg tabs-inline" role="tablist">
        {TABS.map(([k, l]) => (
          <button key={k} role="tab" aria-selected={tab === k} className={tab === k ? 'on' : ''} onClick={() => setTab(k)}>{l}</button>
        ))}
      </div>
      {tab === 'liste' && <Watchlist selected={selected} onOpen={onOpen} />}
      {tab === 'screener' && <Screener onOpen={onOpen} />}
      {tab === 'monde' && <World onOpen={onOpen} />}
      {tab === 'actus' && <News />}
      {tab === 'couverture' && <Coverage />}
    </section>
  );
}

function Screener({ onOpen }: { onOpen: (id: string) => void }) {
  const [u, setU] = useState('crypto-usd');
  const [sort, setSort] = useState('change');
  const [fresh, setFresh] = useState(false);
  const [min, setMin] = useState('');
  const [d, setD] = useState<any>(null);
  const [err, setErr] = useState<string | null>(null);
  const { prefs } = usePrefs();
  const load = () => {
    const qs = new URLSearchParams({ universe: u, sort, ...(fresh ? { freshOnly: 'true' } : {}), ...(min ? { minChange: min } : {}) });
    api(`/api/market/screener?${qs}`).then((r) => { setD(r); setErr(null); }).catch((e) => setErr(e.message));
  };
  useEffect(() => {
    load();
    const t = setInterval(load, prefs.dataSaver ? 60_000 : 15_000);
    return () => clearInterval(t);
  }, [u, sort, fresh, min, prefs.dataSaver]);
  return (
    <div className="screener">
      <div className="form grid2">
        <label>Univers<select value={u} onChange={(e) => setU(e.target.value)}>{(d?.universes ?? [{ id: 'crypto-usd', label: 'Crypto USD' }]).map((x: any) => <option key={x.id} value={x.id}>{x.label}</option>)}</select></label>
        <label>Tri<select value={sort} onChange={(e) => setSort(e.target.value)}><option value="change">Variation</option><option value="volume">Volume</option><option value="symbol">Symbole</option></select></label>
        <label>Variation min. (%)<input inputMode="decimal" value={min} onChange={(e) => setMin(e.target.value.replace(',', '.'))} placeholder="ex. 2" /></label>
        <label className="chk"><input type="checkbox" checked={fresh} onChange={(e) => setFresh(e.target.checked)} /> Données fraîches uniquement</label>
      </div>
      <ErrorBox error={err} onRetry={load} />
      {!d && !err && <Loading />}
      {d?.universe && (
        <p className="hint">Univers : <b>{d.universe.label}</b> · {d.universe.size} instruments · devise {d.universe.currency} · variation sur <b>{d.universe.period}</b> · calculé à {fmtTime(d.asOf, prefs.timezone)}</p>
      )}
      {d?.rows && !d.rows.length && <Empty>Aucun instrument ne correspond aux filtres. Au premier affichage, les cotations peuvent mettre quelques secondes à arriver.</Empty>}
      <table className="tbl">
        <thead><tr><th>Symbole</th><th className="num">Prix</th><th className="num">Var.</th><th className="num">Volume</th><th>État</th></tr></thead>
        <tbody>
          {d?.rows?.map((r: any) => (
            <tr key={r.instrument.id} onClick={() => onOpen(r.instrument.id)} className="click">
              <td><b>{r.instrument.symbol}</b></td>
              <td className="num">{fmtPrice(r.quote.last ?? r.quote.indicative, r.instrument.priceDecimals)}</td>
              <td className={`num ${r.changePct == null ? '' : r.changePct >= 0 ? 'up' : 'down'}`}>{fmtPct(r.changePct)}</td>
              <td className="num">{r.volume == null ? '—' : Math.round(r.volume).toLocaleString('fr-FR')}</td>
              <td><DataBadge status={r.quote.status} /> <FreshBadge q={r.quote} /></td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

function World({ onOpen }: { onOpen: (id: string) => void }) {
  const [d, setD] = useState<any>(null);
  const [err, setErr] = useState<string | null>(null);
  const { prefs } = usePrefs();
  const load = () => api('/api/market/overview').then(setD).catch((e) => setErr(e.message));
  useEffect(() => {
    void load();
    const t = setInterval(load, prefs.dataSaver ? 60_000 : 20_000);
    return () => clearInterval(t);
  }, [prefs.dataSaver]);
  if (err) return <ErrorBox error={err} onRetry={load} />;
  if (!d) return <Loading />;
  // Regroupement par période de variation : seules des variations sur la même période sont colorées ensemble.
  const groups = new Map<string, any[]>();
  for (const t of d.tiles) {
    const key = `${t.region} — ${t.period ?? 'variation indisponible'}`;
    groups.set(key, [...(groups.get(key) ?? []), t]);
  }
  return (
    <div className="world">
      <p className="hint">{d.note}</p>
      {[...groups.entries()].map(([k, tiles]) => (
        <section key={k} className="heat-group">
          <h4>{k}</h4>
          <div className="heat">
            {tiles.map((t: any) => {
              const p = t.changePct;
              const a = p == null ? 0 : Math.min(1, Math.abs(p) / 5);
              const bg = p == null ? 'var(--panel2)' : p >= 0 ? `rgba(38,166,121,${0.15 + a * 0.6})` : `rgba(229,72,77,${0.15 + a * 0.6})`;
              return (
                <button key={t.instrument.id} className="tile" style={{ background: bg }} onClick={() => onOpen(t.instrument.id)}>
                  <b>{t.instrument.symbol}</b>
                  <span>{fmtPct(p)}</span>
                  <small>{t.quote ? t.quote.status === 'SIMULATION' ? 'SIMULATION' : t.quote.freshness === 'fresh' ? '' : 'non à jour' : ''}</small>
                </button>
              );
            })}
          </div>
        </section>
      ))}
    </div>
  );
}

function News() {
  const [d, setD] = useState<any>(null);
  const [cal, setCal] = useState<any>(null);
  const [err, setErr] = useState<string | null>(null);
  const { prefs } = usePrefs();
  const load = () => {
    api('/api/market/news').then(setD).catch((e) => setErr(e.message));
    api('/api/market/calendar').then(setCal).catch(() => {});
  };
  useEffect(load, []);
  return (
    <div className="news">
      <ErrorBox error={err} onRetry={load} />
      {cal && !cal.configured && <p className="warn">Calendrier économique : {cal.message}</p>}
      {!d && !err && <Loading />}
      {d?.errors?.map((e: any) => <p key={e.source} className="warn">Source {e.source} indisponible : {e.error}</p>)}
      {d && <p className="hint">Sources : {d.sources.map((s: any) => s.name).join(', ')} · récupéré à {fmtTime(d.fetchedAt, prefs.timezone)}</p>}
      <ul className="list">
        {d?.items?.map((n: any) => (
          <li key={n.link + n.title}>
            <a href={n.link} target="_blank" rel="noopener noreferrer">{n.title}</a>
            <small> · {n.sourceName} · {n.publishedAt ? fmtTime(n.publishedAt, prefs.timezone, true) : 'date non fournie'}</small>
          </li>
        ))}
      </ul>
    </div>
  );
}

function Coverage() {
  const [d, setD] = useState<any>(null);
  const [err, setErr] = useState<string | null>(null);
  useEffect(() => void api('/api/market/coverage').then(setD).catch((e) => setErr(e.message)), []);
  if (err) return <ErrorBox error={err} />;
  if (!d) return <Loading />;
  return (
    <div className="coverage">
      <p className="hint">Une place n’est déclarée couverte que si son intégration a été vérifiée par un vrai appel. État du connecteur en direct entre parenthèses.</p>
      <div className="tbl-wrap">
        <table className="tbl small">
          <thead><tr><th>Catégorie</th><th>Place</th><th>Fournisseur</th><th>Couverture</th><th>Données</th><th>Latence</th><th>Droits</th></tr></thead>
          <tbody>
            {d.rows.map((r: any) => (
              <tr key={r.category + r.venue}>
                <td>{r.category}</td><td>{r.venue}</td>
                <td>{r.provider}{r.liveStatus && <small> ({r.liveStatus.connected ? 'connecté' : `déconnecté${r.liveStatus.error ? ' : ' + r.liveStatus.error : ''}`})</small>}</td>
                <td><span className={`badge ${r.verified === 'vérifié' ? 'ok' : r.verified === 'non intégré' ? 'ko' : 'mid'}`}>{r.verified}</span></td>
                <td>{r.dataType}</td><td>{r.latency}</td><td>{r.rights}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
}
