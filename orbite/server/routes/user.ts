import type { FastifyInstance, preHandlerHookHandler } from 'fastify';
import { z } from 'zod';
import type { Ctx } from '../app';

const Uuid = z.string().uuid();

export async function userRoutes(r: FastifyInstance, ctx: Ctx, auth: preHandlerHookHandler) {
  r.addHook('preHandler', auth);
  const db = ctx.db;

  /** Vérifie que la watchlist appartient à l'utilisateur (sinon 404, sans révéler son existence). */
  const ownWatchlist = async (userId: string, id: string) => (await db.query('SELECT id FROM watchlists WHERE id = $1 AND user_id = $2', [id, userId])).rowCount === 1;

  r.get('/watchlists', async (req) => {
    const uid = req.user!.id;
    let lists = (await db.query('SELECT id, name, position FROM watchlists WHERE user_id = $1 ORDER BY position, created_at', [uid])).rows;
    if (!lists.length) {
      const w = await db.query(`INSERT INTO watchlists (user_id, name) VALUES ($1, 'Ma liste') RETURNING id, name, position`, [uid]);
      lists = w.rows;
      // Liste de départ : uniquement des instruments du catalogue vérifié (réels + un actif SIMULATION étiqueté).
      const seed = ['coinbase:BTC-USD', 'coinbase:ETH-USD', 'twelvedata:AAPL:XNGS', 'twelvedata:EUR/USD', 'yahoo:GC=F', 'yahoo:CL=F', 'yahoo:^FCHI', 'simulation:SIM-ALPHA'].filter((id) => ctx.catalog.get(id));
      for (const [k, id] of seed.entries())
        await db.query('INSERT INTO watchlist_items (watchlist_id, instrument_id, position) VALUES ($1,$2,$3) ON CONFLICT DO NOTHING', [w.rows[0].id, id, k]);
    }
    const items = (
      await db.query(
        `SELECT wi.watchlist_id, wi.instrument_id, wi.position, wi.favorite FROM watchlist_items wi JOIN watchlists w ON w.id = wi.watchlist_id WHERE w.user_id = $1 ORDER BY wi.position, wi.added_at`,
        [uid],
      )
    ).rows;
    return {
      watchlists: lists.map((l) => ({
        ...l,
        items: items.filter((i) => i.watchlist_id === l.id).map((i) => ({ instrumentId: i.instrument_id, favorite: i.favorite, position: i.position, instrument: ctx.catalog.get(i.instrument_id) })),
      })),
    };
  });

  r.post('/watchlists', async (req) => {
    const { name } = z.object({ name: z.string().trim().min(1).max(60) }).parse(req.body);
    const w = await db.query('INSERT INTO watchlists (user_id, name, position) VALUES ($1, $2, (SELECT coalesce(max(position),0)+1 FROM watchlists WHERE user_id=$1)) RETURNING id, name, position', [req.user!.id, name]);
    return { watchlist: { ...w.rows[0], items: [] } };
  });

  r.patch('/watchlists/:id', async (req, reply) => {
    const { id } = z.object({ id: Uuid }).parse(req.params);
    const { name } = z.object({ name: z.string().trim().min(1).max(60) }).parse(req.body);
    const u = await db.query('UPDATE watchlists SET name = $3 WHERE id = $1 AND user_id = $2', [id, req.user!.id, name]);
    if (!u.rowCount) return reply.code(404).send({ error: 'Liste introuvable' });
    return { ok: true };
  });

  r.delete('/watchlists/:id', async (req, reply) => {
    const { id } = z.object({ id: Uuid }).parse(req.params);
    const u = await db.query('DELETE FROM watchlists WHERE id = $1 AND user_id = $2', [id, req.user!.id]);
    if (!u.rowCount) return reply.code(404).send({ error: 'Liste introuvable' });
    return { ok: true };
  });

  r.post('/watchlists/:id/items', async (req, reply) => {
    const { id } = z.object({ id: Uuid }).parse(req.params);
    const { instrumentId, favorite } = z.object({ instrumentId: z.string().max(120), favorite: z.boolean().optional() }).parse(req.body);
    if (!(await ownWatchlist(req.user!.id, id))) return reply.code(404).send({ error: 'Liste introuvable' });
    if (!ctx.catalog.get(instrumentId)) return reply.code(404).send({ error: 'Instrument inconnu' });
    await db.query(
      `INSERT INTO watchlist_items (watchlist_id, instrument_id, favorite, position) VALUES ($1, $2, $3, (SELECT coalesce(max(position),0)+1 FROM watchlist_items WHERE watchlist_id=$1))
       ON CONFLICT (watchlist_id, instrument_id) DO UPDATE SET favorite = coalesce($4, watchlist_items.favorite)`,
      [id, instrumentId, favorite ?? false, favorite ?? null],
    );
    return { ok: true };
  });

  r.delete('/watchlists/:id/items/:instrumentId', async (req, reply) => {
    const { id, instrumentId } = z.object({ id: Uuid, instrumentId: z.string().max(120) }).parse(req.params);
    if (!(await ownWatchlist(req.user!.id, id))) return reply.code(404).send({ error: 'Liste introuvable' });
    await db.query('DELETE FROM watchlist_items WHERE watchlist_id = $1 AND instrument_id = $2', [id, instrumentId]);
    return { ok: true };
  });

  r.put('/watchlists/:id/order', async (req, reply) => {
    const { id } = z.object({ id: Uuid }).parse(req.params);
    const { instrumentIds } = z.object({ instrumentIds: z.array(z.string().max(120)).max(500) }).parse(req.body);
    if (!(await ownWatchlist(req.user!.id, id))) return reply.code(404).send({ error: 'Liste introuvable' });
    for (let k = 0; k < instrumentIds.length; k++) await db.query('UPDATE watchlist_items SET position = $3 WHERE watchlist_id = $1 AND instrument_id = $2', [id, instrumentIds[k], k]);
    return { ok: true };
  });

  // Préférences et disposition des panneaux, par compte.
  r.get('/preferences', async (req) => {
    const p = await db.query('SELECT data, updated_at FROM preferences WHERE user_id = $1', [req.user!.id]);
    return { preferences: p.rows[0]?.data ?? {}, updatedAt: p.rows[0]?.updated_at ?? null };
  });

  r.put('/preferences', async (req) => {
    const data = z.record(z.string(), z.unknown()).parse(req.body);
    if (JSON.stringify(data).length > 50_000) throw Object.assign(new Error('Préférences trop volumineuses'), { statusCode: 413 });
    await db.query(`INSERT INTO preferences (user_id, data) VALUES ($1, $2) ON CONFLICT (user_id) DO UPDATE SET data = $2, updated_at = now()`, [req.user!.id, data]);
    return { ok: true };
  });

  // Dessins / annotations sur graphique.
  const Drawing = z.object({
    instrumentId: z.string().max(120),
    kind: z.enum(['hline', 'trend', 'zone', 'note']),
    data: z.object({
      price: z.number().optional(),
      price2: z.number().optional(),
      t1: z.number().optional(),
      t2: z.number().optional(),
      text: z.string().max(500).optional(),
      color: z.string().max(20).optional(),
    }),
  });

  r.get('/drawings', async (req) => {
    const { instrumentId } = z.object({ instrumentId: z.string().max(120) }).parse(req.query);
    const d = await db.query('SELECT id, kind, data, created_at FROM drawings WHERE user_id = $1 AND instrument_id = $2 ORDER BY created_at', [req.user!.id, instrumentId]);
    return { drawings: d.rows };
  });

  r.post('/drawings', async (req, reply) => {
    const d = Drawing.parse(req.body);
    if (!ctx.catalog.get(d.instrumentId)) return reply.code(404).send({ error: 'Instrument inconnu' });
    const row = await db.query('INSERT INTO drawings (user_id, instrument_id, kind, data) VALUES ($1, $2, $3, $4) RETURNING id, kind, data, created_at', [req.user!.id, d.instrumentId, d.kind, d.data]);
    return { drawing: row.rows[0] };
  });

  r.delete('/drawings/:id', async (req, reply) => {
    const { id } = z.object({ id: Uuid }).parse(req.params);
    const u = await db.query('DELETE FROM drawings WHERE id = $1 AND user_id = $2', [id, req.user!.id]);
    if (!u.rowCount) return reply.code(404).send({ error: 'Annotation introuvable' });
    return { ok: true };
  });
}
