import type { Db } from './db/pool';
import type { Instrument } from '../shared/types';

const fromRow = (r: any): Instrument => ({
  id: r.id,
  symbol: r.symbol,
  name: r.name,
  assetClass: r.asset_class,
  venue: r.venue,
  venueName: r.venue_name,
  currency: r.currency,
  provider: r.provider,
  providerSymbol: r.provider_symbol,
  priceDecimals: r.price_decimals,
  quantityDecimals: r.quantity_decimals,
  timezone: r.timezone,
  sessionTemplate: r.session_template,
  baseAsset: r.base_asset,
  quoteAsset: r.quote_asset,
  underlyingId: r.underlying_id,
  expiry: r.expiry,
  multiplier: r.multiplier,
  maturity: r.maturity,
  meta: r.meta,
});

export class Catalog {
  private byId = new Map<string, Instrument>();
  constructor(private db: Db) {}

  async load() {
    const r = await this.db.query('SELECT * FROM instruments WHERE active');
    this.byId = new Map(r.rows.map((x) => [x.id, fromRow(x)]));
  }

  get(id: string) {
    return this.byId.get(id) ?? null;
  }

  all() {
    return [...this.byId.values()];
  }

  async upsert(list: Instrument[]) {
    // Écriture par lots (un aller-retour pour 200 instruments) : indispensable pour la base embarquée
    // de l'APK, où 800+ paires Coinbase insérées une à une retardaient le premier démarrage.
    const uniq = [...new Map(list.map((i) => [i.id, i])).values()];
    for (let k = 0; k < uniq.length; k += 200) {
      const chunk = uniq.slice(k, k + 200);
      const params: unknown[] = [];
      const rows = chunk.map((i) => {
        const b = params.length;
        params.push(i.id, i.symbol, i.name, i.assetClass, i.venue, i.venueName, i.currency, i.provider, i.providerSymbol, i.priceDecimals, i.quantityDecimals, i.timezone, i.sessionTemplate, i.baseAsset ?? null, i.quoteAsset ?? null, JSON.stringify(i.meta ?? {}));
        const ph = Array.from({ length: 16 }, (_, j) => `$${b + j + 1}`);
        ph[15] += '::jsonb';
        return `(${ph.join(',')})`;
      });
      await this.db.query(
        `INSERT INTO instruments (id, symbol, name, asset_class, venue, venue_name, currency, provider, provider_symbol, price_decimals, quantity_decimals, timezone, session_template, base_asset, quote_asset, meta)
         VALUES ${rows.join(',')}
         ON CONFLICT (id) DO UPDATE SET symbol=EXCLUDED.symbol, name=EXCLUDED.name, venue_name=EXCLUDED.venue_name, price_decimals=EXCLUDED.price_decimals,
           quantity_decimals=EXCLUDED.quantity_decimals, session_template=EXCLUDED.session_template, meta=EXCLUDED.meta, active=true, updated_at=now()`,
        params,
      );
      for (const i of chunk) this.byId.set(i.id, i);
    }
  }

  /**
   * Recherche locale classée : symbole exact > préfixe de symbole > nom. Les collisions de symbole
   * (même ticker sur plusieurs places) sont toutes renvoyées, avec place et devise distinctes.
   */
  search(q: string, opts: { assetClass?: string; limit?: number } = {}): Instrument[] {
    const s = q.trim().toLowerCase();
    if (!s) return [];
    const norm = (x: string) => x.toLowerCase().replace(/[-/ ]/g, '');
    const ns = norm(s);
    const scored: [number, Instrument][] = [];
    for (const i of this.byId.values()) {
      if (opts.assetClass && i.assetClass !== opts.assetClass) continue;
      const sym = norm(i.symbol);
      let score = -1;
      if (sym === ns) score = 100;
      else if (sym.startsWith(ns)) score = 80 - (sym.length - ns.length);
      else if (i.name.toLowerCase().includes(s)) score = 40;
      else if (i.baseAsset && i.baseAsset.toLowerCase() === s) score = 60;
      if (score < 0) continue;
      if (i.provider === 'simulation') score -= 30; // la simulation passe après le réel
      if (i.assetClass === 'crypto_pair' && i.quoteAsset && ['USD', 'EUR'].includes(i.quoteAsset)) score += 5;
      scored.push([score, i]);
    }
    return scored
      .sort((a, b) => b[0] - a[0] || a[1].symbol.localeCompare(b[1].symbol))
      .slice(0, opts.limit ?? 30)
      .map((x) => x[1]);
  }
}
