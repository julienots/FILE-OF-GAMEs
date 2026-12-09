import '../env';
import { readdirSync, readFileSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import type { Db } from './pool';
import { createPool } from './pool';
import { loadConfig } from '../config';
import { applyMigrations } from './migrate-core';

const dir = join(dirname(fileURLToPath(import.meta.url)), 'migrations');

export async function migrate(db: Db): Promise<string[]> {
  const files = readdirSync(dir).filter((f) => f.endsWith('.sql')).map((name) => ({ name, sql: readFileSync(join(dir, name), 'utf8') }));
  return applyMigrations(db, files);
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
