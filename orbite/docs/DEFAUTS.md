# Défauts et limites connus

| # | Description | Gravité | État |
|---|---|---|---|
| D1 | Aucun calendrier de jours fériés : un jour férié est affiché « séance ouverte » selon l'horaire théorique ; la fraîcheur signale alors « donnée obsolète » | Moyenne | Ouvert (documenté) |
| D2 | Twelve Data interrogé périodiquement : pas de bid/ask, pas de taille de transaction, latence = intervalle d'interrogation | Moyenne | Limite fournisseur (documentée) |
| D3 | Clé démo Twelve Data limitée à AAPL, QQQ, EUR/USD, BTC/USD ; Europe et Asie non vérifiées | Moyenne | Attente d'accès fournisseur |
| D4 | Web push indisponible dans l'APK (WebView) ; alertes visibles seulement application ouverte. Correctif : Firebase Cloud Messaging | Moyenne | Ouvert |
| D5 | Aucune source de calendrier économique ; alertes sur événements indisponibles | Basse | Ouvert (affiché dans l'app) |
| D6 | Matières premières, futures/options, obligations : aucun fournisseur intégré | Moyenne | **Partiellement corrigé** : futures de matières premières et d'indices, indices mondiaux, taux US via Yahoo (différé) ; restent spot, options, prix d'obligations |
| D7 | Écart d'horloge : la latence Coinbase mesurée peut être négative de quelques ms (horloges non synchronisées) ; l'interface masque une valeur négative | Basse | Ouvert |
| D8 | APK non testé sur appareil réel ; à valider sur Galaxy A26 5G (voir docs/APK.md) | Haute pour la livraison | Ouvert |
| D9 | L'APK nécessitait un serveur ORBITE joignable | Haute pour la livraison | **Corrigé** : mode autonome (moteur + PGlite embarqués), serveur facultatif |
| D10 | Intro Super Essence Studio non affichée : les fichiers officiels du logo ne sont pas dans le dépôt (`web/public/brand/`) ; le code la joue dès qu'ils sont ajoutés | Basse | Attente des fichiers |
| D11 | Bundle JS de 550 Ko (non découpé) ; chargé localement dans l'APK | Basse | Ouvert |
| D12 | Vue Monde : EUR/USD classé « Amériques » d'après le fuseau de cotation | Basse | Ouvert |

Corrigés pendant cette session : en-têtes de cache statiques, CORS (PUT/PATCH/DELETE refusés depuis l'APK), saut de prix entre l'historique SIMULATION et le cours simulé, débordements à 360 px, liens d'actualités trop petits, fournisseur au repos affiché « indisponible ».
| D13 | Mode autonome : alertes évaluées seulement application ouverte ; pas de notification système | Moyenne | Ouvert (affiché dans Réglages) |
| D14 | Mode autonome : assistant IA et courtier bac à sable indisponibles (aucune clé secrète dans l'APK, volontairement) | Basse | Par conception |
| D15 | Mode autonome : premier démarrage sans réseau → catalogue Coinbase absent jusqu'au retour du réseau (attente bornée à 8 s, puis complété en arrière-plan) ; la liste de départ ne contient alors que les instruments déjà connus | Basse | Ouvert |
| D16 | Moteur embarqué non vérifié sur appareil réel (WebView Android, IndexedDB, CapacitorHttp) ; vérifié dans Chromium avec marqueur natif simulé | Haute pour la livraison | Ouvert |
| D17 | Après mise à jour, l'APK 0.2.0 affichait encore l'écran serveur : le service worker de la PWA, enregistré par l'ancienne APK, servait l'ancienne interface en cache ; une adresse mémorisée forçait aussi le mode serveur | Haute | **Corrigé** en 0.2.1 : aucun service worker dans l'APK (désinscription + purge au lancement), mode autonome par défaut sauf choix explicite d'un serveur ; test e2e dédié |
| D18 | Téléphone (09/12, Galaxy) : « Failed to fetch dynamically imported module runtime-Cf6Q3rcd.js » après installation par-dessus la version précédente : le service worker de l'ancienne APK servait l'ancienne interface, qui réclamait un fichier disparu | Haute | **Corrigé** en 0.2.1 (versionCode 3) : sw.js d'effacement dans l'APK (vide caches, se désinscrit, recharge) + purge automatique si un module manque ; reproduit et vérifié par `e2e/apk-maj.e2e.mjs` ; à confirmer sur téléphone |
| D19 | Source Yahoo non officielle : sans contrat ni garantie, peut changer ou bloquer sans préavis ; usage personnel seulement | Moyenne | Ouvert (affiché dans Couverture et Réglages) |
| D20 | Yahoo limite le débit (429 observé dans l'environnement de test après ~80 requêtes rapides) : ORBITE espace ses requêtes et se met en pause 2 → 30 min ; pendant la pause les instruments Yahoo sont « INDISPONIBLE » | Moyenne | Ouvert, comportement vérifié |
| D21 | Futures en simulation : 1 unité = 1 × cours, sans multiplicateur de contrat, marge ni échéance (indiqué sur le ticket) | Basse | Par conception |
| D22 | Jours fériés des places non modélisés (déjà D-sessions) ; horaires ICE « softs » et B3 approximatifs | Basse | Ouvert |
