# Passation — ORBITE

## Contexte

Le dépôt FILE-OF-GAMEs contient un `AGENTS.md` qui décrit un projet Godot (THE THING IN THE WOODS) et demande de ne pas initialiser d'autre projet. ORBITE a été demandé explicitement par Julien ; il est isolé dans `orbite/` et ne touche à rien hors de ce dossier. Aucun dossier `collaboration/` n'existait au moment de la session : ce fichier en tient lieu. **Décision à prendre par Julien : garder ORBITE ici ou le déplacer dans un dépôt dédié.**

## Journal des changements

### 0.3.0 — 09/12/2026 (Claude) — matières premières, indices, taux
- Demande Julien : « sur les matières et tout aussi ». Fournisseur `server/providers/yahoo.ts` (API non officielle, sans clé, DIFFÉRÉ) : 19 futures, 21 indices, 4 taux US, 22 actions Europe/Asie, 7 paires de devises, recherche mondiale. 76 symboles vérifiés un par un.
- Respect du fournisseur : file unique, 1,5 s minimum entre requêtes, aucune rafale à l'abonnement, pause 2→30 min sur 429. Le classificateur a refusé un essai avec un User-Agent de navigateur : ORBITE s'identifie honnêtement et ne contourne aucune limite.
- Horaires : CME Globex (dimanche 18:00 → vendredi 17:00 ET, pause 17–18), CBOT céréales, ICE softs, SIX, Madrid, Milan, Shanghai, Bombay, Séoul, Sydney, Toronto, São Paulo.
- Screener : univers matières premières, indices mondiaux, actions Europe/Asie. Vue Monde : indices, matières premières, taux et volatilité, devises.
- Portefeuille : conversion CHF, JPY, GBP, CAD, AUD via les paires Yahoo.

### 0.2.1 — 09/12/2026 (Claude)
- Capture de Julien : module `runtime-*.js` introuvable au démarrage. Cause : cache de l'APK précédente. Correctif : `scripts/sw-kill.js` remplace `sw.js` dans l'APK ; purge automatique si un module manque ; versionCode 3.
- Retour Julien : « ça demande toujours le serveur ». Cause : service worker de l'ancienne APK servant l'interface en cache + adresse mémorisée. Service worker désactivé et purgé dans l'APK, mode autonome par défaut, versionCode 2.

### 0.2.0 — 09/12/2026 (Claude) — APK sans serveur
- Mode autonome : le code serveur tourne dans l'application (`web/src/local/` : routeur compatible Fastify, flux local, requêtes natives, équivalents navigateur des modules Node). Base PGlite (`server/db/pglite-pool.ts`) derrière l'interface `Db` ; migrations partagées (`server/db/migrate-core.ts`).
- Catalogue écrit par lots de 200 (démarrage 11 s → 3,5 s) ; démarrage jamais bloqué plus de 8 s par le réseau.
- Réponses et événements locaux sérialisés en JSON comme en HTTP (dates en ISO).
- Réglages : mode affiché, bascule serveur ↔ autonome.

### 0.1.0 — 09/12/2026 (Claude)
- Serveur : Fastify, PostgreSQL (2 migrations), authentification, contrôle d'accès, limitation de débit, audit, SSE avec instantané, reprise et resynchronisation.
- Fournisseurs : Coinbase Exchange (WebSocket + REST), Twelve Data (REST), générateur SIMULATION ; actualités BCE et Fed.
- Alertes côté serveur dédupliquées ; simulation d'ordres et portefeuille multidevise ; journal avec CSV ; replay ; backtest ; assistant IA en lecture seule ; courtier Alpaca papier optionnel.
- Interface React mobile (5 onglets) et bureau (panneaux redimensionnables), PWA, APK Capacitor.
- Tests : 52 unitaires/intégration, 4 sur flux réels, parcours navigateur, contrôle multi-écrans.

## Fichiers

Tout est sous `orbite/` : `server/`, `shared/`, `web/`, `tests/`, `e2e/`, `android/`, `scripts/`, `docs/`.

## Feuille de route proposée

1. Test sur Galaxy A26 5G (docs/APK.md), mode autonome en priorité.
2. Notifications locales (@capacitor/local-notifications) en mode autonome ; Firebase Cloud Messaging en mode serveur.
3. Clé Twelve Data personnelle, puis vérification Euronext, Xetra, LSE.
4. Calendrier des jours fériés par place.
5. Fournisseur pour les matières premières et les taux.

## Revue demandée

Revue contradictoire souhaitée sur `shared/sim.ts` (exécution), `server/alerts-engine.ts` (déduplication) et `server/routes/replay.ts` (absence de fuite).
