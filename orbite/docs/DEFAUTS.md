# Défauts et limites connus

| # | Description | Gravité | État |
|---|---|---|---|
| D1 | Aucun calendrier de jours fériés : un jour férié est affiché « séance ouverte » selon l'horaire théorique ; la fraîcheur signale alors « donnée obsolète » | Moyenne | Ouvert (documenté) |
| D2 | Twelve Data interrogé périodiquement : pas de bid/ask, pas de taille de transaction, latence = intervalle d'interrogation | Moyenne | Limite fournisseur (documentée) |
| D3 | Clé démo Twelve Data limitée à AAPL, QQQ, EUR/USD, BTC/USD ; Europe et Asie non vérifiées | Moyenne | Attente d'accès fournisseur |
| D4 | Web push indisponible dans l'APK (WebView) ; alertes visibles seulement application ouverte. Correctif : Firebase Cloud Messaging | Moyenne | Ouvert |
| D5 | Aucune source de calendrier économique ; alertes sur événements indisponibles | Basse | Ouvert (affiché dans l'app) |
| D6 | Matières premières, futures/options, obligations : modèle prêt, aucun fournisseur intégré | Moyenne | Ouvert |
| D7 | Écart d'horloge : la latence Coinbase mesurée peut être négative de quelques ms (horloges non synchronisées) ; l'interface masque une valeur négative | Basse | Ouvert |
| D8 | APK non testé sur appareil réel ; à valider sur Galaxy A26 5G (voir docs/APK.md) | Haute pour la livraison | Ouvert |
| D9 | L'APK nécessite un serveur ORBITE joignable (adresse saisie au premier lancement) ; aucune version web hébergée publiquement | Haute pour la livraison | Ouvert |
| D10 | Intro Super Essence Studio non affichée : les fichiers officiels du logo ne sont pas dans le dépôt (`web/public/brand/`) ; le code la joue dès qu'ils sont ajoutés | Basse | Attente des fichiers |
| D11 | Bundle JS de 550 Ko (non découpé) ; chargé localement dans l'APK | Basse | Ouvert |
| D12 | Vue Monde : EUR/USD classé « Amériques » d'après le fuseau de cotation | Basse | Ouvert |

Corrigés pendant cette session : en-têtes de cache statiques, CORS (PUT/PATCH/DELETE refusés depuis l'APK), saut de prix entre l'historique SIMULATION et le cours simulé, débordements à 360 px, liens d'actualités trop petits, fournisseur au repos affiché « indisponible ».
