import { later } from '../../shared/timers';
import type { FastifyInstance, preHandlerHookHandler } from 'fastify';
import { z } from 'zod';
import type { Ctx } from '../app';
import { SESSION_TEMPLATES, sessionState } from '../../shared/sessions';
import { TIMEFRAME_SECONDS, type Timeframe, type Instrument } from '../../shared/types';
import { TwelveDataProvider } from '../providers/twelvedata';
import { COVERAGE } from '../coverage';
import { fetchNews } from '../news';

const TF = z.enum(['1m', '5m', '15m', '1h', '4h', '1d', '1w', '1M']);

export const SCREENER_UNIVERSES: Record<string, { label: string; ids: (ctx: Ctx) => string[]; period: string }> = {
  'crypto-usd': {
    label: 'Crypto / USD — Coinbase Exchange (30 paires majeures)',
    period: 'variation sur 24 h glissantes (open_24h Coinbase)',
    ids: (ctx) =>
      ['BTC', 'ETH', 'SOL', 'XRP', 'ADA', 'DOGE', 'AVAX', 'LINK', 'DOT', 'LTC', 'BCH', 'UNI', 'ATOM', 'XLM', 'ETC', 'FIL', 'AAVE', 'ALGO', 'NEAR', 'APT', 'ARB', 'OP', 'SUI', 'SHIB', 'HBAR', 'ICP', 'MKR', 'CRV', 'GRT', 'SEI']
        .map((b) => `coinbase:${b}-USD`)
        .filter((id) => ctx.catalog.get(id)),
  },
  'crypto-eur': {
    label: 'Crypto / EUR — Coinbase Exchange',
    period: 'variation sur 24 h glissantes (open_24h Coinbase)',
    ids: (ctx) => ['BTC', 'ETH', 'SOL', 'XRP', 'ADA', 'DOGE', 'LINK', 'DOT', 'LTC', 'AVAX'].map((b) => `coinbase:${b}-EUR`).filter((id) => ctx.catalog.get(id)),
  },
  'matieres-premieres': {
    label: 'Matières premières — futures continus (Yahoo, différé)',
    period: 'variation depuis la clôture précédente',
    ids: (ctx) => ['GC=F', 'SI=F', 'PL=F', 'PA=F', 'HG=F', 'CL=F', 'BZ=F', 'NG=F', 'RB=F', 'HO=F', 'ZW=F', 'ZC=F', 'ZS=F', 'KC=F', 'SB=F', 'CC=F'].map((s) => `yahoo:${s}`).filter((id) => ctx.catalog.get(id)),
  },
  'indices-monde': {
    label: 'Indices mondiaux (Yahoo, différé)',
    period: 'variation depuis la clôture précédente',
    ids: (ctx) => ctx.catalog.all().filter((i) => i.provider === 'yahoo' && i.assetClass === 'index').map((i) => i.id),
  },
  'actions-europe-asie': {
    label: 'Actions Europe et Asie (Yahoo, différé)',
    period: 'variation depuis la clôture précédente (devise de cotation)',
    ids: (ctx) => ctx.catalog.all().filter((i) => i.provider === 'yahoo' && i.assetClass === 'equity').map((i) => i.id).slice(0, 40),
  },
  'us-demo': {
    label: 'Actions/ETF US — Twelve Data (clé démo : AAPL, QQQ)',
    period: 'variation depuis la clôture précédente',
    ids: (ctx) => ['twelvedata:AAPL:XNGS', 'twelvedata:QQQ:XNMS'].filter((id) => ctx.catalog.get(id)),
  },
};

export function changePct(ctx: Ctx, id: string): { pct: number | null; period: string | null } {
  const v = ctx.hub.view(id);
  const inst = ctx.catalog.get(id);
  if (!v || !inst) return { pct: null, period: null };
  const px = Number(v.last ?? v.indicative);
  if (!isFinite(px) || (v.last == null && v.indicative == null)) return { pct: null, period: null };
  if (v.open24h && inst.provider === 'coinbase') return { pct: (px / Number(v.open24h) - 1) * 100, period: '24 h glissantes' };
  if (v.prevClose) return { pct: (px / Number(v.prevClose) - 1) * 100, period: 'depuis la clôture précédente' };
  return { pct: null, period: null };
}

