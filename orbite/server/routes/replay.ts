import type { FastifyInstance, preHandlerHookHandler } from 'fastify';
import { z } from 'zod';
import type { Ctx } from '../app';
import { tx } from '../db/pool';
import type { Timeframe, Candle } from '../../shared/types';
import { evaluateOnBar } from '../../shared/sim';
import { evaluateAlert, initialAlertState, type AlertDef } from '../../shared/alerts';
import { OrderBody } from './sim';

/**
 * Replay historique. Le jeu de bougies est figé à la création (replay_candles). Le serveur ne
 * renvoie JAMAIS une bougie d'index > curseur ; les ordres soumis au curseur i ne sont évalués
 * qu'à partir de la bougie i+1 ; les alertes du replay sont évaluées sur la clôture de chaque
 * bougie révélée. Le portefeuille du replay est un compte distinct (kind = 'replay').
 */
export async function replayRoutes(r: FastifyInstance, ctx: Ctx, auth: preHandlerHookHandler) {
  r.addHook('preHandler', auth);
  const db = ctx.db;

  const own = async (userId: string, id: string) => {
    const s = (await db.query('SELECT * FROM replay_sessions WHERE id = $1 AND user_id = $2', [id, userId])).rows[0];
    if (!s) throw Object.assign(new Error('Session de replay introuvable'), { statusCode: 404 });
    return s;
  };
  const visible = async (s: any): Promise<Candle[]> =>
    (await db.query('SELECT t, o, h, l, c, v FROM replay_candles WHERE session_id = $1 AND idx <= $2 ORDER BY idx', [s.id, s.cursor_index])).rows.map((k) => ({ t: k.t, o: Number(k.o), h: Number(k.h), l: Number(k.l), c: Number(k.c), v: k.v == null ? null : Number(k.v) }));

  const state = async (userId: string, s: any) => {
    const acc = (await db.query(`SELECT id FROM sim_accounts WHERE replay_session_id = $1`, [s.id])).rows[0];
    const orders = (await db.query('SELECT * FROM sim_orders WHERE account_id = $1 ORDER BY created_at DESC', [acc.id])).rows;
    return {
      session: { id: s.id, instrumentId: s.instrument_id, timeframe: s.timeframe, cursor: s.cursor_index, total: s.candle_count, ended: s.cursor_index >= s.candle_count - 1, alerts: s.alerts, source: s.source },
      instrument: ctx.catalog.get(s.instrument_id),
      candles: await visible(s),
      portfolio: await ctx.sim.portfolio(userId, acc.id),
      orders,
    };
  };

  r.get('/', async (req) => ({ sessions: (await db.query('SELECT id, instrument_id, timeframe, cursor_index, candle_count, created_at FROM replay_sessions WHERE user_id = $1 ORDER BY created_at DESC LIMIT 50', [req.user!.id])).rows }));

  r.post('/', async (req, reply) => {
    const b = z
      .object({
        instrumentId: z.string().max(120),
        timeframe: z.enum(['1m', '5m', '15m', '1h', '4h', '1d']),
        bars: z.number().int().min(60).max(1000).default(300),
        warmup: z.number().int().min(10).max(500).default(50),
        cash: z.string().regex(/^\d+(\.\d+)?$/).default('10000'),
      })
      .parse(req.body);
    const inst = ctx.catalog.get(b.instrumentId);
    if (!inst) return reply.code(404).send({ error: 'Instrument inconnu' });
    const p = ctx.hub.provider(inst.provider)!;
    const series = await p.candles(inst, b.timeframe as Timeframe, b.bars);
    if (series.candles.length < b.warmup + 10) return reply.code(422).send({ error: `Historique insuffisant (${series.candles.length} bougies)` });
    const id = await tx(db, async (c) => {
      const s = await c.query(`INSERT INTO replay_sessions (user_id, instrument_id, timeframe, cursor_index, candle_count, source) VALUES ($1,$2,$3,$4,$5,$6) RETURNING id`, [
        req.user!.id, inst.id, b.timeframe, b.warmup - 1, series.candles.length, { provider: series.provider, status: series.status, adjusted: series.adjusted, note: series.note ?? null, loadedAt: new Date().toISOString() },
      ]);
      const sid = s.rows[0].id;
      const k = series.candles;
      for (let i = 0; i < k.length; i += 200) {
        const chunk = k.slice(i, i + 200);
        const vals: unknown[] = [];
        const ph = chunk.map((x, j) => {
          vals.push(sid, i + j, x.t, x.o, x.h, x.l, x.c, x.v);
          const o = j * 8;
          return `($${o + 1},$${o + 2},$${o + 3},$${o + 4},$${o + 5},$${o + 6},$${o + 7},$${o + 8})`;
        });
        await c.query(`INSERT INTO replay_candles (session_id, idx, t, o, h, l, c, v) VALUES ${ph.join(',')}`, vals);
      }
      await ctx.sim.createReplayAccount(c, req.user!.id, sid, inst.currency, b.cash);
      return sid;
    });
    return state(req.user!.id, await own(req.user!.id, id));
  });

  r.get('/:id', async (req) => {
    const { id } = z.object({ id: z.string().uuid() }).parse(req.params);
    return state(req.user!.id, await own(req.user!.id, id));
  });

  r.delete('/:id', async (req) => {
    const { id } = z.object({ id: z.string().uuid() }).parse(req.params);
    await own(req.user!.id, id);
    await db.query('DELETE FROM sim_accounts WHERE replay_session_id = $1', [id]);
    await db.query('DELETE FROM replay_sessions WHERE id = $1', [id]);
    return { ok: true };
  });

  r.post('/:id/alerts', async (req) => {
    const { id } = z.object({ id: z.string().uuid() }).parse(req.params);
    const a = z.object({ kind: z.enum(['price_above', 'price_below', 'cross_up', 'cross_down']), threshold: z.number().positive() }).parse(req.body);
    const s = await own(req.user!.id, id);
    const alerts = [...s.alerts, { id: `ra-${Date.now()}`, ...a, recurring: false, cooldownSec: 0, active: true, fired: null }];
    await db.query('UPDATE replay_sessions SET alerts = $2 WHERE id = $1', [id, JSON.stringify(alerts)]);
    return state(req.user!.id, { ...s, alerts });
  });

  r.post('/:id/orders', async (req) => {
    const { id } = z.object({ id: z.string().uuid() }).parse(req.params);
    const b = OrderBody.omit({ accountId: true, instrumentId: true }).parse(req.body);
    const s = await own(req.user!.id, id);
    if (s.cursor_index >= s.candle_count - 1) throw Object.assign(new Error('Replay terminé'), { statusCode: 409 });
    const acc = (await db.query('SELECT id FROM sim_accounts WHERE replay_session_id = $1', [id])).rows[0];
    // Estimation au dernier cours CONNU (clôture du curseur) pour les ordres au marché.
    const last = (await db.query('SELECT c FROM replay_candles WHERE session_id = $1 AND idx = $2', [id, s.cursor_index])).rows[0].c;
    const res = await ctx.sim.place(req.user!.id, { ...b, accountId: acc.id, instrumentId: s.instrument_id }, { replay: true, estPrice: String(last) });
    await db.query('UPDATE sim_orders SET replay_idx = $2 WHERE id = $1 AND replay_idx IS NULL', [res.order.id, s.cursor_index]);
    return state(req.user!.id, s);
  });

  r.delete('/:id/orders/:orderId', async (req) => {
    const { id, orderId } = z.object({ id: z.string().uuid(), orderId: z.string().uuid() }).parse(req.params);
    const s = await own(req.user!.id, id);
    await ctx.sim.cancel(req.user!.id, orderId);
    return state(req.user!.id, s);
  });

  r.post('/:id/step', async (req) => {
    const { id } = z.object({ id: z.string().uuid() }).parse(req.params);
    const { n } = z.object({ n: z.number().int().min(1).max(100).default(1) }).parse(req.body ?? {});
    const s = await own(req.user!.id, id);
    const acc = (await db.query('SELECT id FROM sim_accounts WHERE replay_session_id = $1', [id])).rows[0];
    const fired: { alertId: string; idx: number; message: string }[] = [];
    let cursor = s.cursor_index;
    let alerts = s.alerts as any[];
    for (let k = 0; k < n && cursor < s.candle_count - 1; k++) {
      cursor++;
      const bk = (await db.query('SELECT t, o, h, l, c, v FROM replay_candles WHERE session_id = $1 AND idx = $2', [id, cursor])).rows[0];
      const bar: Candle = { t: bk.t, o: Number(bk.o), h: Number(bk.h), l: Number(bk.l), c: Number(bk.c), v: bk.v == null ? null : Number(bk.v) };
      // Ordres soumis AVANT cette bougie uniquement.
      const open = (await db.query(`SELECT * FROM sim_orders WHERE account_id = $1 AND status IN ('pending','partially_filled') AND replay_idx < $2`, [acc.id, cursor])).rows;
      for (const o of open) {
        const so = { id: o.id, side: o.side, type: o.type, qty: o.qty, filledQty: o.filled_qty, limitPrice: o.limit_price, stopPrice: o.stop_price, status: o.status, triggered: o.triggered, expiresAt: null, createdAt: 0 };
        const res = evaluateOnBar(so, bar, ctx.sim.model);
        if (res.fills.length || res.status !== so.status || res.triggered !== so.triggered)
          await ctx.sim.applyResult({ order: so, accountId: acc.id, userId: req.user!.id, instrumentId: s.instrument_id }, res, new Date(bar.t * 1000).toISOString(), 'REPLAY');
      }
      alerts = alerts.map((a) => {
        if (!a.active) return a;
        const def: AlertDef = { id: a.id, kind: a.kind, threshold: a.threshold, recurring: false, cooldownSec: 0, active: true };
        const st = a.state ?? initialAlertState();
        const ev = evaluateAlert(def, st, { price: bar.c, volume: bar.v, timeMs: bar.t * 1000, eventKey: `bar:${cursor}` });
        if (ev.fire) fired.push({ alertId: a.id, idx: cursor, message: `${ev.reason} (clôture de la bougie ${new Date(bar.t * 1000).toISOString()})` });
        return { ...a, state: ev.state, active: !ev.fire, fired: ev.fire ? { idx: cursor, message: ev.reason } : a.fired };
      });
    }
    await db.query('UPDATE replay_sessions SET cursor_index = $2, alerts = $3 WHERE id = $1', [id, cursor, JSON.stringify(alerts)]);
    return { ...(await state(req.user!.id, { ...s, cursor_index: cursor, alerts })), fired };
  });
}
