import { describe, expect, it } from 'vitest';
import { YahooProvider } from '../../server/providers/yahoo';

// Appels réels à Yahoo (lancés seulement avec LIVE=1). Trois requêtes espacées : rien de plus.
describe.skipIf(!process.env.LIVE)('Yahoo — flux réel', () => {
  it('or (future COMEX), CAC 40 et bougies journalières', async () => {
    const p = new YahooProvider();
    const cat = await p.catalog();
    const gold = cat.find((i) => i.id === 'yahoo:GC=F')!;
    const cac = cat.find((i) => i.id === 'yahoo:^FCHI')!;
    const g = (await p.snapshot(gold))!;
    expect(g.status).toBe('DIFFERE');
    expect(Number(g.last)).toBeGreaterThan(100);
    expect(Date.now() - Date.parse(g.quoteTime)).toBeLessThan(5 * 86_400_000);
    const c = (await p.snapshot(cac))!;
    expect(Number(c.last)).toBeGreaterThan(1000);
    const s = await p.candles(gold, '1d', 30);
    expect(s.candles.length).toBeGreaterThan(15);
    expect(s.candles.every((k) => k.h >= k.l && k.h >= Math.min(k.o, k.c))).toBe(true);
    console.log(`Or ${g.last} USD (${g.quoteTime}) · CAC 40 ${c.last} · ${s.candles.length} bougies`);
  }, 60_000);
});