export async function marketRoutes(r: FastifyInstance, ctx: Ctx, auth: preHandlerHookHandler) {
  r.addHook('preHandler', auth);

  const describe = (i: Instrument) => ({
    ...i,
    session: sessionState(i.sessionTemplate),
    sessionSource: SESSION_TEMPLATES[i.sessionTemplate]?.source ?? 'Horaires non modélisés pour cette place',
    quote: ctx.hub.view(i.id),
    providerName: ctx.hub.provider(i.provider)?.name ?? i.provider,
  });

  r.get('/search', async (req) => {
    const q = z.object({ q: z.string().max(60).default(''), assetClass: z.string().max(30).optional(), remote: z.coerce.boolean().optional() }).parse(req.query);
    let remoteError: string | null = null;
    if (q.remote && q.q.trim().length >= 1) {
      // Recherche étendue : Yahoo (sans clé, places mondiales) puis Twelve Data.
      const errors: string[] = [];
      for (const pid of ['yahoo', 'twelvedata']) {
        const p = ctx.hub.provider(pid);
        if (!p?.search) continue;
        try {
          await ctx.catalog.upsert(await p.search(q.q.trim()));
        } catch (e) {
          errors.push(`${p.name} : ${(e as Error).message}`);
        }
      }
      remoteError = errors.length ? errors.join(' ; ') : null;
    }
    const results = ctx.catalog.search(q.q, { assetClass: q.assetClass });
    // Signale les collisions de symbole : même symbole, places différentes.
    const counts = new Map<string, number>();
    results.forEach((i) => counts.set(i.symbol, (counts.get(i.symbol) ?? 0) + 1));
    return { results: results.map((i) => ({ ...describe(i), collision: (counts.get(i.symbol) ?? 0) > 1 })), remoteError };
  });

  r.get('/instruments/:id', async (req, reply) => {
    const { id } = z.object({ id: z.string().max(120) }).parse(req.params);
    const i = ctx.catalog.get(id);
    if (!i) return reply.code(404).send({ error: 'Instrument inconnu' });
    return { instrument: describe(i), provider: ctx.hub.provider(i.provider)?.info() ?? null };
  });

  r.get('/quotes', async (req) => {
    const { ids } = z.object({ ids: z.string().max(4000) }).parse(req.query);
    return { quotes: ids.split(',').filter(Boolean).slice(0, 200).map((id) => ctx.hub.view(id)).filter(Boolean) };
  });

  r.get('/candles/:id', async (req, reply) => {
    const { id } = z.object({ id: z.string().max(120) }).parse(req.params);
    const q = z.object({ tf: TF.default('1h'), limit: z.coerce.number().int().min(10).max(1000).default(300) }).parse(req.query);
    const i = ctx.catalog.get(id);
    if (!i) return reply.code(404).send({ error: 'Instrument inconnu' });
    const p = ctx.hub.provider(i.provider);
    if (!p) return reply.code(503).send({ error: 'Fournisseur non disponible' });
    const s = await p.candles(i, q.tf as Timeframe, q.limit);
    // Pour les flux en continu, la bougie 1 min en cours est complétée par les ticks reçus.
    const live = ctx.hub.liveCandle(id);
    if (live && q.tf === '1m') {
      const last = s.candles[s.candles.length - 1];
      if (!last || live.t > last.t) s.candles.push({ ...live });
      else if (live.t === last.t) Object.assign(last, { h: Math.max(last.h, live.h), l: Math.min(last.l, live.l), c: live.c });
    }
    return { ...s, stepSeconds: TIMEFRAME_SECONDS[q.tf as Timeframe] };
  });

  r.get('/providers', async () => ({ providers: ctx.hub.providerInfos() }));

  r.get('/coverage', async () => ({
    generatedAt: new Date().toISOString(),
    rows: COVERAGE.map((row) => {
      const info = row.providerId ? ctx.hub.provider(row.providerId)?.info() : null;
      return { ...row, liveStatus: info ? { connected: info.connected, lastMessageAt: info.lastMessageAt, error: info.error } : null };
    }),
  }));

  r.get('/screener', async (req) => {
    const q = z
      .object({
        universe: z.string().default('crypto-usd'),
        minChange: z.coerce.number().optional(),
        maxChange: z.coerce.number().optional(),
        freshOnly: z.coerce.boolean().optional(),
        sort: z.enum(['change', 'symbol', 'volume']).default('change'),
      })
      .parse(req.query);
    const u = SCREENER_UNIVERSES[q.universe];
    if (!u) return { error: 'Univers inconnu', universes: Object.entries(SCREENER_UNIVERSES).map(([k, v]) => ({ id: k, label: v.label })) };
    const ids = u.ids(ctx);
    // Abonnement temporaire de l'univers (libéré après 2 min sans consultation).
    ctx.hub.acquire(`screener:${q.universe}`, ids);
    later(() => ctx.hub.release(`screener:${q.universe}`, ids), 120_000);
    let rows = ids.map((id) => {
      const i = ctx.catalog.get(id)!;
      const v = ctx.hub.view(id)!;
      const ch = changePct(ctx, id);
      return { instrument: i, quote: v, changePct: ch.pct, period: ch.period, volume: v.volume != null ? Number(v.volume) : null };
    });
    if (q.freshOnly) rows = rows.filter((x) => x.quote.freshness === 'fresh');
    if (q.minChange != null) rows = rows.filter((x) => x.changePct != null && x.changePct >= q.minChange!);
    if (q.maxChange != null) rows = rows.filter((x) => x.changePct != null && x.changePct <= q.maxChange!);
    rows.sort((a, b) =>
      q.sort === 'symbol' ? a.instrument.symbol.localeCompare(b.instrument.symbol) : q.sort === 'volume' ? (b.volume ?? -1) - (a.volume ?? -1) : (b.changePct ?? -Infinity) - (a.changePct ?? -Infinity),
    );
    return {
      universe: { id: q.universe, label: u.label, period: u.period, currency: ctx.catalog.get(ids[0])?.currency ?? null, size: ids.length },
      universes: Object.entries(SCREENER_UNIVERSES).map(([k, v]) => ({ id: k, label: v.label })),
      asOf: new Date().toISOString(),
      rows,
    };
  });

  r.get('/overview', async () => {
    // Vue mondiale : uniquement des instruments réellement suivis, groupés par classe et région.
    const yahoo = (syms: string[]) => syms.map((s) => `yahoo:${s}`);
    const ids = [
      ...SCREENER_UNIVERSES['crypto-usd'].ids(ctx).slice(0, 12),
      ...SCREENER_UNIVERSES['us-demo'].ids(ctx),
      'twelvedata:EUR/USD',
      ...yahoo(['^GSPC', '^IXIC', '^DJI', '^GSPTSE', '^BVSP', '^FCHI', '^GDAXI', '^STOXX50E', '^FTSE', '^SSMI', '^IBEX', 'FTSEMIB.MI', '^N225', '^HSI', '000001.SS', '^KS11', '^BSESN', '^AXJO']),
      ...yahoo(['GC=F', 'SI=F', 'HG=F', 'CL=F', 'BZ=F', 'NG=F', 'ZW=F', 'ZC=F', 'KC=F', 'CC=F']),
      ...yahoo(['^TNX', '^FVX', '^TYX', '^VIX']),
      ...yahoo(['GBPUSD=X', 'USDJPY=X', 'USDCHF=X']),
    ].filter((id) => ctx.catalog.get(id));
    ctx.hub.acquire('overview', ids);
    later(() => ctx.hub.release('overview', ids), 120_000);
    const region = (i: Instrument) =>
      i.assetClass === 'future' ? 'Matières premières (futures)' : i.assetClass === 'rate' || i.id === 'yahoo:^VIX' ? 'Taux et volatilité (US)' : i.assetClass === 'fx' ? 'Devises' : regionOf(i);
    const regionOf = (i: Instrument) => (i.venue === 'COINBASE' || i.venue === 'CRYPTO' ? 'Mondial (crypto)' : i.timezone.startsWith('America') ? 'Amériques' : i.timezone.startsWith('Europe') ? 'Europe' : i.timezone.startsWith('Asia') ? 'Asie' : 'Mondial');
    return {
      asOf: new Date().toISOString(),
      tiles: ids.map((id) => {
        const i = ctx.catalog.get(id)!;
        const ch = changePct(ctx, id);
        return { instrument: i, region: region(i), quote: ctx.hub.view(id), changePct: ch.pct, period: ch.period };
      }),
      note: 'Carte de chaleur : les variations ne sont colorées ensemble que si elles portent sur la même période (indiquée sur chaque groupe).',
    };
  });

  r.get('/news', async () => fetchNews());

  r.get('/calendar', async () => ({
    configured: false,
    events: [],
    message: 'Aucune source de calendrier économique vérifiée n’est intégrée. Les alertes sur événements sont donc indisponibles (voir docs/COUVERTURE.md).',
  }));

  r.get('/sessions', async () => ({ templates: Object.values(SESSION_TEMPLATES).map((t) => ({ ...t, state: sessionState(t.key) })) }));
}
