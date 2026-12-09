import pg from 'pg';
import type { FastifyInstance } from 'fastify';
import { loadConfig } from '../../server/config';
import { createRuntime } from '../../server/runtime';
import { buildApp } from '../../server/app';
import { DemoProvider } from '../../server/providers/demo';
import { createPool } from '../../server/db/pool';

export const TEST_DB = process.env.TEST_DATABASE_URL ?? 'postgres://postgres@127.0.0.1:5432/orbite_test';

export async function resetDb() {
  if (TEST_DB.startsWith('pglite:')) {
    const db = createPool(TEST_DB);
    await db.query('DROP SCHEMA public CASCADE; CREATE SCHEMA public;');
    await db.end();
    return;
  }
  const c = new pg.Client({ connectionString: TEST_DB });
  await c.connect();
  await c.query('DROP SCHEMA public CASCADE; CREATE SCHEMA public;');
  await c.end();
}

export async function bootTest() {
  const demo = new DemoProvider({ autoTick: false });
  const cfg = { ...loadConfig({ DATABASE_URL: TEST_DB, ENABLE_DEV_TOOLS: 'true', AUTH_RATE_LIMIT_PER_MIN: process.env.AUTH_RATE_LIMIT_PER_MIN ?? '1000' } as any) };
  const rt = await createRuntime(cfg, { providers: [demo], skipCatalogSync: true });
  await rt.catalog.upsert(demo.catalogSync());
  const app = await buildApp(rt);
  return { rt, app, demo };
}

export async function register(app: FastifyInstance, email: string) {
  const r = await app.inject({ method: 'POST', url: '/api/auth/register', payload: { email, password: 'motdepasse-test' } });
  if (r.statusCode !== 200) throw new Error(r.body);
  const token = r.json().token as string;
  const call = (method: string, url: string, payload?: unknown) =>
    app.inject({ method: method as any, url, payload: payload as any, headers: { authorization: `Bearer ${token}` } });
  return { token, call };
}

export const ALPHA = 'simulation:SIM-ALPHA';
