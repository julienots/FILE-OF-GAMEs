import { useCallback, useEffect, useState } from 'react';
import { Group, Panel, Separator, type Layout } from 'react-resizable-panels';
import { api, ApiError, token } from './api';
import { fmtTime } from './format';
import { PrefsProvider, usePrefs } from './prefs';
import { store, useStore } from './store';
import { Alerts } from './components/Alerts';
import { Assistant } from './components/Assistant';
import { Auth, Logo } from './components/Auth';
import { Backtest } from './components/Backtest';
import { ChartScreen } from './components/ChartScreen';
import { QuoteHeader } from './components/Instrument';
import { Journal } from './components/Journal';
import { Markets } from './components/Markets';
import { OrderTicket } from './components/OrderTicket';
import { Portfolio } from './components/Portfolio';
import { Replay } from './components/Replay';
import { Settings } from './components/Settings';
import { alreadyEntered, LoadingScreen, markEntered, StudioIntro } from './components/Splash';

export function App() {
  const [intro, setIntro] = useState(true);
  const [user, setUser] = useState<any>(null);
  const [authNeeded, setAuthNeeded] = useState(!token());
  useEffect(() => {
    const h = () => {
      setUser(null);
      setAuthNeeded(true);
      store.stop();
    };
    window.addEventListener('orbite:logout', h);
    return () => window.removeEventListener('orbite:logout', h);
  }, []);
  if (intro) return <StudioIntro onDone={() => setIntro(false)} />;
  if (authNeeded && !user)
    return (
      <Auth
        onAuth={(u) => {
          setUser(u);
          setAuthNeeded(false);
        }}
      />
    );
  return (
    <PrefsProvider key={user?.id ?? 'session'}>
      <Boot user={user} onUser={setUser} onAuthNeeded={() => setAuthNeeded(true)} />
    </PrefsProvider>
  );
}

/** Démarrage avec progression réelle : serveur → compte → préférences → premier instantané du flux. */
function Boot({ user, onUser, onAuthNeeded }: { user: any; onUser: (u: any) => void; onAuthNeeded: () => void }) {
  const { loaded, prefs } = usePrefs();
  const s = useStore();
  const [stage, setStage] = useState(0);
  const [err, setErr] = useState<string | null>(null);
  const [entered, setEntered] = useState(false);
  const [attempt, setAttempt] = useState(0);
  useEffect(() => {
    let off = false;
    (async () => {
      setErr(null);
      try {
        await api('/api/health');
        if (off) return;
        setStage(1);
        if (!user) {
          const me = await api('/api/auth/me');
          if (off) return;
          onUser(me.user);
        }
        setStage(2);
      } catch (e) {
        if ((e as ApiError).status === 401) return onAuthNeeded();
        setErr((e as Error).message);
      }
    })();
    return () => {
      off = true;
    };
  }, [attempt]);
  const throttle = prefs.dataSaver ? 3000 : matchMedia('(max-width: 899px)').matches ? 1000 : 250;
  useEffect(() => {
    if (stage < 2 || !loaded) return;
    store.stop();
    store.start(throttle);
    const sel = prefs.selected ?? 'coinbase:BTC-USD';
    return store.want([sel]);
  }, [stage >= 2 && loaded, throttle]);
  const streamOk = s.state === 'open' || s.quotes.size > 0;
  const progress = [10, 40, 70][stage] + (stage >= 2 && loaded ? 15 : 0) + (stage >= 2 && loaded && streamOk ? 15 : 0);
  const step = stage === 0 ? 'Connexion au serveur ORBITE…' : stage === 1 ? 'Ouverture de votre compte…' : !loaded ? 'Chargement de vos préférences…' : !streamOk ? 'Ouverture du flux de marché…' : 'Prêt';
  const ready = progress >= 100;
  // Après une première entrée, on ouvre directement le terminal dès que tout est prêt.
  useEffect(() => {
    if (ready && alreadyEntered() && !entered) setEntered(true);
  }, [ready]);
  if (!entered) return <LoadingScreen progress={progress} step={step} ready={ready} error={err} onEnter={() => { markEntered(); setEntered(true); }} onRetry={() => setAttempt((a) => a + 1)} />;
  return <Terminal user={user} />;
}

type MobileTab = 'marches' | 'graph' | 'alertes' | 'portef' | 'journal';
const MOBILE_TABS: [MobileTab, string, string][] = [
  ['marches', 'Marchés', 'M3 17h3V9H3zm5 0h3V4H8zm5 0h3v-6h-3z'],
  ['graph', 'Graphiques', 'M3 15l4-5 3 3 4-6 3 4'],
  ['alertes', 'Alertes', 'M10 3a4 4 0 0 1 4 4v3l2 3H4l2-3V7a4 4 0 0 1 4-4zm-2 13h4'],
  ['portef', 'Portefeuille', 'M3 6h14v10H3zM7 6V4h6v2m-10 4h14'],
  ['journal', 'Journal', 'M5 3h10v14H5zM8 7h4M8 10h4M8 13h2'],
];

