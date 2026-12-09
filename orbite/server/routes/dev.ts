import type { FastifyInstance, preHandlerHookHandler } from 'fastify';
import { z } from 'zod';
import type { Ctx } from '../app';
import type { DemoProvider } from '../providers/demo';

/** Outils de vérification (ENABLE_DEV_TOOLS=true uniquement) : coupure provoquée, scénarios contrôlés. */
export async function devRoutes(r: FastifyInstance, ctx: Ctx, auth: preHandlerHookHandler) {
  r.addHook('preHandler', auth);
  r.post('/outage', async (req, reply) => {
    const { provider } = z.object({ provider: z.string() }).parse(req.body);
    const p = ctx.hub.provider(provider);
    if (!p?.forceDisconnect) return reply.code(404).send({ error: 'Fournisseur inconnu' });
    p.forceDisconnect();
    return { ok: true, at: new Date().toISOString() };
  });
  r.post('/sim-quote', async (req, reply) => {
    const b = z.object({ instrumentId: z.string(), price: z.number().positive(), eventId: z.string().optional() }).parse(req.body);
    const p = ctx.hub.provider('simulation') as DemoProvider | null;
    if (!p || !ctx.catalog.get(b.instrumentId)?.id.startsWith('simulation:')) return reply.code(400).send({ error: 'Instrument de simulation requis' });
    p.subscribe([ctx.catalog.get(b.instrumentId)!]);
    p.push(b.instrumentId, b.price, b.eventId);
    return { ok: true };
  });
  r.get('/stats', async () => ({ alerts: { inserted: ctx.alerts.triggersInserted, duplicatesBlocked: ctx.alerts.duplicatesBlocked }, upstream: ctx.hub.upstreamCount(), seq: ctx.hub.currentSeq() }));
}
