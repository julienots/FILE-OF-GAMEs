import type { FastifyInstance, preHandlerHookHandler } from 'fastify';
import { z } from 'zod';
import type { Ctx } from '../app';
import { AlpacaClient, safeSubmit, BrokerError } from '../broker/alpaca';
import { audit } from '../auth';

/**
 * Module courtier OPTIONNEL, désactivé par défaut (ALPACA_ENABLED=false). Clés côté serveur
 * uniquement, réservées aux comptes listés dans BROKER_ALLOWED_EMAILS. Aucun levier, aucun trading
 * automatique. Seul l'environnement paper est accepté sauf BROKER_ALLOW_LIVE=true.
 */
export async function brokerRoutes(r: FastifyInstance, ctx: Ctx, auth: preHandlerHookHandler) {
  r.addHook('preHandler', auth);
  const c = ctx.cfg.broker.alpaca;
  const allowed = (process.env.BROKER_ALLOWED_EMAILS ?? '').split(',').map((s) => s.trim().toLowerCase()).filter(Boolean);
  const allowLive = process.env.BROKER_ALLOW_LIVE === 'true';
  const client = c.enabled && c.keyId && c.secret ? new AlpacaClient({ keyId: c.keyId, secret: c.secret, baseUrl: c.baseUrl }) : null;

  const gate = (email: string): { ok: false; reason: string } | { ok: true; client: AlpacaClient } => {
    if (!c.enabled) return { ok: false, reason: 'Module courtier non activé (ALPACA_ENABLED=false). La simulation reste pleinement utilisable.' };
    if (!client) return { ok: false, reason: 'Module courtier activé mais clés absentes : non connecté.' };
    if (client.environment === 'live' && !allowLive) return { ok: false, reason: 'Environnement réel refusé : seul le bac à sable (paper) est autorisé.' };
    if (!allowed.includes(email.toLowerCase())) return { ok: false, reason: 'Votre compte n’est pas autorisé à utiliser le module courtier.' };
    return { ok: true, client };
  };

  r.get('/status', async (req) => {
    const g = gate(req.user!.email);
    if (!g.ok) return { connected: false, enabled: c.enabled, environment: client?.environment ?? null, reason: g.reason, canSubmit: false };
    try {
      const acc = await g.client.account();
      return { connected: true, enabled: true, environment: g.client.environment, account: { id: acc.id, status: acc.status, currency: acc.currency, cash: acc.cash, buying_power: acc.buying_power, multiplier: acc.multiplier }, canSubmit: acc.status === 'ACTIVE', leverage: 'désactivé (ordres limités à la trésorerie disponible)' };
    } catch (e) {
      return { connected: false, enabled: true, environment: g.client.environment, reason: `Connexion impossible : ${(e as Error).message}`, canSubmit: false };
    }
  });

  r.get('/positions', async (req, reply) => {
    const g = gate(req.user!.email);
    if (!g.ok) return reply.code(503).send({ error: g.reason });
    return { positions: await g.client.positions() };
  });

  r.post('/orders', { config: { rateLimit: { max: 10, timeWindow: '1 minute' } } }, async (req, reply) => {
    const g = gate(req.user!.email);
    if (!g.ok) return reply.code(503).send({ error: g.reason });
    const b = z
      .object({
        symbol: z.string().regex(/^[A-Z.]{1,10}$/),
        qty: z.string().regex(/^\d+(\.\d+)?$/),
        side: z.enum(['buy', 'sell']),
        type: z.enum(['market', 'limit']),
        limitPrice: z.string().regex(/^\d+(\.\d+)?$/).optional(),
        timeInForce: z.enum(['day', 'gtc']).default('day'),
        clientOrderId: z.string().min(8).max(128),
        confirmed: z.literal(true), // confirmation explicite côté interface (récapitulatif affiché)
        environmentAck: z.enum(['paper', 'live']),
      })
      .parse(req.body);
    if (b.environmentAck !== g.client.environment) return reply.code(409).send({ error: 'Confirmation d’environnement incohérente' });
    const ins = await ctx.db.query(
      `INSERT INTO broker_orders (user_id, broker, environment, client_order_id, request, status) VALUES ($1,'alpaca',$2,$3,$4,'submitting') ON CONFLICT (client_order_id) DO NOTHING RETURNING id`,
      [req.user!.id, g.client.environment, b.clientOrderId, b],
    );
    if (!ins.rowCount) {
      const ex = (await ctx.db.query('SELECT * FROM broker_orders WHERE client_order_id = $1 AND user_id = $2', [b.clientOrderId, req.user!.id])).rows[0];
      return { duplicate: true, order: ex ?? null };
    }
    await audit(ctx.db, req.user!.id, 'broker_submit', { clientOrderId: b.clientOrderId, env: g.client.environment, symbol: b.symbol, side: b.side, qty: b.qty }, req.ip);
    const res = await safeSubmit(g.client, { symbol: b.symbol, qty: b.qty, side: b.side, type: b.type, limit_price: b.limitPrice, time_in_force: b.timeInForce, client_order_id: b.clientOrderId });
    const status = res.order?.status ?? res.outcome;
    await ctx.db.query('UPDATE broker_orders SET status = $2, broker_order_id = $3, last_error = $4, updated_at = now() WHERE client_order_id = $1', [b.clientOrderId, status, res.order?.id ?? null, (res as any).error ?? null]);
    return { outcome: res.outcome, order: res.order, error: (res as any).error ?? null };
  });

  r.post('/reconcile', async (req, reply) => {
    const g = gate(req.user!.email);
    if (!g.ok) return reply.code(503).send({ error: g.reason });
    const local = (await ctx.db.query(`SELECT * FROM broker_orders WHERE user_id = $1 AND status NOT IN ('filled','canceled','expired','rejected','not_received')`, [req.user!.id])).rows;
    const out = [];
    for (const o of local) {
      try {
        const remote = await g.client.byClientId(o.client_order_id);
        const st = remote?.status ?? 'not_received';
        await ctx.db.query('UPDATE broker_orders SET status = $2, broker_order_id = $3, updated_at = now() WHERE id = $1', [o.id, st, remote?.id ?? null]);
        out.push({ clientOrderId: o.client_order_id, status: st });
      } catch (e) {
        out.push({ clientOrderId: o.client_order_id, error: e instanceof BrokerError ? e.message : 'erreur' });
      }
    }
    return { reconciled: out };
  });
}