function useIsDesktop() {
  const q = '(min-width: 900px)';
  const [d, setD] = useState(() => matchMedia(q).matches);
  useEffect(() => {
    const m = matchMedia(q);
    const h = () => setD(m.matches);
    m.addEventListener('change', h);
    return () => m.removeEventListener('change', h);
  }, []);
  return d;
}

function Terminal({ user }: { user: any }) {
  const { prefs, update } = usePrefs();
  const desktop = useIsDesktop();
  const [tab, setTab] = useState<MobileTab>(() => (new URLSearchParams(location.search).get('instrument') ? 'graph' : 'marches'));
  const [settings, setSettings] = useState(false);
  const selected = prefs.selected ?? 'coinbase:BTC-USD';
  const open = useCallback(
    (id: string) => {
      update({ selected: id });
      if (!desktop) setTab('graph');
    },
    [desktop, update],
  );
  useEffect(() => {
    const id = new URLSearchParams(location.search).get('instrument');
    if (id) {
      update({ selected: id });
      history.replaceState(null, '', location.pathname);
    }
  }, []);
  return (
    <div className={`app ${desktop ? 'desk' : 'mobile'}`}>
      <header className="top">
        <span className="brand"><Logo size={26} /> ORBITE</span>
        <StreamState />
        <button className="icon-btn" aria-label="Réglages" aria-pressed={settings} onClick={() => setSettings(!settings)}>
          <svg viewBox="0 0 20 20" width="22" height="22" aria-hidden="true"><circle cx="10" cy="10" r="3" fill="none" stroke="currentColor" strokeWidth="1.8" /><path d="M10 1.5v3M10 15.5v3M1.5 10h3M15.5 10h3M4 4l2 2M14 14l2 2M4 16l2-2M14 6l2-2" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" /></svg>
        </button>
      </header>
      <Toasts onOpen={open} />
      {settings ? (
        <main className="content"><button className="btn small ghost" onClick={() => setSettings(false)}>Retour</button><Settings user={user} /></main>
      ) : desktop ? (
        <Desktop selected={selected} onOpen={open} />
      ) : (
        <>
          <main className="content">
            {tab === 'marches' && <Markets selected={selected} onOpen={open} />}
            {tab === 'graph' && <MobileChart id={selected} onOpen={open} />}
            {tab === 'alertes' && <Alerts id={selected} />}
            {tab === 'portef' && <Sub tabs={[['Portefeuille', <Portfolio onOpen={open} />], ['Replay', <Replay id={selected} />]]} />}
            {tab === 'journal' && <Sub tabs={[['Journal', <Journal />], ['Backtest', <Backtest id={selected} />], ['Assistant', <Assistant />]]} />}
          </main>
          <nav className="tabbar" aria-label="Navigation principale">
            {MOBILE_TABS.map(([k, l, d]) => (
              <button key={k} className={tab === k ? 'on' : ''} aria-current={tab === k ? 'page' : undefined} onClick={() => setTab(k)}>
                <svg viewBox="0 0 20 20" width="22" height="22" aria-hidden="true"><path d={d} fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinejoin="round" strokeLinecap="round" /></svg>
                <span>{l}</span>
              </button>
            ))}
          </nav>
        </>
      )}
    </div>
  );
}

function Sub({ tabs }: { tabs: [string, React.ReactNode][] }) {
  const [k, setK] = useState(0);
  return (
    <>
      <div className="seg tabs-inline" role="tablist">
        {tabs.map(([l], i) => <button key={l} role="tab" aria-selected={k === i} className={k === i ? 'on' : ''} onClick={() => setK(i)}>{l}</button>)}
      </div>
      {tabs[k][1]}
    </>
  );
}

function MobileChart({ id, onOpen }: { id: string; onOpen: (id: string) => void }) {
  const [ticket, setTicket] = useState(false);
  return (
    <>
      <QuoteHeader id={id} />
      <ChartScreen id={id} count={1} onPick={onOpen} />
      <button className="btn primary big block" onClick={() => setTicket(!ticket)}>{ticket ? 'Fermer le ticket' : 'Ordre simulé'}</button>
      {ticket && <OrderTicket id={id} onDone={() => {}} />}
    </>
  );
}

const DETAIL_TABS = ['Ticket', 'Alertes', 'Portefeuille', 'Journal', 'Replay', 'Backtest', 'Assistant'] as const;

