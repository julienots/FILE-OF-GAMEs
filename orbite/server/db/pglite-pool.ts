import { PGlite } from '@electric-sql/pglite';

/**
 * Adaptateur « pg.Pool » au-dessus de PGlite (PostgreSQL compilé en WebAssembly).
 * Utilisé par le mode embarqué de l'application (base dans IndexedDB : `idb://orbite`) et par
 * les tests (`pglite:` en mémoire). Une seule connexion : un verrou sérialise les requêtes et
 * réserve la connexion pendant une transaction (connect() → release()), comme un pool de taille 1.
 * Types : NUMERIC reste une chaîne (aucune conversion flottante), int8 → nombre, timestamptz → Date.
 */
type Row = Record<string, any>;
export interface QueryResult { rows: Row[]; rowCount: number }

export class PglitePool {
  readonly pg: PGlite;
  private queue: Promise<void> = Promise.resolve();

  constructor(dataDir?: string) {
    this.pg = new PGlite(dataDir || undefined, { parsers: { 20: (v: string) => Number(v) } });
  }

  private lock(): Promise<() => void> {
    let release!: () => void;
    const next = new Promise<void>((r) => (release = r));
    const prev = this.queue;
    this.queue = prev.then(() => next);
    return prev.then(() => release);
  }

  private async raw(text: string, params?: unknown[]): Promise<QueryResult> {
    const vals = params?.map((v) => (v != null && typeof v === 'object' && !(v instanceof Date) && !Array.isArray(v) ? JSON.stringify(v) : v));
    if (!vals?.length && /;\s*\S/.test(text.trim().replace(/;\s*$/, ''))) {
      // Plusieurs instructions (migrations) : protocole simple.
      const rs = await this.pg.exec(text);
      const last = rs[rs.length - 1];
      return { rows: (last?.rows as Row[]) ?? [], rowCount: last?.affectedRows ?? 0 };
    }
    const r = await this.pg.query<Row>(text, vals);
    const rc = (r as any).rowCount;
    return { rows: r.rows, rowCount: typeof rc === 'number' ? rc : r.affectedRows || r.rows.length };
  }

  async query(text: string, params?: unknown[]): Promise<QueryResult> {
    const release = await this.lock();
    try {
      return await this.raw(text, params);
    } finally {
      release();
    }
  }

  async connect() {
    const release = await this.lock();
    let done = false;
    return {
      query: (text: string, params?: unknown[]) => this.raw(text, params),
      release: () => {
        if (!done) {
          done = true;
          release();
        }
      },
    };
  }

  async end() {
    await this.pg.close();
  }
}
