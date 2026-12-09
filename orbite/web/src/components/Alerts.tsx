import { useEffect, useState } from 'react';
import { api, serverUrl } from '../api';
import { ALERT_KIND, fmtPrice, fmtTime, freshLabel, statusLabel } from '../format';
import { usePrefs } from '../prefs';
import { useStore } from '../store';
import { DataBadge, Empty, ErrorBox } from './Status';
import { useInstrument } from './Instrument';

export function Alerts({ id }: { id: string | null }) {
  const [alerts, setAlerts] = useState<any[]>([]);
  const [hist, setHist] = useState<any[]>([]);
  const [push, setPush] = useState<{ available: boolean; publicKey: string | null }>({ available: false, publicKey: null });
  const [err, setErr] = useState<string | null>(null);
  const [pushMsg, setPushMsg] = useState<string | null>(null);
  const { prefs } = usePrefs();
  const s = useStore();
  const reload = async () => {
    try {
      const [a, h] = await Promise.all([api('/api/alerts'), api('/api/alerts/history')]);
      setAlerts(a.alerts);
      setPush(a.push);
      setHist(h.triggers);
    } catch (e) {
      setErr((e as Error).message);
    }
  };
  useEffect(() => {
    void reload();
  }, [s.alerts.length]);

  const enablePush = async () => {
    try {
      if (!('serviceWorker' in navigator) || !('PushManager' in window)) throw new Error('Notifications push non prises en charge par ce navigateur ou par l’application installée (APK : non disponible, voir documentation).');
      const perm = await Notification.requestPermission();
      if (perm !== 'granted') throw new Error('Autorisation de notification refusée.');
      const reg = await navigator.serviceWorker.ready;
      const key = Uint8Array.from(atob(push.publicKey!.replace(/-/g, '+').replace(/_/g, '/') + '==='.slice((push.publicKey!.length + 3) % 4)), (c) => c.charCodeAt(0));
      const sub = await reg.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: key });
      await api('/api/alerts/push/subscribe', { body: sub.toJSON() });
      setPushMsg('Notifications push activées sur cet appareil.');
    } catch (e) {
      setPushMsg((e as Error).message);
    }
  };

  return (
    <section className="alerts">
      <h2>Alertes</h2>
      <p className="hint">
        Évaluées sur le serveur à chaque cotation reçue, même application fermée. « Détectée » = heure serveur du franchissement ; « Envoyée » = envoi de la notification ; l’arrivée sur l’appareil dépend du service push du système et n’est pas mesurable.
      </p>
      <div className="row">
        {push.available ? <button className="btn small" onClick={enablePush}>Activer les notifications push</button> : <p className="warn">Notifications push non configurées sur le serveur (clés VAPID absentes) : alertes visibles dans l’historique et dans l’application ouverte uniquement.</p>}
        {pushMsg && <span className="hint">{pushMsg}</span>}
      </div>
      <ErrorBox error={err} onRetry={reload} />
      {id && <AlertForm id={id} onCreated={reload} />}
      <h3>Actives et inactives</h3>
      {!alerts.length && <Empty>Aucune alerte.</Empty>}
      <ul className="list">
        {alerts.map((a) => (
          <li key={a.id} className={a.active ? '' : 'inactive'}>
            <div>
              <b>{a.instrument?.symbol}</b> <small>{a.instrument?.venueName}</small> — {ALERT_KIND[a.kind]} {fmtPrice(a.threshold, a.kind === 'pct_change' ? 2 : a.instrument?.priceDecimals)}
              {a.kind === 'pct_change' ? ` % sur ${a.window_sec} s` : ''} · {a.recurring ? `récurrente, délai ${a.cooldown_sec} s` : 'unique'}
            </div>
            <div className="row">
              {a.feed && <DataBadge status={a.feed.status} />}
              {a.feed && a.feed.freshness !== 'fresh' && <span className={`badge fr-${a.feed.freshness}`}>{freshLabel(a.feed.freshness)}</span>}
              <span className="badge">{a.active ? 'active' : 'inactive'}</span>
              {a.last_triggered_at && <small>dernier déclenchement {fmtTime(a.last_triggered_at, prefs.timezone, true)}</small>}
            </div>
            <div className="row">
              <button className="btn small" onClick={() => api(`/api/alerts/${a.id}`, { method: 'PATCH', body: { active: !a.active } }).then(reload)}>{a.active ? 'Désactiver' : 'Réactiver'}</button>
              <button className="btn small ghost" onClick={() => api(`/api/alerts/${a.id}`, { method: 'DELETE' }).then(reload)}>Supprimer</button>
            </div>
          </li>
        ))}
      </ul>
      <h3>Historique des déclenchements</h3>
      {!hist.length && <Empty>Aucun déclenchement.</Empty>}
      <ul className="list">
        {hist.map((h) => (
          <li key={h.id}>
            <div>{h.message}</div>
            <small>
              Cotation {fmtTime(h.quote_time, prefs.timezone, true)} · détectée {fmtTime(h.detected_at, prefs.timezone)} · envoyée {h.notified_at ? fmtTime(h.notified_at, prefs.timezone) : '—'} · {statusLabel(h.data_status)} · {freshLabel(h.freshness)}
              {h.notify_result ? ` · ${h.notify_result}` : ''}
            </small>
          </li>
        ))}
      </ul>
      <small className="hint">Serveur : {serverUrl() || location.origin}</small>
    </section>
  );
}