function Desktop({ selected, onOpen }: { selected: string; onOpen: (id: string) => void }) {
  const { prefs, update } = usePrefs();
  const [detail, setDetail] = useState<(typeof DETAIL_TABS)[number]>((prefs.layout.detail as any) ?? 'Ticket');
  const saved = prefs.layout.desk as unknown as Layout | undefined;
  const setDetailTab = (t: (typeof DETAIL_TABS)[number]) => {
    setDetail(t);
    update({ layout: { ...prefs.layout, detail: t } });
  };
  return (
    <Group orientation="horizontal" className="desk-group" defaultLayout={saved} onLayoutChanged={(l) => update({ layout: { ...prefs.layout, desk: l as any } })}>
      <Panel id="left" defaultSize="24" minSize="16">
        <div className="pane"><Markets selected={selected} onOpen={onOpen} /></div>
      </Panel>
      <Separator className="sep" />
      <Panel id="center" defaultSize="48" minSize="30">
        <div className="pane">
          <QuoteHeader id={selected} compact />
          <div className="row">
            <span className="hint">Graphiques synchronisés :</span>
            {[1, 2, 4].map((n) => <button key={n} className={`btn small ${prefs.desktopCharts === n ? 'on' : 'ghost'}`} onClick={() => update({ desktopCharts: n })}>{n}</button>)}
          </div>
          <ChartScreen id={selected} count={prefs.desktopCharts} onPick={onOpen} />
        </div>
      </Panel>
      <Separator className="sep" />
      <Panel id="right" defaultSize="28" minSize="20">
        <div className="pane">
          <div className="seg tabs-inline wrap" role="tablist">
            {DETAIL_TABS.map((t) => <button key={t} role="tab" aria-selected={detail === t} className={detail === t ? 'on' : ''} onClick={() => setDetailTab(t)}>{t}</button>)}
          </div>
          {detail === 'Ticket' && <OrderTicket id={selected} />}
          {detail === 'Alertes' && <Alerts id={selected} />}
          {detail === 'Portefeuille' && <Portfolio onOpen={onOpen} />}
          {detail === 'Journal' && <Journal />}
          {detail === 'Replay' && <Replay id={selected} />}
          {detail === 'Backtest' && <Backtest id={selected} />}
          {detail === 'Assistant' && <Assistant />}
        </div>
      </Panel>
    </Group>
  );
}

function StreamState() {
  const s = useStore();
  const { prefs } = usePrefs();
  const [online, setOnline] = useState(navigator.onLine);
  useEffect(() => {
    const a = () => setOnline(true);
    const b = () => setOnline(false);
    window.addEventListener('online', a);
    window.addEventListener('offline', b);
    return () => {
      window.removeEventListener('online', a);
      window.removeEventListener('offline', b);
    };
  }, []);
  // Un fournisseur au repos (aucun abonnement) n'est pas « indisponible » : seulement s'il signale une erreur.
  const down = s.providers.filter((p) => !p.connected && p.id !== 'simulation' && p.error);
  const label = !online ? 'Hors ligne' : s.state === 'open' ? 'Flux connecté' : s.state === 'reconnecting' ? 'Reconnexion…' : s.state === 'paused' ? 'Flux en pause' : s.state === 'offline' ? 'Serveur injoignable' : 'Connexion…';
  const cls = !online || s.state === 'offline' ? 'ko' : s.state === 'open' ? (down.length ? 'mid' : 'ok') : 'mid';
  return (
    <div className={`stream-state ${cls}`} role="status" title={s.stateInfo}>
      <span className="dot" />
      <span>{label}</span>
      {down.length > 0 && <small> · fournisseur indisponible : {down.map((p) => p.name ?? p.id).join(', ')}</small>}
      {s.lastResync && <small> · resynchronisé {fmtTime(s.lastResync.at, prefs.timezone)}</small>}
    </div>
  );
}

function Toasts({ onOpen }: { onOpen: (id: string) => void }) {
  const [items, setItems] = useState<any[]>([]);
  useEffect(() => {
    const h = (e: Event) => {
      const d = (e as CustomEvent).detail;
      setItems((x) => [{ ...d, key: d.id ?? Math.random() }, ...x].slice(0, 3));
      setTimeout(() => setItems((x) => x.filter((i) => i.key !== (d.id ?? i.key))), 10_000);
      if ('vibrate' in navigator) navigator.vibrate?.(80);
    };
    window.addEventListener('orbite:alert', h);
    return () => window.removeEventListener('orbite:alert', h);
  }, []);
  if (!items.length) return null;
  return (
    <div className="toasts" aria-live="assertive">
      {items.map((t) => (
        <div key={t.key} className="toast">
          <b>Alerte</b> {t.message}
          <div className="row">
            <button className="btn small" onClick={() => onOpen(t.instrumentId)}>Voir</button>
            <button className="btn small ghost" onClick={() => setItems((x) => x.filter((i) => i.key !== t.key))}>Fermer</button>
          </div>
        </div>
      ))}
    </div>
  );
}
