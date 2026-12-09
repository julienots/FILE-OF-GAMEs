import { useEffect, useState } from 'react';
import { api, isLocalMode, isNative, serverUrl, setMode, setServerUrl, setToken } from '../api';
import { usePrefs } from '../prefs';
import { sessionLabel } from '../format';
import { store } from '../store';

const ZONES = ['Europe/Paris', 'Europe/London', 'Europe/Berlin', 'America/New_York', 'Asia/Tokyo', 'Asia/Hong_Kong', 'UTC'];

export function Settings({ user }: { user: any }) {
  const { prefs, update } = usePrefs();
  const [srv, setSrv] = useState(serverUrl());
  const [health, setHealth] = useState<any>(null);
  const [sessions, setSessions] = useState<any[]>([]);
  useEffect(() => {
    api('/api/health').then(setHealth).catch(() => {});
    api('/api/market/sessions').then((r) => setSessions(r.templates)).catch(() => {});
  }, []);
  const logout = async () => {
    await api('/api/auth/logout', { method: 'POST', body: {} }).catch(() => {});
    setToken(null);
    store.stop();
    window.dispatchEvent(new Event('orbite:logout'));
  };
  return (
    <section className="settings">
      <h2>Réglages</h2>
      {isLocalMode() ? (
        <div className="card">
          <p><b>Mode autonome</b> : le moteur ORBITE tourne dans cet appareil. Données, alertes et simulation sont enregistrées localement ; les cours viennent directement des fournisseurs.</p>
          <p className="hint">Les alertes ne sont évaluées que pendant que l’application est ouverte. Pas de synchronisation entre appareils.</p>
        </div>
      ) : (
        <div className="card">
          <p>Compte : <b>{user?.email}</b></p>
          <button className="btn small" onClick={logout}>Se déconnecter</button>
        </div>
      )}
      <div className="card form">
        <label>Fuseau horaire d’affichage (stockage en UTC)
          <select value={prefs.timezone} onChange={(e) => update({ timezone: e.target.value })}>
            {[...new Set([prefs.timezone, ...ZONES])].map((z) => <option key={z}>{z}</option>)}
          </select>
        </label>
        <label className="chk"><input type="checkbox" checked={prefs.dataSaver} onChange={(e) => { update({ dataSaver: e.target.checked }); }} /> Économie de données et de batterie (cotations regroupées toutes les 3 s, rafraîchissements espacés)</label>
        <p className="hint">Le flux est suspendu automatiquement quand l’écran est masqué, puis resynchronisé au retour.</p>
      </div>
      <div className="card form">
        <label>Adresse d’un serveur ORBITE (facultatif)
          <input value={srv} onChange={(e) => setSrv(e.target.value)} placeholder="https://orbite.exemple.fr" inputMode="url" autoCapitalize="off" />
        </label>
        <div className="row">
          <button className="btn small" disabled={!srv.trim()} onClick={() => { setServerUrl(srv); setMode('remote'); location.reload(); }}>Utiliser ce serveur</button>
          {(isNative() || isLocalMode()) && !isLocalMode() && (
            <button className="btn small" onClick={() => { setServerUrl(''); setMode('local'); location.reload(); }}>Revenir au mode autonome</button>
          )}
        </div>
        {isLocalMode() && <p className="hint">Facultatif : un serveur ORBITE hébergé permet la synchronisation multi-appareils, les notifications push et l’assistant IA.</p>}
        {health && !isLocalMode() && <p className="hint">Serveur joignable ({new Date(health.time).toLocaleTimeString('fr-FR')}). Fournisseurs : {health.providers.map((p: any) => `${p.id} ${p.connected ? 'connecté' : 'déconnecté'}`).join(', ')}.</p>}
      </div>
      <div className="card">
        <h3>Séances de marché (maintenant)</h3>
        <p className="hint">Calcul par fuseau de la place, heure d’été incluse. Les jours fériés ne sont pas encore intégrés.</p>
        <ul className="list">
          {sessions.map((t) => <li key={t.key}>{t.source} — <b>{sessionLabel(t.state)}</b> <small>({t.timezone})</small></li>)}
        </ul>
      </div>
      <div className="card">
        <h3>Limites connues</h3>
        <ul>
          <li>Matières premières (futures), indices, taux US, actions Europe/Asie : source Yahoo Finance non officielle, cotations DIFFÉRÉES. Pas de prix spot, d’options ni de prix d’obligations (voir Marchés › Couverture).</li>
          <li>Twelve Data est interrogé périodiquement : pas de bid/ask ni de carnet d’ordres.</li>
          <li>Les notifications push nécessitent les clés VAPID côté serveur et un navigateur compatible ; dans l’APK, les alertes s’affichent dans l’application tant qu’elle est ouverte.</li>
          <li>L’assistant IA est en lecture seule et ne peut passer aucun ordre.</li>
          {isLocalMode() && <li>Mode autonome : assistant IA et courtier bac à sable indisponibles (ils exigent des clés gardées côté serveur) ; Twelve Data utilise sa clé de démonstration publique (quelques symboles seulement).</li>}
        </ul>
      </div>
    </section>
  );
}
