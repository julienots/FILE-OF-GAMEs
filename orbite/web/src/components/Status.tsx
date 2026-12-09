import type { QuoteView } from '../store';
import { fmtAge, fmtTime, freshLabel, sessionLabel, statusLabel } from '../format';
import { usePrefs } from '../prefs';

export function DataBadge({ status }: { status: QuoteView['status'] }) {
  return <span className={`badge st-${status}`} title="Statut des données">{statusLabel(status)}</span>;
}

export function FreshBadge({ q }: { q: QuoteView }) {
  if (q.freshness === 'fresh') return null;
  return <span className={`badge fr-${q.freshness}`} role="status">{freshLabel(q.freshness)}</span>;
}

export function SessionBadge({ s }: { s: QuoteView['session'] }) {
  return <span className={`badge ses ses-${s}`}>{sessionLabel(s)}</span>;
}

/** Bloc de provenance : place, fournisseur, devise, heure de cotation et de réception. */
export function Provenance({ q, inst }: { q: QuoteView | null; inst: any }) {
  const { prefs } = usePrefs();
  const tz = prefs.timezone;
  if (!inst) return null;
  const lag = q && !q.quoteTime.startsWith('1970') ? Date.parse(q.receivedAt) - Date.parse(q.quoteTime) : null;
  return (
    <dl className="prov">
      <div><dt>Place</dt><dd>{inst.venueName} <small>({inst.venue})</small></dd></div>
      <div><dt>Fournisseur</dt><dd>{inst.providerName ?? inst.provider}</dd></div>
      <div><dt>Devise</dt><dd>{inst.currency}</dd></div>
      <div><dt>Dernière cotation</dt><dd>{q ? `${fmtTime(q.quoteTime, tz, true)} ${fmtAge(q.quoteTime)}` : '—'}</dd></div>
      <div><dt>Reçue par ORBITE</dt><dd>{q ? fmtTime(q.receivedAt, tz) : '—'}{lag != null && lag >= 0 && lag < 3_600_000 ? <small> · écart {lag < 1000 ? `${lag} ms` : `${(lag / 1000).toFixed(1)} s`}</small> : null}</dd></div>
      <div><dt>Fuseau affiché</dt><dd>{tz}</dd></div>
    </dl>
  );
}

export function SimBanner({ label = 'MODE SIMULATION — argent virtuel, aucun ordre réel' }: { label?: string }) {
  return <div className="sim-banner" role="note">{label}</div>;
}

export function ErrorBox({ error, onRetry }: { error: string | null; onRetry?: () => void }) {
  if (!error) return null;
  return (
    <div className="error-box" role="alert">
      <span>{error}</span>
      {onRetry && <button className="btn small" onClick={onRetry}>Réessayer</button>}
    </div>
  );
}

export const Loading = ({ label = 'Chargement…' }: { label?: string }) => <div className="loading" aria-busy="true">{label}</div>;
export const Empty = ({ children }: { children: React.ReactNode }) => <div className="empty">{children}</div>;
