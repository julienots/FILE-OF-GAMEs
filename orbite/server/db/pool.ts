import pg from 'pg';

// Les NUMERIC restent des chaînes (pas de conversion flottante). bigint (int8) → nombre JS sûr pour nos usages (epoch s).
pg.types.setTypeParser(20, (v) => Number(v));

import { PglitePool } from './pglite-pool';

/** Interface commune à pg.Pool et à l'adaptateur PGlite (application embarquée, tests). */
export interface DbClient { query(text: string, params?: unknown[]): Promise<{ rows: any[]; rowCount: number | null }>; release(): void }
export interface Db { query(text: string, params?: unknown[]): Promise<{ rows: any[]; rowCount: number | null }>; connect(): Promise<DbClient>; end(): Promise<void> }

/**
 * postgres://… → PostgreSQL ; pglite:<dossier> (Node), pglite:idb://nom (navigateur) ou pglite: (mémoire) → PGlite.
 * Une base PGlite n'accepte qu'une instance par dossier : les runtimes qui l'ouvrent la partagent (compteur).
 */
const shared = new Map<string, { pool: PglitePool; refs: number }>();
export function createPool(url: string): Db {
  if (!url.startsWith('pglite:')) return new pg.Pool({ connectionString: url, max: 10 }) as unknown as Db;
  const key = url.slice(7);
  let e = shared.get(key);
  if (!e || !key) {
    e = { pool: new PglitePool(key), refs: 0 };
    if (key) shared.set(key, e);
  }
  e.refs++;
  const entry = e;
  let closed = false;
  return {
    query: (t, p) => entry.pool.query(t, p),
    connect: () => entry.pool.connect(),
    end: async () => {
      if (closed) return;
      closed = true;
      if (--entry.refs === 0) {
        shared.delete(key);
        await entry.pool.end();
      }
    },
  };
}

export async function tx<T>(db: Db, fn: (c: DbClient) => Promise<T>): Promise<T> {
  const c = await db.connect();
  try {
    await c.query('BEGIN');
    const r = await fn(c);
    await c.query('COMMIT');
    return r;
  } catch (e) {
    await c.query('ROLLBACK').catch(() => {});
    throw e;
  } finally {
    c.release();
  }
}
