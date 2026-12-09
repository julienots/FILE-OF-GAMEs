import '../env';
import { readdirSync, readFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import type { Db } from './pool';
import { createPool } from './pool';
import { loadConfig } from '../config';

const dir = join(dirname(fileURLToPath(import.meta.url)), 'migrations');

export async function migrate(db: Db): Promise<string[]> {
  await db.query('CREATE TABLE IF NOT EXISTS schema_migrations (name text PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now())');
  await db.query('SELECT pg_advisory_lock(424242)');
  try {
    const done = new Set((await db.query('SELECT name FROM schema_migrations')).rows.map((r) => r.name));
    const applied: string[] = [];
    for (const f of readdirSync(dir).filter((f) => f.endsWith('.sql')).sort()) {
      if (done.has(f)) continue;
      const sql = readFileSync(join(dir, f), 'utf8');
      const c = await db.connect();
      try {
        await c.query('BEGIN');
        await c.query(sql);
        await c.query('INSERT INTO schema_migrations(name) VALUES ($1)', [f]);
        await c.query('COMMIT');
        applied.push(f);
      } catch (e) {
        await c.query('ROLLBACK');
        throw new Error(`Migration ${f} échouée : ${(e as Error).message}`);
      } finally {
        c.release();
      }
    }
    return applied;
  } finally {
    await db.query('SELECT pg_advisory_unlock(424242)');
  }
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  const db = createPool(loadConfig().databaseUrl);
  migrate(db)
    .then((a) => console.log(a.length ? `Migrations appliquées : ${a.join(', ')}` : 'Base à jour'))
    .catch((e) => {
      console.error(e);
      process.exitCode = 1;
    })
    .finally(() => db.end());
}
