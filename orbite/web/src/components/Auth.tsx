import { useState } from 'react';
import { api, ApiError, isNative, needsServerConfig, serverUrl, setMode as setAppMode, setServerUrl, setToken } from '../api';

export function Auth({ onAuth }: { onAuth: (user: any) => void }) {
  const [mode, setMode] = useState<'login' | 'register'>('login');
  const [email, setEmail] = useState('');
  const [pw, setPw] = useState('');
  const [err, setErr] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [srv, setSrv] = useState(serverUrl());
  const [showSrv, setShowSrv] = useState(needsServerConfig());
  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setErr(null);
    try {
      if (showSrv) setServerUrl(srv);
      const r = await api(`/api/auth/${mode}`, { body: { email, password: pw } });
      setToken(r.token);
      onAuth(r.user);
    } catch (x) {
      const ae = x as ApiError;
      setErr(ae.status === 429 ? 'Trop de tentatives. Patientez une minute.' : ae.details?.length ? `${ae.message} : ${ae.details.join(', ')}` : ae.message);
    } finally {
      setBusy(false);
    }
  };
  return (
    <main className="auth">
      <div className="brand-mark" aria-hidden="true"><Logo /></div>
      <h1>ORBITE</h1>
      <p className="hint">Terminal multi-marchés. Les ordres sont simulés avec de l’argent virtuel.</p>
      <form onSubmit={submit} className="card form">
        <div className="seg" role="tablist">
          <button type="button" className={mode === 'login' ? 'on' : ''} onClick={() => setMode('login')}>Connexion</button>
          <button type="button" className={mode === 'register' ? 'on' : ''} onClick={() => setMode('register')}>Créer un compte</button>
        </div>
        <label>E-mail<input type="email" autoComplete="email" required value={email} onChange={(e) => setEmail(e.target.value)} /></label>
        <label>Mot de passe {mode === 'register' && <small>(8 caractères minimum)</small>}
          <input type="password" autoComplete={mode === 'login' ? 'current-password' : 'new-password'} required minLength={mode === "register" ? 8 : 1} value={pw} onChange={(e) => setPw(e.target.value)} />
        </label>
        {showSrv ? (
          <label>Adresse du serveur ORBITE<input value={srv} onChange={(e) => setSrv(e.target.value)} placeholder="https://orbite.exemple.fr" inputMode="url" autoCapitalize="off" required={needsServerConfig()} /></label>
        ) : (
          <button type="button" className="link" onClick={() => setShowSrv(true)}>Changer de serveur</button>
        )}
        {err && <p className="err" role="alert">{err}</p>}
        <button className="btn primary big" disabled={busy}>{busy ? 'Patientez…' : mode === 'login' ? 'Se connecter' : 'Créer le compte'}</button>
      </form>
      {isNative() && (
        <button type="button" className="btn big" onClick={() => { setServerUrl(''); setAppMode('local'); location.reload(); }}>
          Utiliser sans serveur (mode autonome)
        </button>
      )}
    </main>
  );
}

/** Emblème ORBITE : un point sur une orbite elliptique (dessin propre au projet). */
export function Logo({ size = 56 }: { size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 64 64" aria-hidden="true">
      <ellipse cx="32" cy="32" rx="26" ry="12" transform="rotate(-25 32 32)" fill="none" stroke="var(--accent)" strokeWidth="4" />
      <circle cx="32" cy="32" r="9" fill="var(--text)" />
      <circle cx="54" cy="21" r="5" fill="var(--accent)" />
    </svg>
  );
}
