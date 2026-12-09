import Fastify, { type FastifyInstance } from 'fastify';
import rateLimit from '@fastify/rate-limit';
import cors from '@fastify/cors';
import fstatic from '@fastify/static';
import { existsSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { ZodError } from 'zod';
import type { Config } from './config';
import type { Db } from './db/pool';
import type { Catalog } from './catalog';
import type { MarketHub } from './hub';
import { requireAuth } from './auth';
import { authRoutes } from './routes/auth';
import { marketRoutes } from './routes/market';
import { streamRoutes } from './routes/stream';
import { userRoutes } from './routes/user';
import { alertRoutes } from './routes/alerts';
import { simRoutes } from './routes/sim';
import { journalRoutes } from './routes/journal';
import { replayRoutes } from './routes/replay';
import { backtestRoutes } from './routes/backtest';
import { brokerRoutes } from './routes/broker';
import { assistantRoutes } from './routes/assistant';
import { devRoutes } from './routes/dev';
import type { AlertEngine } from './alerts-engine';
import type { SimService } from './sim-service';
import type { Notifier } from './notifier';

export interface Ctx {
  cfg: Config;
  db: Db;
  catalog: Catalog;
  hub: MarketHub;
  alerts: AlertEngine;
  sim: SimService;
  notifier: Notifier;
}

export async function buildApp(ctx: Ctx, opts: { logger?: boolean } = {}): Promise<FastifyInstance> {
  const app = Fastify({ logger: opts.logger ?? false, trustProxy: true, bodyLimit: 2 * 1024 * 1024 });

  await app.register(cors, {
    origin: (origin, cb) => {
      // Même origine, applis Capacitor et origines listées dans CORS_ORIGINS.
      if (!origin || ctx.cfg.corsOrigins.includes(origin) || /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin)) cb(null, true);
      else cb(null, false);
    },
    methods: ['GET', 'HEAD', 'POST', 'PUT', 'PATCH', 'DELETE'],
    allowedHeaders: ['Authorization', 'Content-Type', 'Last-Event-ID'],
    maxAge: 600,
  });
  await app.register(rateLimit, { global: true, max: 600, timeWindow: '1 minute' });

  app.setErrorHandler((err: any, _req, reply) => {
    if (err instanceof ZodError) return reply.code(400).send({ error: 'Entrée invalide', details: err.issues.map((i) => `${i.path.join('.')}: ${i.message}`) });
    if (err.statusCode === 429) return reply.code(429).send({ error: 'Trop de requêtes, réessayez dans un instant' });
    if (err.provider) return reply.code(502).send({ error: err.message, provider: err.provider });
    if (err.statusCode && err.statusCode < 500) return reply.code(err.statusCode).send({ error: err.message });
    app.log.error(err);
    return reply.code(500).send({ error: 'Erreur interne' });
  });

  const auth = requireAuth(ctx.db);
  app.get('/api/health', async () => ({ ok: true, time: new Date().toISOString(), providers: ctx.hub.providerInfos().map((p) => ({ id: p.id, connected: p.connected })) }));

  await app.register(async (r) => authRoutes(r, ctx), { prefix: '/api/auth' });
  await app.register(async (r) => marketRoutes(r, ctx, auth), { prefix: '/api/market' });
  await app.register(async (r) => streamRoutes(r, ctx), { prefix: '/api' });
  await app.register(async (r) => userRoutes(r, ctx, auth), { prefix: '/api' });
  await app.register(async (r) => alertRoutes(r, ctx, auth), { prefix: '/api/alerts' });
  await app.register(async (r) => simRoutes(r, ctx, auth), { prefix: '/api/sim' });
  await app.register(async (r) => journalRoutes(r, ctx, auth), { prefix: '/api/journal' });
  await app.register(async (r) => replayRoutes(r, ctx, auth), { prefix: '/api/replay' });
  await app.register(async (r) => backtestRoutes(r, ctx, auth), { prefix: '/api/backtest' });
  await app.register(async (r) => brokerRoutes(r, ctx, auth), { prefix: '/api/broker' });
  await app.register(async (r) => assistantRoutes(r, ctx, auth), { prefix: '/api/assistant' });
  if (ctx.cfg.enableDevTools) await app.register(async (r) => devRoutes(r, ctx, auth), { prefix: '/api/dev' });

  // Interface web compilée (PWA), servie par le même serveur.
  const dist = join(dirname(fileURLToPath(import.meta.url)), '..', 'dist');
  if (existsSync(dist)) {
    await app.register(fstatic, {
      root: dist,
      // wildcard : un nouveau build est servi sans redémarrage ; index.html jamais mis en cache.
      wildcard: true,
      setHeaders: (res: any, path: string) => {
        if (/[\\/]assets[\\/]/.test(path)) res.header('Cache-Control', 'public, max-age=31536000, immutable');
        else res.header('Cache-Control', 'no-cache');
      },
    });
    app.setNotFoundHandler((req, reply) => {
      if (req.url.startsWith('/api/')) return reply.code(404).send({ error: 'Route inconnue' });
      return reply.header('Cache-Control', 'no-cache').sendFile('index.html');
    });
  }
  return app;
}
