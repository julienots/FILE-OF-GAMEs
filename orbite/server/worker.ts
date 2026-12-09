import './env';
/**
 * Worker d'ingestion et d'alertes, sans API HTTP. À lancer quand l'API tourne avec RUN_ENGINES=false.
 * Les déclenchements sont dédupliqués en base (UNIQUE alert_id, event_key) : faire tourner l'évaluation
 * dans deux processus ne produit pas de doublon. Les clients connectés reçoivent les déclenchements
 * via l'historique (/api/alerts/history) et les notifications push.
 */
import { loadConfig } from './config';
import { createRuntime } from './runtime';

const cfg = { ...loadConfig(), engines: true };
const rt = await createRuntime(cfg);
console.log('[worker] ingestion + alertes + ordres simulés actifs');
setInterval(() => {
  console.log(`[worker] fournisseurs : ${rt.hub.providerInfos().map((p) => `${p.id}=${p.connected ? 'connecté' : 'déconnecté'}`).join(', ')} ; déclenchements ${rt.alerts.triggersInserted}, doublons bloqués ${rt.alerts.duplicatesBlocked}`);
}, 60_000);
const stop = async () => {
  await rt.close();
  process.exit(0);
};
process.on('SIGINT', stop);
process.on('SIGTERM', stop);
