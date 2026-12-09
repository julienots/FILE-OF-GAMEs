import './env';
import { loadConfig } from './config';
import { createRuntime } from './runtime';
import { buildApp } from './app';

const cfg = loadConfig();
const rt = await createRuntime(cfg);
const app = await buildApp(rt, { logger: true });
await app.listen({ port: cfg.port, host: cfg.host });
console.log(`ORBITE prêt sur http://localhost:${cfg.port} — moteurs ${cfg.engines ? 'intégrés' : 'désactivés (worker séparé)'}`);
const stop = async () => {
  await app.close();
  await rt.close();
  process.exit(0);
};
process.on('SIGINT', stop);
process.on('SIGTERM', stop);
