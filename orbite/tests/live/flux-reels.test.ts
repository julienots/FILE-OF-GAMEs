/**
 * Tests sur flux RÉELS (réseau requis) : LIVE=1 npx vitest run tests/live
 * Vérifie : cotation Coinbase réelle + bougie 1 min mise à jour, coupure provoquée → « flux
 * interrompu », reconnexion → resynchronisation par instantané REST ; cotation Twelve Data AAPL.
 */
import { describe, it, expect, beforeAll, afterAll } from 'vitest';
import type { Db } from '../../server/db/pool';
import { Catalog } from '../../server/catalog';
import { MarketHub } from '../../server/hub';
import { CoinbaseProvider } from '../../server/providers/coinbase';
import { TwelveDataProvider } from '../../server/providers/twelvedata';
import { createPool } from '../../server/db/pool';
import { migrate } from '../../server/db/migrate';
import { TEST_DB } from '../integration/helpers';

const wait = (ms: number) => new Promise((r) => setTimeout(r, ms));
const until = async (fn: () => boolean, ms: number) => {
  const t0 = Date.now();
  while (Date.now() - t0 < ms) {
    if (fn()) return true;
    await wait(100);
  }
  return false;
};

let db: Db, catalog: Catalog, hub: MarketHub, cb: CoinbaseProvider, td: TwelveDataProvider;
const BTC = 'coinbase:BTC-USD';
const log: string[] = [];

beforeAll(async () => {
  db = createPool(TEST_DB);
  await migrate(db);
  catalog = new Catalog(db);
  cb = new CoinbaseProvider({ wsUrl: 'wss://ws-feed.exchange.coinbase.com', restUrl: 'https://api.exchange.coinbase.com' });
  td = new TwelveDataProvider({ apiKey: process.env.TWELVEDATA_API_KEY ?? null, creditsPerMinute: 8, realtimeExchanges: ['NASDAQ', 'NYSE', 'FOREX', 'CRYPTO'], restUrl: 'https://api.twelvedata.com' });
  await catalog.upsert((await cb.catalog()).filter((i) => i.id === BTC));
  await catalog.upsert(td.demoCatalog());
  hub = new MarketHub(catalog);
  hub.addProvider(cb);
  hub.addProvider(td);
  hub.start();
});
afterAll(async () => {
  hub.stop();
  await db.end();
  console.log(log.join('\n'));
});

describe('flux réel Coinbase', () => {
  it('met à jour une cotation et une bougie, détecte une coupure provoquée et resynchronise', async () => {
    const quotes: any[] = [];
    const events: any[] = [];
    hub.on('quote', (v) => v.instrumentId === BTC && quotes.push(v));
    hub.on('event', (e) => events.push(e));
    hub.acquire('live-test', [BTC]);
    expect(await until(() => quotes.length >= 3, 20_000)).toBe(true);
    const q = quotes[quotes.length - 1];
    expect(q.status).toBe('DIRECT');
    expect(q.provider).toBe('coinbase');
    expect(Number(q.last)).toBeGreaterThan(0);
    const lag = Date.parse(q.receivedAt) - Date.parse(q.quoteTime);
    log.push(`[live] BTC-USD last=${q.last} bid=${q.bid} ask=${q.ask} quoteTime=${q.quoteTime} receivedAt=${q.receivedAt} latence mesurée=${lag} ms`);
    const c1 = hub.liveCandle(BTC);
    expect(c1).not.toBeNull();
    expect(events.some((e) => e.type === 'candle' && e.instrumentId === BTC)).toBe(true);
    log.push(`[live] bougie 1 min en cours : ${JSON.stringify(c1)}`);

    // Coupure provoquée
    const before = events.length;
    cb.forceDisconnect();
    expect(await until(() => hub.view(BTC)!.freshness === 'interrupted', 5000)).toBe(true);
    log.push(`[live] après coupure : freshness=${hub.view(BTC)!.freshness}, erreur fournisseur="${cb.info().error}"`);
    // Reconnexion automatique + resynchronisation
    expect(await until(() => cb.info().connected, 15_000)).toBe(true);
    expect(await until(() => events.slice(before).some((e) => e.type === 'resync' && e.data.instrumentIds.includes(BTC)), 15_000)).toBe(true);
    const nQuotes = quotes.length;
    expect(await until(() => quotes.length > nQuotes && hub.view(BTC)!.freshness === 'fresh', 20_000)).toBe(true);
    log.push(`[live] reconnecté (reconnexions=${cb.reconnects}), resynchronisé, freshness=${hub.view(BTC)!.freshness}`);
    hub.release('live-test');
  }, 90_000);

  it('historique de bougies Coinbase (1 h) cohérent', async () => {
    const s = await cb.candles(catalog.get(BTC)!, '1h', 50);
    expect(s.candles.length).toBeGreaterThan(40);
    for (let k = 1; k < s.candles.length; k++) expect(s.candles[k].t).toBeGreaterThan(s.candles[k - 1].t);
    expect(s.candles.every((k) => k.l <= Math.min(k.o, k.c) && k.h >= Math.max(k.o, k.c))).toBe(true);
  });
});

describe('flux réel Twelve Data', () => {
  it('cotation AAPL (Nasdaq) avec statut, place, devise et horodatage', async () => {
    const i = catalog.get('twelvedata:AAPL:XNGS')!;
    const q = await td.snapshot(i);
    expect(q).not.toBeNull();
    expect(Number(q!.last)).toBeGreaterThan(0);
    expect(q!.bid).toBeNull(); // non fourni par /quote : jamais inventé
    log.push(`[live] AAPL last=${q!.last} status=${q!.status} quoteTime=${q!.quoteTime} venue=${i.venueName} devise=${i.currency}`);
    const s = await td.candles(i, '1d', 30);
    expect(s.adjusted).toBe('adjusted');
    expect(s.candles.length).toBeGreaterThan(10);
    expect(s.candles[s.candles.length - 1].t * 1000).toBeLessThan(Date.now());
  });
  it('EUR/USD : prix indicatif, pas de dernier prix négocié', async () => {
    const q = await td.snapshot(catalog.get('twelvedata:EUR/USD')!);
    expect(q!.last).toBeNull();
    expect(Number(q!.indicative)).toBeGreaterThan(0);
    log.push(`[live] EUR/USD indicatif=${q!.indicative} status=${q!.status} quoteTime=${q!.quoteTime}`);
  });
});
