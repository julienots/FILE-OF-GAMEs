import type { FastifyInstance } from 'fastify';
import { z } from 'zod';
import type { Ctx } from '../app';
import { audit, bearer, createSession, hashPassword, hashToken, resolveUser, verifyPassword } from '../auth';

const Creds = z.object({ email: z.string().trim().toLowerCase().email().max(200), password: z.string().min(8).max(200) });

export async function authRoutes(r: FastifyInstance, ctx: Ctx) {
  const strict = { config: { rateLimit: { max: ctx.cfg.authRateLimitPerMin, timeWindow: '1 minute' } } };

  r.post('/register', strict, async (req, reply) => {
    const { email, password } = Creds.parse(req.body);
    const exists = await ctx.db.query('SELECT 1 FROM users WHERE email = $1', [email]);
    if (exists.rowCount) return reply.code(409).send({ error: 'Un compte existe déjà avec cet e-mail' });
    const u = await ctx.db.query('INSERT INTO users (email, password_hash) VALUES ($1, $2) RETURNING id, email', [email, await hashPassword(password)]);
    const user = u.rows[0];
    await ctx.sim.ensureMainAccount(user.id);
    await audit(ctx.db, user.id, 'register', {}, req.ip);
    return { token: await createSession(ctx.db, user.id, ctx.cfg.sessionTtlHours), user };
  });

  r.post('/login', strict, async (req, reply) => {
    const { email, password } = Creds.parse(req.body);
    const u = await ctx.db.query('SELECT id, email, password_hash FROM users WHERE email = $1', [email]);
    const row = u.rows[0];
    if (!row || !(await verifyPassword(password, row.password_hash))) {
      await audit(ctx.db, row?.id ?? null, 'login_failed', { email }, req.ip);
      return reply.code(401).send({ error: 'E-mail ou mot de passe incorrect' });
    }
    await audit(ctx.db, row.id, 'login', {}, req.ip);
    return { token: await createSession(ctx.db, row.id, ctx.cfg.sessionTtlHours), user: { id: row.id, email: row.email } };
  });

  r.post('/logout', async (req) => {
    const t = bearer(req);
    if (t) await ctx.db.query('DELETE FROM sessions WHERE token_hash = $1', [hashToken(t)]);
    return { ok: true };
  });

  r.get('/me', async (req, reply) => {
    const u = await resolveUser(ctx.db, bearer(req));
    if (!u) return reply.code(401).send({ error: 'Authentification requise' });
    return { user: u };
  });
}