function AlertForm({ id, onCreated }: { id: string; onCreated: () => void }) {
  const { inst } = useInstrument(id);
  const [kind, setKind] = useState('price_above');
  const [threshold, setThreshold] = useState('');
  const [windowSec, setWindowSec] = useState('300');
  const [recurring, setRecurring] = useState(false);
  const [cooldown, setCooldown] = useState('300');
  const [err, setErr] = useState<string | null>(null);
  if (!inst) return null;
  const create = async () => {
    setErr(null);
    try {
      await api('/api/alerts', {
        body: { instrumentId: id, kind, threshold: Number(threshold.replace(',', '.')), windowSec: kind === 'pct_change' ? Number(windowSec) : null, recurring, cooldownSec: Number(cooldown) },
      });
      setThreshold('');
      onCreated();
    } catch (e) {
      setErr((e as Error).message);
    }
  };
  return (
    <div className="form card">
      <h3>Nouvelle alerte : {inst.symbol} <small>{inst.venueName} · {inst.currency}</small></h3>
      <label>Condition
        <select value={kind} onChange={(e) => setKind(e.target.value)}>
          {Object.entries(ALERT_KIND).map(([k, v]) => <option key={k} value={k} disabled={k === 'volume_above' && inst.provider !== 'coinbase'}>{v}{k === 'volume_above' && inst.provider !== 'coinbase' ? ' (volume non fourni par ce flux)' : ''}</option>)}
          <option disabled>Événement de calendrier (aucune source intégrée)</option>
        </select>
      </label>
      <label>{kind === 'pct_change' ? 'Variation (%)' : kind === 'volume_above' ? 'Volume 24 h' : `Seuil (${inst.currency})`}<input inputMode="decimal" value={threshold} onChange={(e) => setThreshold(e.target.value)} /></label>
      {kind === 'pct_change' && <label>Fenêtre (secondes)<input inputMode="numeric" value={windowSec} onChange={(e) => setWindowSec(e.target.value)} /></label>}
      <label className="chk"><input type="checkbox" checked={recurring} onChange={(e) => setRecurring(e.target.checked)} /> Récurrente</label>
      {recurring && <label>Délai minimal entre deux notifications (s)<input inputMode="numeric" value={cooldown} onChange={(e) => setCooldown(e.target.value)} /></label>}
      <ErrorBox error={err} />
      <button className="btn primary" onClick={create} disabled={!threshold}>Créer l’alerte</button>
    </div>
  );
}
