import { useEffect, useState } from 'react';
import { api, serverUrl, token } from '../api';
import { fmtNum, fmtPrice, fmtTime } from '../format';
import { usePrefs } from '../prefs';
import { useStore } from '../store';
import { Empty, ErrorBox } from './Status';

export function Journal() {
  const [entries, setEntries] = useState<any[]>([]);
  const [stats, setStats] = useState<any>(null);
  const [tag, setTag] = useState('');
  const [err, setErr] = useState<string | null>(null);
  const [editing, setEditing] = useState<string | null>(null);
  const { prefs } = usePrefs();
  const s = useStore();
  const reload = async () => {
    try {
      const [j, st] = await Promise.all([api(`/api/journal${tag ? `?tag=${encodeURIComponent(tag)}` : ''}`), api('/api/journal/stats')]);
      setEntries(j.entries);
      setStats(st.stats);
    } catch (e) {
      setErr((e as Error).message);
    }
  };
  useEffect(() => {
    void reload();
  }, [tag, s.orderVersion]);

  const exportCsv = async () => {
    const r = await fetch(`${serverUrl()}/api/journal/export.csv`, { headers: { Authorization: `Bearer ${token()}` } });
    const blob = await r.blob();
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = 'orbite-journal.csv';
    a.click();
    URL.revokeObjectURL(a.href);
  };

  return (
    <section className="journal">
      <h2>Journal de trades</h2>
      <ErrorBox error={err} onRetry={reload} />
      {stats && (
        <div className="kpis">
          <div><span>Exécutions</span><b>{stats.entries}</b></div>
          <div><span>Annotées</span><b>{stats.annotated}</b></div>
          <div><span>Tags</span><b>{Object.keys(stats.tags).length}</b></div>
        </div>
      )}
      <div className="row">
        <input placeholder="Filtrer par tag" value={tag} onChange={(e) => setTag(e.target.value.trim())} />
        <button className="btn small" onClick={exportCsv}>Exporter CSV</button>
      </div>
      <CsvImport onDone={reload} />
      {!entries.length && <Empty>Le journal se remplit automatiquement à chaque exécution simulée. Vous pouvez aussi importer un CSV.</Empty>}
      <ul className="list">
        {entries.map((e) => (
          <li key={e.id}>
            <div>
              <b className={e.side === 'buy' ? 'up' : 'down'}>{e.side === 'buy' ? 'Achat' : 'Vente'}</b> {fmtNum(e.qty, 8)} {e.instrument_label} à {fmtPrice(e.price)} {e.currency}
              <small> · frais {fmtNum(e.fee, 4)} · {fmtTime(e.executed_at, prefs.timezone, true)} · {e.source}{e.account_kind === 'replay' ? ' (replay)' : ''}</small>
            </div>
            {editing === e.id ? (
              <EntryEditor e={e} onClose={() => { setEditing(null); void reload(); }} />
            ) : (
              <div className="annot">
                {e.entry_reason && <p><b>Motif :</b> {e.entry_reason}</p>}
                {e.scenario && <p><b>Scénario :</b> {e.scenario}</p>}
                {e.outcome && <p><b>Résultat :</b> {e.outcome}</p>}
                {e.tags?.length > 0 && <p>{e.tags.map((t: string) => <span key={t} className="badge">#{t}</span>)}</p>}
                <button className="btn small ghost" onClick={() => setEditing(e.id)}>Annoter</button>
              </div>
            )}
          </li>
        ))}
      </ul>
    </section>
  );
}

function EntryEditor({ e, onClose }: { e: any; onClose: () => void }) {
  const [r, setR] = useState(e.entry_reason ?? '');
  const [sc, setSc] = useState(e.scenario ?? '');
  const [o, setO] = useState(e.outcome ?? '');
  const [t, setT] = useState((e.tags ?? []).join(', '));
  const save = async () => {
    await api(`/api/journal/${e.id}`, { method: 'PATCH', body: { entryReason: r, scenario: sc, outcome: o, tags: t.split(',').map((x: string) => x.trim()).filter(Boolean) } });
    onClose();
  };
  return (
    <div className="form">
      <label>Motif d’entrée<textarea value={r} onChange={(x) => setR(x.target.value)} maxLength={1000} /></label>
      <label>Scénario prévu<textarea value={sc} onChange={(x) => setSc(x.target.value)} maxLength={1000} /></label>
      <label>Résultat<textarea value={o} onChange={(x) => setO(x.target.value)} maxLength={1000} /></label>
      <label>Tags (séparés par des virgules)<input value={t} onChange={(x) => setT(x.target.value)} /></label>
      <div className="row"><button className="btn primary small" onClick={save}>Enregistrer</button><button className="btn small ghost" onClick={onClose}>Annuler</button></div>
    </div>
  );
}

function CsvImport({ onDone }: { onDone: () => void }) {
  const [csv, setCsv] = useState<string | null>(null);
  const [pv, setPv] = useState<any>(null);
  const [msg, setMsg] = useState<string | null>(null);
  const pick = async (f: File | undefined) => {
    if (!f) return;
    if (f.size > 1_000_000) return setMsg('Fichier trop volumineux (1 Mo maximum).');
    const text = await f.text();
    setCsv(text);
    setPv(await api('/api/journal/import/preview', { body: { csv: text } }));
  };
  const commit = async () => {
    const r = await api('/api/journal/import/commit', { body: { csv } });
    setMsg(`${r.inserted} ligne(s) importée(s), ${r.skipped} ignorée(s).`);
    setPv(null);
    setCsv(null);
    onDone();
  };
  return (
    <details className="card">
      <summary>Importer un CSV</summary>
      <p className="hint">Colonnes : date_execution_utc, instrument, sens (achat/vente), quantite, prix, devise ; optionnelles : frais, motif_entree, scenario, resultat, tags (séparés par |). Séparateur , ou ;.</p>
      <input type="file" accept=".csv,text/csv" onChange={(e) => pick(e.target.files?.[0])} />
      {pv && (
        <>
          <p>{pv.summary.total} ligne(s) : {pv.summary.valid} valide(s), {pv.summary.duplicates} doublon(s), {pv.summary.invalid} invalide(s).</p>
          <table className="tbl small">
            <thead><tr><th>Ligne</th><th>Date</th><th>Instrument</th><th>Sens</th><th>Qté</th><th>Prix</th><th>État</th></tr></thead>
            <tbody>
              {pv.rows.slice(0, 100).map((r: any) => (
                <tr key={r.line} className={r.status === 'valide' ? '' : 'dim'}>
                  <td>{r.line}</td><td>{r.executedAt?.slice(0, 16) ?? '—'}</td><td>{r.instrument}</td><td>{r.side ?? '—'}</td><td>{r.qty}</td><td>{r.price} {r.currency}</td>
                  <td>{r.status}{r.errors.length ? ` : ${r.errors.join(', ')}` : ''}</td>
                </tr>
              ))}
            </tbody>
          </table>
          <button className="btn primary small" onClick={commit} disabled={!pv.summary.valid}>Importer {pv.summary.valid} ligne(s)</button>
        </>
      )}
      {msg && <p role="status">{msg}</p>}
    </details>
  );
}
