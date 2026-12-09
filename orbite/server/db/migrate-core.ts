import type { Db } from './pool';

/** Applique les migrations non encore appliquées, chacune dans sa transaction (Node et navigateur). */
export async function applyMigrations(db: Db, files: { name: string; sql: string }[]): Promise<string[]> {
  await db.query('CREATE TABLE IF NOT EXISTS schema_migrations (name text PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now())');
  await db.query('SELECT pg_advisory_lock(424242)');
  try {
    const done = new Set((await db.query('SELECT name FROM schema_migrations')).rows.map((r: any) => r.name));
    const applied: string[] = [];
    for (const f of [...files].sort((a, b) => a.name.localeCompare(b.name))) {
      if (done.has(f.name)) continue;
      const c = await db.connect();
      try {
        await c.query('BEGIN');
        await c.query(f.sql);
        await c.query('INSERT INTO schema_migrations(name) VALUES ($1)', [f.name]);
        await c.query('COMMIT');
        applied.push(f.name);
      } catch (e) {
        await c.query('ROLLBACK');
        throw new Error(`Migration ${f.name} échouée : ${(e as Error).message}`);
      } finally {
        c.release();
      }
    }
    return applied;
  } finally {
    await db.query('SELECT pg_advisory_unlock(424242)');
  }
}
