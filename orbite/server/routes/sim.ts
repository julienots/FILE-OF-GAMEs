import type { FastifyInstance, preHandlerHookHandler } from 'fastify';
import { z } from 'zod';
import type { Ctx } from '../app';
import { audit } from '../auth';

const Dec = z.string().trim().regex(/^\d+(\.\d+)?$/, 'nombre décimal attendu').max(40);
export const OrderBody = z.object({
  accountId: z.string().uuid().optional(),
  instrumentId: z.string().max(120),
  side: z.enum(['buy', 'sell']),
  type: z.enum(['market', 'limit', 'stop', 'stop_limit']),
  qty: Dec.optional(),
  amount: Dec.optional(),
  limitPrice: Dec.optional().nullable(),
  stopPrice: Dec.optional().nullable(),
  tif: z.enum(['gtc', 'day', 'ioc']).default('gtc'),
  clientRef: z.string().min(8).max(80),
});

export async function simRoutes(r: FastifyInstance, ctx: Ctx, auth: preHandlerHookHandler) {
  r.addHook('preHandler', auth);

  r.get('/portfolio', async (req) => {
    const { accountId } = z.object({ accountId: z.string().uuid().optional() }).parse(req.query);
    return ctx.sim.portfolio(req.user!.id, accountId);
  });

  r.post('/reset', async (req) => {
    const b = z.object({ cash: Dec, currency: z.enum(['USD', 'EUR', 'GBP', 'CHF', 'JPY']) }).parse(req.body);
    await ctx.sim.resetMain(req.user!.id, b.cash, b.currency);
    await audit(ctx.db, req.user!.id, 'sim_reset', b, req.ip);
    return ctx.sim.portfolio(req.user!.id);
  });

  r.get('/model', async () => ({ model: ctx.sim.model, doc: 'docs/SIMULATION.md' }));

  r.post('/preview', async (req) => {
    const b = OrderBody.omit({ clientRef: true }).parse(req.body);
    return ctx.sim.preview(req.user!.id, b);
  });

  r.post('/orders', { config: { rateLimit: { max: 60, timeWindow: '1 minute' } } }, async (req) => {
    const b = OrderBody.parse(req.body);
    const res = await ctx.sim.place(req.user!.id, b);
    if (!res.duplicate) await audit(ctx.db, req.user!.id, 'sim_order', { id: res.order.id, instrumentId: b.instrumentId, side: b.side, type: b.type, status: res.order.status }, req.ip);
    return res;
  });

  r.get('/orders', async (req) => {
    const q = z.object({ accountId: z.string().uuid().optional(), status: z.enum(['open', 'all']).default('all') }).parse(req.query);
    const acc = await ctx.sim.account(req.user!.id, q.accountId);
    const rows = (
      await ctx.db.query(
        `SELECT * FROM sim_orders WHERE account_id = $1 AND user_id = $2 ${q.status === 'open' ? "AND status IN ('pending','partially_filled')" : ''} ORDER BY created_at DESC LIMIT 300`,
        [acc.id, req.user!.id],
      )
    ).rows;
    return { orders: rows.map((o) => ({ ...o, instrument: ctx.catalog.get(o.instrument_id) })) };
  });

  r.delete('/orders/:id', async (req) => {
    const { id } = z.object({ id: z.string().uuid() }).parse(req.params);
    const o = await ctx.sim.cancel(req.user!.id, id);
    await audit(ctx.db, req.user!.id, 'sim_cancel', { id }, req.ip);
    return { order: o };
  });

  r.get('/fills', async (req) => {
    const { accountId } = z.object({ accountId: z.string().uuid().optional() }).parse(req.query);
    const acc = await ctx.sim.account(req.user!.id, accountId);
    const rows = (await ctx.db.query('SELECT f.*, o.instrument_id, o.side FROM sim_fills f JOIN sim_orders o ON o.id = f.order_id WHERE f.account_id = $1 ORDER BY f.at DESC LIMIT 300', [acc.id])).rows;
    return { fills: rows };
  });
}
