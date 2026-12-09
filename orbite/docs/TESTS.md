# Résultats des tests (exécutés le 09/12/2026)

Seuls les tests réellement exécutés figurent ici. Sorties brutes dans `docs/results/`.

| Suite | Commande | Résultat |
|---|---|---|
| TypeScript (serveur, partagé, interface, tests) | `npm run typecheck` | aucune erreur |
| Unitaires + intégration (PostgreSQL réel) | `npm test` | **52/52** (version 0.2.0 ; PostgreSQL du conteneur indisponible ensuite) |
| Unitaires + intégration sur PGlite, version 0.3.0 (dont 7 tests Yahoo : conversion cents, trous de données, file et pause 429, catalogue) | `TEST_DATABASE_URL=pglite:… npm test` | **59/59** |
| Intégration sur la base embarquée PGlite (celle de l'APK) | `TEST_DATABASE_URL=pglite:/tmp/x npx vitest run tests/integration` | **14/14** |
| Yahoo en réel (or COMEX 3 863,4 USD, CAC 40 8 375,78, 30 bougies journalières), via le fournisseur ORBITE | `LIVE=1 npx vitest run tests/live/yahoo-reel.test.ts` | **1/1** — `results/yahoo-live-20261209.txt` |
| Flux réels (réseau) | `npm run test:live` | **4/4** — `results/live-20261209.txt` |
| Parcours navigateur mobile 412×892 + bureau 1440×900 | `node e2e/parcours.e2e.mjs` | **16/16** — `results/e2e-20261209.txt`, captures `results/e2e/` |
| APK en mode autonome (marqueur natif, sans serveur : moteur embarqué, cours réels directs, ordre, persistance IndexedDB après redémarrage, étiquette SIMULATION, bascule vers un serveur, mise à jour par-dessus l'ancienne APK) | `node e2e/apk-shell.e2e.mjs` | **8/8** — `results/apk-shell-20261209.txt` |
| Mise à jour par-dessus une APK dont le cache sert une interface périmée (panne observée sur téléphone : module disparu) | `node e2e/apk-maj.e2e.mjs` | **3/3** — panne reproduite, réparation automatique au lancement suivant, caches vidés — `results/apk-maj-20261209.txt` |
| Écrans 360×640, 390×844, 412×915 × 12 écrans | `node e2e/ecrans.e2e.mjs` | **39/39** sans débordement, cible < 40 px ni erreur console — `results/ecrans-20261209.txt` |
| Construction de l'APK | `npm run apk` | APK de débogage signé (certificat de débogage Android) |

## Vérifications finales demandées

| Vérification | Test | État |
|---|---|---|
| Un flux réel met à jour une cotation et une bougie | live : Coinbase BTC-USD (dernier, bid, ask, horodatage fournisseur, bougie 1 min en cours avec volume) | vérifié |
| Une coupure provoquée affiche le bon état | live : coupure Coinbase → `interrupted` ; e2e : badge « flux interrompu » à l'écran | vérifié |
| La reconnexion resynchronise | live : reconnexion + instantané REST → `fresh` ; intégration : reprise SSE `after`, instantané hors tampon ; e2e : retour à l'état frais | vérifié |
| Une alerte ne part qu'une fois malgré un doublon fournisseur | intégration : même événement deux fois + second moteur → 1 déclenchement | vérifié |
| Un ordre simulé s'exécute, met à jour portefeuille et journal, persiste après rechargement | intégration (nouveau runtime) + e2e mobile (rechargement de page) | vérifié |
| Deux comptes restent isolés | intégration : watchlists, ordres, positions, suppression croisée → 404 | vérifié |
| Le replay ne révèle aucune bougie future et isole son portefeuille | intégration : aucune bougie > curseur, ordre évalué à i+1, compte principal inchangé | vérifié |
| L'interface mobile est utilisable et explique les erreurs | e2e + contrôle 3 tailles ; hors ligne signalé ; serveur injoignable expliqué | vérifié en navigateur ; **pas sur téléphone réel** |

## Non testé ici

- L'APK n'a pas été lancé sur un appareil ni un émulateur (pas d'accélération matérielle dans l'environnement). Le mode autonome a été vérifié dans Chromium avec le marqueur natif simulé et sans politique CORS (pour imiter CapacitorHttp) ; la couche CapacitorHttp elle-même n'a pas été exécutée.
- Notifications push réelles (clés VAPID non configurées), assistant IA avec clé, courtier Alpaca (pas de clé), Twelve Data avec une clé personnelle.
- Performances mesurées sur un téléphone d'entrée de gamme.
