import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import { randomUUID } from 'node:crypto';
import type { Ctx } from '../app';
import { bearer, resolveUser } from '../auth';
import type { StreamEnvelope } from '../../shared/types';

/**
 * Flux SSE : GET /api/stream?ids=a,b&after=<seq>&throttle=<ms>
 *  - après connexion : soit rejeu des événements manqués (after fourni et encore en tampon),
 *    soit un « snapshot » complet (cotations + fournisseurs) ;
 *  - événements quote / candle / provider / resync, plus alert / order propres à l'utilisateur ;
 *  - coalescence par instrument (throttle) pour limiter le trafic et le rendu sur mobile ;
 *  - heartbeat toutes les 15 s.
 */
export async function streamRoutes(r: FastifyInstance, ctx: Ctx) {
  r.get('/stream', async (req, reply) => {
    const user = await resolveUser(ctx.db, bearer(req));
    if (!user) return reply.code(401).send({ error: 'Authentification requise' });
    const q = z
      .object({ ids: z.string().max(4000).default(''), after: z.coerce.number().int().optional(), throttle: z.coerce.number().int().min(0).max(10_000).default(250) })
      .parse(req.query);
    const lastEventId = Number(req.headers['last-event-id']);
    const after = q.after ?? (isFinite(lastEventId) ? lastEventId : undefined);
    const ids = [...new Set(q.ids.split(',').filter((id) => ctx.catalog.get(id)))].slice(0, 100);
    const idSet = new Set(ids);
    const consumer = `sse:${randomUUID()}`;

    reply.hijack();
    const res = reply.raw;
    res.writeHead(200, {
      'Content-Type': 'text/event-stream; charset=utf-8',
      'Cache-Control': 'no-cache, no-transform',
      Connection: 'keep-alive',
      'X-Accel-Buffering': 'no',
      'Access-Control-Allow-Origin': (req.headers.origin as string) ?? '*',
    });
    const write = (e: StreamEnvelope) => res.write(`id: ${e.seq}\nevent: ${e.type}\ndata: ${JSON.stringify(e.data)}\n\n`);
    res.write('retry: 3000\n\n');

    const relevant = (e: StreamEnvelope & { instrumentId?: string }) => {
      if (e.type === 'alert' || e.type === 'order') return (e.data as any)?.userId === user.id;
      if (e.type === 'provider') return true;
      if (e.type === 'resync') return ((e.data as any).instrumentIds as string[]).some((i) => idSet.has(i));
      return e.instrumentId ? idSet.has(e.instrumentId) : false;
    };

    ctx.hub.acquire(consumer, ids);
    const missed = after != null ? ctx.hub.since(after) : null;
    if (missed) {
      for (const e of missed) if (relevant(e)) write(e);
    } else {
      write({
        seq: ctx.hub.currentSeq(),
        type: 'snapshot',
        data: { quotes: ids.map((id) => ctx.hub.view(id)), providers: ctx.hub.providerInfos(), reason: after != null ? 'Événements manquants hors tampon : instantané complet' : 'Connexion' },
      });
    }

    const pending = new Map<string, StreamEnvelope>();
    let flushTimer: NodeJS.Timeout | null = null;
    const flush = () => {
      flushTimer = null;
      for (const e of pending.values()) write(e);
      pending.clear();
    };
    const onEvent = (e: StreamEnvelope & { instrumentId?: string }) => {
      if (!relevant(e)) return;
      if (q.throttle > 0 && (e.type === 'quote' || e.type === 'candle') && e.instrumentId) {
        pending.set(`${e.type}:${e.instrumentId}`, e);
        if (!flushTimer) flushTimer = setTimeout(flush, q.throttle);
      } else write(e);
    };
    ctx.hub.on('event', onEvent);
    const hb = setInterval(() => res.write(`event: heartbeat\ndata: {"t":"${new Date().toISOString()}","seq":${ctx.hub.currentSeq()}}\n\n`), 15_000);
    const close = () => {
      clearInterval(hb);
      if (flushTimer) clearTimeout(flushTimer);
      ctx.hub.off('event', onEvent);
      ctx.hub.release(consumer);
    };
    req.raw.on('close', close);
  });
}
