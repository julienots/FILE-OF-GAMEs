# ORBITE — terminal de marchés multi-actifs

ORBITE est un terminal de marchés pensé d'abord pour le mobile, avec une interface de bureau en panneaux. Il affiche des données réelles quand une intégration a été vérifiée, signale l'état de chaque flux et fait passer des ordres **simulés** (argent virtuel). Aucune cotation simulée n'est présentée comme réelle, et aucune place n'est déclarée couverte sans vérification.

- Serveur : Node 22, TypeScript, Fastify, PostgreSQL, flux SSE, worker optionnel.
- Interface : React 19, lightweight-charts, application web installable (PWA), APK Android (Capacitor).
- **APK autonome** : sans serveur, le moteur ORBITE et sa base (PGlite) tournent dans le téléphone ; un serveur hébergé reste possible (voir `docs/APK.md`).
- Fournisseurs vérifiés : Coinbase Exchange (crypto, WebSocket public) et Twelve Data (actions/ETF US, devises ; clé démo limitée). Actualités : RSS officiels de la BCE et de la Fed.

## Démarrage local

Prérequis : Node 22+, PostgreSQL 14+.

```bash
cd orbite
npm install
cp .env.example .env              # facultatif : tout fonctionne sans clé (Coinbase + clé démo Twelve Data)
createdb orbite                   # ou DATABASE_URL vers une base existante
npm run migrate                   # applique server/db/migrations/*.sql
npm run build                     # compile l'interface dans dist/
npm start                         # API + interface sur http://localhost:8787
```

Développement avec rechargement : `npm run dev:server` dans un terminal et `npm run dev:web` dans un autre (http://localhost:5173, l'`/api` est relayée vers 8787).

Worker séparé (facultatif) : lancer l'API avec `RUN_ENGINES=false`, puis `npm run worker`. Les déclenchements d'alertes sont dédupliqués en base, donc deux processus d'évaluation ne produisent pas de doublon.

## Commandes

| Commande | Rôle |
|---|---|
| `npm run migrate` | Migrations PostgreSQL (verrou consultatif, idempotent) |
| `npm start` / `npm run worker` | API + interface / worker d'ingestion et d'alertes |
| `npm run typecheck` | Vérification TypeScript (serveur, partagé, interface, tests) |
| `npm test` | Tests unitaires + intégration (PostgreSQL requis, base `orbite_test`) |
| `npm run test:live` | Tests sur flux réels (réseau requis) |
| `npm run e2e` | Parcours navigateur mobile + bureau (serveur lancé avec `ENABLE_DEV_TOOLS=true`) |
| `npm run build` | Interface web + PWA dans `dist/` |
| `npm run apk` | APK Android de débogage (voir docs/APK.md) |

## Documentation

- [docs/COUVERTURE.md](docs/COUVERTURE.md) : matrice de couverture (fournisseur, couverture vérifiée, type de données, latence, droits).
- [docs/SIMULATION.md](docs/SIMULATION.md) : modèle d'exécution, spread, slippage, frais, ambiguïté OHLC, replay.
- [docs/ALERTES.md](docs/ALERTES.md) : évaluation côté serveur, déduplication, délais de détection et de notification.
- [docs/APK.md](docs/APK.md) : construction et installation de l'APK.
- [docs/TESTS.md](docs/TESTS.md) : résultats des tests exécutés.
- [docs/DEFAUTS.md](docs/DEFAUTS.md) : défauts et limites connus, avec gravité et état.
- [docs/HANDOFF.md](docs/HANDOFF.md) : passation et journal des changements.

## Sécurité

- Les clés fournisseurs et courtiers restent sur le serveur (`.env`, jamais commité).
- Mots de passe hachés avec scrypt ; jetons de session stockés hachés (SHA-256) ; expiration configurable.
- Contrôle d'accès par propriétaire sur chaque ressource (réponse 404 sans révéler l'existence).
- Validation zod de toutes les entrées ; limitation de débit globale et renforcée sur l'authentification.
- Journal d'audit (connexion, ordres, alertes, réinitialisations, courtier).
- Montants en décimal exact (NUMERIC + decimal.js) ; horodatages stockés en UTC.
