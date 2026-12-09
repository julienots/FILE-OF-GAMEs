import { describe, expect, it } from 'vitest';
import { YahooProvider, YAHOO_CATALOG } from '../../server/providers/yahoo';
import { SESSION_TEMPLATES } from '../../shared/sessions';
import type { LiveQuote } from '../../server/providers/types';

// Réponses au format réel de /v8/finance/chart (extraits de la vérification du 2026-12-09).
const chart = (meta: Record<string, unknown>, ts: number[] = [], q: Record<string, (number | null)[]> = {}) => ({
  chart: { result: [{ meta, timestamp: ts, indicators: { quote: [q] } }], error: null },
});

describe('Yahoo — catalogue vérifié', () => {
  it('identifiants uniques, horaires modélisés, aucun indice ni taux négociable', async () => {
    const list = await new YahooProvider(async () => ({})).catalog();
    expect(list.length).toBe(YAHOO_CATALOG.length);
    expect(new Set(list.map((i) => i.id)).size).toBe(list.length);
    for (const i of list) {
      expect(SESSION_TEMPLATES[i.sessionTemplate], `${i.id} ${i.sessionTemplate}`).toBeTruthy();
      expect(i.venue).not.toBe('UNKNOWN');
      if (i.assetClass === 'index' || i.assetClass === 'rate') expect((i.meta as any).tradable).toBe(false);
    }
    const gold = list.find((i) => i.id === 'yahoo:GC=F')!;
    expect(gold).toMatchObject({ assetClass: 'future', currency: 'USD', venueName: 'COMEX (CME Group)', sessionTemplate: 'CME_GLOBEX' });
    expect(list.find((i) => i.id === 'yahoo:ZW=F')!.currency).toBe('USD'); // cotée en cents (USX) → USD
    expect(list.find((i) => i.id === 'yahoo:SHEL.L')!.currency).toBe('GBP'); // pence → GBP
    expect(list.find((i) => i.id === 'yahoo:USDJPY=X')).toMatchObject({ symbol: 'USD/JPY', currency: 'JPY', assetClass: 'fx' });
  });
});

describe('Yahoo — cotations', () => {
  it('statut toujours DIFFÉRÉ, cents convertis en dollars, horodatage fournisseur conservé', async () => {
    const p = new YahooProvider(async () => chart({ currency: 'USX', regularMarketPrice: 566.5, chartPreviousClose: 560, regularMarketTime: 1796843997, regularMarketVolume: 1200 }));
    const [wheat] = (await p.catalog()).filter((i) => i.id === 'yahoo:ZW=F');
    const q = (await p.snapshot(wheat)) as LiveQuote;
    expect(q.status).toBe('DIFFERE');
    expect(Number(q.last)).toBeCloseTo(5.665, 6);
    expect(Number(q.prevClose)).toBeCloseTo(5.6, 6);
    expect(q.quoteTime).toBe(new Date(1796843997 * 1000).toISOString());
    expect(q.bid).toBeNull(); // Yahoo chart ne fournit pas de bid/ask : jamais inventé
  });

  it('devise : prix indicatif, pas de « dernier prix négocié »', async () => {
    const p = new YahooProvider(async () => chart({ currency: 'JPY', regularMarketPrice: 161.062, regularMarketTime: 1796852000 }));
    const fx = (await p.catalog()).find((i) => i.id === 'yahoo:USDJPY=X')!;
    const q = (await p.snapshot(fx))!;
    expect(q.last).toBeNull();
    expect(q.indicative).toBe('161.062');
  });

  it('bougies : trous Yahoo ignorés (jamais comblés), limite respectée, 4 h agrégées depuis 1 h', async () => {
    const t0 = 1796817600; // multiple de 4 h
    const p = new YahooProvider(async () =>
      chart({ currency: 'USD' }, [t0, t0 + 3600, t0 + 7200, t0 + 10800, t0 + 14400], { open: [1, 2, null, 4, 5], high: [2, 3, null, 5, 6], low: [0.5, 1.5, null, 3.5, 4.5], close: [1.5, 2.5, null, 4.5, 5.5], volume: [10, 20, null, 40, 50] }),
    );
    const gold = (await p.catalog()).find((i) => i.id === 'yahoo:GC=F')!;
    const s1 = await p.candles(gold, '1h', 3);
    expect(s1.candles.map((c) => c.t)).toEqual([t0 + 3600, t0 + 10800, t0 + 14400]);
    expect(s1.status).toBe('DIFFERE');
    expect(s1.note).toMatch(/roulement/);
    const s4 = await p.candles(gold, '4h', 10);
    expect(s4.candles).toEqual([
      { t: t0, o: 1, h: 5, l: 0.5, c: 4.5, v: 70 },
      { t: t0 + 14400, o: 5, h: 6, l: 4.5, c: 5.5, v: 50 },
    ]);
  });
});

describe('Yahoo — respect des limites du fournisseur', () => {
  it('une requête à la fois, espacées d’au moins 1,5 s', async () => {
    const calls: number[] = [];
    let inFlight = 0;
    let maxInFlight = 0;
    const p = new YahooProvider(async () => {
      calls.push(Date.now());
      maxInFlight = Math.max(maxInFlight, ++inFlight);
      await new Promise((r) => setTimeout(r, 20));
      inFlight--;
      return chart({ currency: 'EUR', regularMarketPrice: 1, regularMarketTime: 1 });
    });
    const list = (await p.catalog()).slice(0, 3);
    await Promise.all(list.map((i) => p.snapshot(i)));
    expect(maxInFlight).toBe(1);
    expect(calls[1] - calls[0]).toBeGreaterThanOrEqual(1450);
    expect(calls[2] - calls[1]).toBeGreaterThanOrEqual(1450);
  }, 10_000);

  it('429 : pause automatique, aucune requête pendant la pause, message explicite', async () => {
    let n = 0;
    const p = new YahooProvider(async () => {
      n++;
      throw Object.assign(new Error('Too Many Requests'), { status: 429 });
    });
    const i = (await p.catalog())[0];
    await expect(p.snapshot(i)).rejects.toThrow(/pause/);
    expect(p.pausedUntilMs()).toBeGreaterThan(Date.now() + 100_000);
    expect(p.info().error).toMatch(/429/);
    expect(p.info().connected).toBe(false);
    await expect(p.snapshot(i)).rejects.toThrow(/reprise/);
    expect(n).toBe(1); // la seconde demande n'a pas touché le réseau
  });

  it('abonnement à 30 instruments : aucune rafale de requêtes', async () => {
    let n = 0;
    const p = new YahooProvider(async () => {
      n++;
      return chart({ currency: 'USD', regularMarketPrice: 1, regularMarketTime: 1 });
    });
    p.subscribe((await p.catalog()).slice(0, 30));
    await new Promise((r) => setTimeout(r, 50));
    expect(n).toBe(0);
  });
});
