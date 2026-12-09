import type { FastifyInstance, preHandlerHookHandler } from 'fastify';
import { z } from 'zod';
import type { Ctx } from '../app';
import { audit } from '../auth';

const AlertBody = z
  .object({
    instrumentId: z.string().max(120),
    kind: z.enum(['price_above', 'price_below', 'cross_up', 'cross_down', 'pct_change', 'volume_above']),
    threshold: z.number().finite().positive(),
    windowSec: z.number().int().min(10).max(7 * 86400).optional().nullable(),
    recurring: z.boolean().default(false),
    cooldownSec: z.number().int().min(0).max(86400).default(300),
    note: z.string().max(300).optional().nullable(),
  })
  .refine((a) => a.kind !== 'pct_change' || a.windowSec != null, { message: 'Fenêtre requise pour une variation en %', path: ['windowSec'] });

export async function alertRoutes(r: FastifyInstance, ctx: Ctx, auth: preHandlerHookHandler) {
  r.addHook('preHandler', auth);
  const db = ctx.db;

  const feedState = (instrumentId: string) => {
    const v = ctx.hub.view(instrumentId);
    return v ? { status: v.status, freshness: v.freshness, session: v.session, quoteTime: v.quoteTime } : null;
  };

  r.get('/', async (req) => {
    const rows = (await db.query('SELECT * FROM alerts WHERE user_id = $1 ORDER BY created_at DESC', [req.user!.id])).rows;
    return {
      alerts: rows.map((a) => ({ ...a, instrument: ctx.catalog.get(a.instrument_id), feed: feedState(a.instrument_id) })),
      push: { available: ctx.notifier.enabled, publicKey: ctx.notifier.publicKey() },
    };
  });

  r.post('/', async (req, reply) => {
    const a = AlertBody.parse(req.body);
    const inst = ctx.catalog.get(a.instrumentId);
    if (!inst) return reply.code(404).send({ error: 'Instrument inconnu' });
    if (a.kind === 'volume_above' && inst.provider !== 'coinbase') return reply.code(400).send({ error: 'Le flux de cet instrument ne fournit pas de volume en continu : alerte de volume indisponible' });
    const n = await db.query('SELECT count(*)::int AS n FROM alerts WHERE user_id = $1 AND active', [req.user!.id]);
    if (n.rows[0].n >= 200) return reply.code(429).send({ error: 'Limite de 200 alertes actives atteinte' });
    const row = await db.query(
      `INSERT INTO alerts (user_id, instrument_id, kind, threshold, window_sec, recurring, cooldown_sec, note) VALUES ($1,$2,$3,$4,$5,$6,$7,$8) RETURNING *`,
      [req.user!.id, a.instrumentId, a.kind, a.threshold, a.windowSec ?? null, a.recurring, a.cooldownSec, a.note ?? null],
    );
    await ctx.alerts.reload(row.rows[0].id);
    await audit(db, req.user!.id, 'alert_create', { id: row.rows[0].id, kind: a.kind, instrumentId: a.instrumentId }, req.ip);
    return { alert: { ...row.rows[0], instrument: inst, feed: feedState(a.instrumentId) } };
  });

  r.patch('/:id', async (req, reply) => {
    const { id } = z.object({ id: z.string().uuid() }).parse(req.params);
    const b = z.object({ active: z.boolean().optional(), threshold: z.number().finite().positive().optional(), cooldownSec: z.number().int().min(0).max(86400).optional(), recurring: z.boolean().optional() }).parse(req.body);
    const u = await db.query(
      `UPDATE alerts SET active = coalesce($3, active), threshold = coalesce($4, threshold), cooldown_sec = coalesce($5, cooldown_sec), recurring = coalesce($6, recurring) WHERE id = $1 AND user_id = $2 RETURNING *`,
      [id, req.user!.id, b.active ?? null, b.threshold ?? null, b.cooldownSec ?? null, b.recurring ?? null],
    );
    if (!u.rowCount) return reply.code(404).send({ error: 'Alerte introuvable' });
    await ctx.alerts.reload(id);
    return { alert: u.rows[0] };
  });

  r.delete('/:id', async (req, reply) => {
    const { id } = z.object({ id: z.string().uuid() }).parse(req.params);
    const u = await db.query('DELETE FROM alerts WHERE id = $1 AND user_id = $2', [id, req.user!.id]);
    if (!u.rowCount) return reply.code(404).send({ error: 'Alerte introuvable' });
    await ctx.alerts.reload(id);
    await audit(db, req.user!.id, 'alert_delete', { id }, req.ip);
    return { ok: true };
  });

  r.get('/history', async (req) => {
    const rows = (
      await db.query(
        `SELECT t.*, a.instrument_id, a.kind FROM alert_triggers t JOIN alerts a ON a.id = t.alert_id WHERE t.user_id = $1 ORDER BY t.detected_at DESC LIMIT 200`,
        [req.user!.id],
      )
    ).rows;
    return { triggers: rows };
  });

  r.post('/push/subscribe', async (req) => {
    const s = z.object({ endpoint: z.string().url().max(1000), keys: z.object({ p256dh: z.string().max(200), auth: z.string().max(100) }) }).parse(req.body);
    await db.query(`INSERT INTO push_subscriptions (user_id, endpoint, keys) VALUES ($1,$2,$3) ON CONFLICT (endpoint) DO UPDATE SET user_id = $1, keys = $3`, [req.user!.id, s.endpoint, s.keys]);
    return { ok: true };
  });
}
