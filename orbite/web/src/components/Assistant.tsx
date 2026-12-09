import { useEffect, useState } from 'react';
import { api } from '../api';
import { ErrorBox } from './Status';

export function Assistant() {
  const [status, setStatus] = useState<any>(null);
  const [q, setQ] = useState('Résume mon journal : quels instruments, quels résultats, quelles annotations manquent ?');
  const [news, setNews] = useState(false);
  const [a, setA] = useState<any>(null);
  const [err, setErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  useEffect(() => {
    api('/api/assistant/status').then(setStatus).catch(() => {});
  }, []);
  const ask = async () => {
    setBusy(true);
    setErr(null);
    try {
      setA(await api('/api/assistant/ask', { body: { question: q, includeNews: news } }));
    } catch (e) {
      setErr((e as Error).message);
    } finally {
      setBusy(false);
    }
  };
  return (
    <section className="card assistant">
      <h3>Assistant <span className="badge">{status?.configured ? `IA (${status.model})` : 'IA non configurée'}</span> <span className="badge">lecture seule, aucun ordre</span></h3>
      <p className="hint">Explique les données, résume les sources identifiées et analyse votre journal. Il distingue faits et hypothèses et répond « données insuffisantes » si nécessaire.</p>
      <textarea value={q} onChange={(e) => setQ(e.target.value)} maxLength={2000} rows={3} />
      <label className="chk"><input type="checkbox" checked={news} onChange={(e) => setNews(e.target.checked)} /> Inclure les actualités BCE / Fed</label>
      <button className="btn primary small" onClick={ask} disabled={busy || q.trim().length < 3}>{busy ? 'Analyse…' : 'Demander'}</button>
      <ErrorBox error={err} />
      {a && (
        <div className="answer">
          {a.note && <p className="hint">{a.note}</p>}
          <pre>{a.answer}</pre>
        </div>
      )}
    </section>
  );
}
