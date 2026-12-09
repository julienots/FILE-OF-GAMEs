import type { FastifyInstance, preHandlerHookHandler } from 'fastify';
import { z } from 'zod';
import type { Ctx } from '../app';
import type { Timeframe } from '../../shared/types';
import { lookaheadCheck, runBacktest, tuneAndValidate, type Strategy } from '../../shared/backtest';

const StrategyZ = z.discriminatedUnion('kind', [
  z.object({ kind: z.literal('sma_cross'), fast: z.number().int().min(2).max(200), slow: z.number().int().min(3).max(400) }),
  z.object({ kind: z.literal('rsi_reversion'), period: z.number().int().min(2).max(100), buyBelow: z.number().min(1).max(99), sellAbove: z.number().min(1).max(99) }),
]);

export async function backtestRoutes(r: FastifyInstance, ctx: Ctx, auth: preHandlerHookHandler) {
  r.addHook('preHandler', auth);

  r.post('/', { config: { rateLimit: { max: 20, timeWindow: '1 minute' } } }, async (req, reply) => {
    const b = z
      .object({
        instrumentId: z.string().max(120),
        timeframe: z.enum(['5m', '15m', '1h', '4h', '1d']),
        bars: z.number().int().min(100).max(1000).default(500),
        strategy: StrategyZ,
        grid: z.array(StrategyZ).max(25).optional(),
        validationPct: z.number().min(10).max(60).default(30),
        initialCash: z.number().positive().max(1e9).default(10000),
        positionPct: z.number().min(1).max(100).default(100),
        feeBps: z.number().min(0).max(500).default(10),
        slippageBps: z.number().min(0).max(500).default(5),
        spreadBps: z.number().min(0).max(500).default(10),
      })
      .parse(req.body);
    const inst = ctx.catalog.get(b.instrumentId);
    if (!inst) return reply.code(404).send({ error: 'Instrument inconnu' });
    const series = await ctx.hub.provider(inst.provider)!.candles(inst, b.timeframe as Timeframe, b.bars);
    const c = series.candles;
    if (c.length < 60) return { insufficient: true, message: `Données insuffisantes : ${c.length} bougies disponibles (minimum 60).` };
    const model = { spreadBps: b.spreadBps, slippageBps: b.slippageBps, feeBps: b.feeBps, minFee: '0', partialFromTradeSize: false };
    const base = { strategy: b.strategy as Strategy, initialCash: b.initialCash, positionPct: b.positionPct, model };
    const tv = tuneAndValidate(c, base, (b.grid?.length ? b.grid : [b.strategy]) as Strategy[], b.validationPct);
    const full = runBacktest(c, { ...base, strategy: tv.chosen });
    const leak = lookaheadCheck(c, tv.chosen);
    const result = {
      universe: { instrument: inst, provider: series.provider, dataStatus: series.status, adjusted: series.adjusted, note: series.note ?? null },
      period: { from: new Date(c[0].t * 1000).toISOString(), to: new Date(c[c.length - 1].t * 1000).toISOString(), bars: c.length, timeframe: b.timeframe },
      rules: { chosen: tv.chosen, grid: b.grid ?? null, execution: 'Signal à la clôture de la bougie i, ordre au marché exécuté à l’ouverture de i+1 ; position longue uniquement, sans levier.' },
      costs: { feeBps: b.feeBps, slippageBps: b.slippageBps, spreadBps: b.spreadBps },
      split: tv.split,
      tuning: tv.tuning,
      train: summarize(tv.train),
      validation: tv.validation ? summarize(tv.validation) : null,
      full: summarize(full),
      equity: full.equity,
      trades: full.trades.slice(-200),
      lookahead: { ...leak, method: 'Les signaux recalculés sur des préfixes du jeu de données sont identiques à ceux du jeu complet.' },
      limits: [
        'Historique fourni par le fournisseur ; peut être incomplet (Coinbase ne publie pas de bougie sans transaction).',
        'Ordre intra-bougie inconnu : exécution à l’ouverture suivante, convention pessimiste pour les stops.',
        'Les indicateurs repartent de zéro sur la période de validation (période de chauffe incluse dans les résultats).',
        'Les performances passées simulées ne préjugent pas des performances futures et ne constituent pas une promesse de rendement.',
      ],
    };
    const saved = await ctx.db.query('INSERT INTO backtests (user_id, params, result) VALUES ($1,$2,$3) RETURNING id, created_at', [req.user!.id, b, { ...result, equity: undefined, trades: undefined }]);
    return { id: saved.rows[0].id, ...result };
  });

  r.get('/', async (req) => ({ backtests: (await ctx.db.query('SELECT id, params, result, created_at FROM backtests WHERE user_id = $1 ORDER BY created_at DESC LIMIT 30', [req.user!.id])).rows }));
}

function summarize(r: ReturnType<typeof runBacktest>) {
  return { bars: r.bars, from: new Date(r.from * 1000).toISOString(), to: new Date(r.to * 1000).toISOString(), trades: r.tradeCount, netReturnPct: +r.netReturnPct.toFixed(2), buyHoldReturnPct: +r.buyHoldReturnPct.toFixed(2), maxDrawdownPct: +r.maxDrawdownPct.toFixed(2), winRatePct: r.winRatePct == null ? null : +r.winRatePct.toFixed(1), totalFees: +r.totalFees.toFixed(2), exposurePct: +r.exposurePct.toFixed(1) };
}
