import type { Config } from './config';
import { createPool, type Db } from './db/pool';
import { migrate } from './db/migrate';
import { Catalog } from './catalog';
import { MarketHub } from './hub';
import { CoinbaseProvider } from './providers/coinbase';
import { TwelveDataProvider } from './providers/twelvedata';
import { DemoProvider } from './providers/demo';
import { YahooProvider } from './providers/yahoo';
import { Notifier } from './notifier';
import { AlertEngine } from './alerts-engine';
import { SimService } from './sim-service';
import type { Ctx } from './app';
import type { MarketProvider } from './providers/types';

export interface RuntimeOptions {
  /** Remplace les fournisseurs (tests). */
  providers?: MarketProvider[];
  skipCatalogSync?: boolean;
}

export async function createRuntime(cfg: Config, opts: RuntimeOptions = {}): Promise<Ctx & { close: () => Promise<void> }> {
  const db: Db = createPool(cfg.databaseUrl);
  await migrate(db);
  const catalog = new Catalog(db);
  await catalog.load();
  const hub = new MarketHub(catalog);
  const providers: MarketProvider[] = opts.providers ?? [];
  if (!opts.providers) {
    if (cfg.providers.coinbase.enabled) providers.push(new CoinbaseProvider(cfg.providers.coinbase));
    providers.push(new TwelveDataProvider(cfg.providers.twelvedata));
    if (cfg.providers.yahoo.enabled) providers.push(new YahooProvider());
    if (cfg.providers.demo.enabled) providers.push(new DemoProvider());
  }
  if (!opts.skipCatalogSync) {
    for (const p of providers) {
      try {
        if (p instanceof TwelveDataProvider) await catalog.upsert(p.demoCatalog());
        else if (p.catalog) await catalog.upsert(await p.catalog());
      } catch (e) {
        console.warn(`[catalogue] ${p.id} : synchronisation impossible (${(e as Error).message}) — catalogue en base conservé`);
      }
    }
  }
  for (const p of providers) hub.addProvider(p);
  hub.start();
  const notifier = new Notifier(db, cfg);
  const alerts = new AlertEngine(db, hub, catalog, notifier);
  const sim = new SimService(db, hub, catalog, cfg);
  if (cfg.engines) {
    await alerts.start();
    await sim.start();
  }
  return {
    cfg, db, catalog, hub, notifier, alerts, sim,
    close: async () => {
      alerts.stop();
      sim.stop();
      hub.stop();
      await db.end();
    },
  };
}
