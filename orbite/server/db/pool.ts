import pg from 'pg';

// Les NUMERIC restent des chaînes (pas de conversion flottante). bigint (int8) → nombre JS sûr pour nos usages (epoch s).
pg.types.setTypeParser(20, (v) => Number(v));

export type Db = pg.Pool;
export const createPool = (url: string) => new pg.Pool({ connectionString: url, max: 10 });

export async function tx<T>(db: Db, fn: (c: pg.PoolClient) => Promise<T>): Promise<T> {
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
