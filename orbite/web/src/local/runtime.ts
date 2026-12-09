import './polyfill';
import { loadConfig } from '../../../server/config';
import { createPool } from '../../../server/db/pool';
import { applyMigrations } from '../../../server/db/migrate-core';
import { Catalog } from '../../../server/catalog';
import { MarketHub } from '../../../server/hub';
import { CoinbaseProvider } from '../../../server/providers/coinbase';
import { TwelveDataProvider } from '../../../server/providers/twelvedata';
import { YahooProvider } from '../../../server/providers/yahoo';
import { DemoProvider } from '../../../server/providers/demo';
import { Notifier } from '../../../server/notifier';
import { AlertEngine } from '../../../server/alerts-engine';
import { SimService } from '../../../server/sim-service';
import { marketRoutes } from '../../../server/routes/market';
import { userRoutes } from '../../../server/routes/user';
import { alertRoutes } from '../../../server/routes/alerts';
import { simRoutes } from '../../../server/routes/sim';
import { journalRoutes } from '../../../server/routes/journal';
import { replayRoutes } from '../../../server/routes/replay';
import { backtestRoutes } from '../../../server/routes/backtest';
import { brokerRoutes } from '../../../server/routes/broker';
import { assistantRoutes } from '../../../server/routes/assistant';
import { devRoutes } from '../../../server/routes/dev';
import { LocalRouter, type LocalResponse } from './router';
import { installNativeFetch } from './native-fetch';

/**
 * « Serveur » ORBITE embarqué : le même code que le serveur Node (base PostgreSQL via PGlite
 * stockée dans l'appareil, connecteurs Coinbase et Twelve Data, moteur d'alertes, simulation,
 * replay, backtest) exécuté dans l'application. Un seul utilisateur local, sans mot de passe.
 * Limite : quand Android met l'application en veille, l'évaluation des alertes s'arrête.
 */
const MIGRATIONS = import.meta.glob('../../../server/db/migrations/*.sql', { query: '?raw', import: 'default', eager: true }) as Record<string, string>;
const LOCAL_EMAIL = 'local@orbite.app';

export type LocalRuntime = Awaited<ReturnType<typeof boot>>;
let booting: Promise<LocalRuntime> | null = null;
export const localRuntime = () => (booting ??= boot());

const flag = (k: string) => {
  try {
    return localStorage.getItem(k) === '1';
  } catch {
    return false;
  }
};

async function boot() {
  installNativeFetch();
  const cfg = loadConfig({ DATABASE_URL: (globalThis as any).__ORBITE_DB__ ?? 'pglite:idb://orbite', ENABLE_DEV_TOOLS: flag('orbite.dev') ? 'true' : 'false' } as any);
  const db = createPool(cfg.databaseUrl);
  await applyMigrations(db, Object.entries(MIGRATIONS).map(([path, sql]) => ({ name: path.split('/').pop()!, sql })));
  const catalog = new Catalog(db);
  await catalog.load();
  const coinbase = new CoinbaseProvider(cfg.providers.coinbase);
  const twelve = new TwelveDataProvider(cfg.providers.twelvedata);
  const demo = new DemoProvider();
  const yahoo = new YahooProvider();
  const providers = [coinbase, twelve, yahoo, demo];
  await catalog.upsert([...demo.catalogSync(), ...twelve.demoCatalog(), ...(await yahoo.catalog())]);
  // Catalogue Coinbase : attendu au plus 8 s au premier lancement (réseau mobile lent ou absent :
  // le démarrage ne doit jamais rester bloqué), puis complété en arrière-plan.
  const syncCoinbase = coinbase.catalog().then((l) => catalog.upsert(l)).catch((e) => console.warn('[orbite] catalogue Coinbase indisponible :', e.message));
  if (!catalog.get('coinbase:BTC-USD')) await Promise.race([syncCoinbase, new Promise((r) => setTimeout(r, 8000))]);
  const hub = new MarketHub(catalog);
  for (const p of providers) hub.addProvider(p);
  hub.start();
  const notifier = new Notifier(db, cfg);
  const alerts = new AlertEngine(db, hub, catalog, notifier);
  const sim = new SimService(db, hub, catalog, cfg);
  await alerts.start();
  await sim.start();
  let user = (await db.query('SELECT id, email FROM users WHERE email = $1', [LOCAL_EMAIL])).rows[0];
  if (!user) user = (await db.query("INSERT INTO users (email, password_hash) VALUES ($1, 'local-sans-mot-de-passe') RETURNING id, email", [LOCAL_EMAIL])).rows[0];
  const ctx = { cfg, db, catalog, hub, alerts, sim, notifier } as any;
  const auth = async (req: any) => {
    req.user = { id: user.id, email: 'Compte local (cet appareil)' };
  };
  const router = new LocalRouter();
  await router.register('/api', (r) => {
    r.get('/health', async () => ({ ok: true, mode: 'local', time: new Date().toISOString(), providers: hub.providerInfos().map((p) => ({ id: p.id, connected: p.connected })) }));
    r.get('/auth/me', async () => ({ user: { id: user.id, email: 'Compte local (cet appareil)' } }));
    r.post('/auth/logout', async () => ({ ok: true }));
  });
  await router.register('/api/market', (r) => marketRoutes(r, ctx, auth as any));
  await router.register('/api', (r) => userRoutes(r, ctx, auth as any));
  await router.register('/api/alerts', (r) => alertRoutes(r, ctx, auth as any));
  await router.register('/api/sim', (r) => simRoutes(r, ctx, auth as any));
  await router.register('/api/journal', (r) => journalRoutes(r, ctx, auth as any));
  await router.register('/api/replay', (r) => replayRoutes(r, ctx, auth as any));
  await router.register('/api/backtest', (r) => backtestRoutes(r, ctx, auth as any));
  await router.register('/api/broker', (r) => brokerRoutes(r, ctx, auth as any));
  await router.register('/api/assistant', (r) => assistantRoutes(r, ctx, auth as any));
  if (cfg.enableDevTools) await router.register('/api/dev', (r) => devRoutes(r, ctx, auth as any));
  return { ctx, hub, userId: user.id as string, handle: (m: string, url: string, body?: unknown): Promise<LocalResponse> => router.handle(m, url, body) };
}
