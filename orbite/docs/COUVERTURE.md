# Matrice de couverture

« Vérifié » signifie qu'ORBITE a obtenu une vraie réponse du fournisseur pendant les tests (voir `docs/results/live-*.txt`). Tout le reste est affiché comme non vérifié ou non intégré, dans l'application (Marchés › Couverture) comme ici. La même matrice est servie par `GET /api/market/coverage`, avec l'état de connexion en direct.

| Catégorie | Place | Fournisseur | Couverture | Données | Latence | Droits |
|---|---|---|---|---|---|---|
| Crypto (paire sur plateforme) | Coinbase Exchange | Coinbase Exchange, flux public | **Vérifié** (09/12/2026) | Dernier prix négocié, meilleurs bid/ask, volume 24 h, bougies 1 min → 1 j (4 h, 1 sem, 1 mois agrégées par ORBITE) | Streaming WebSocket ; latence mesurée ~10 ms entre l'horodatage Coinbase et la réception | Canaux ticker/heartbeat sans clé ; REST public limité |
| Actions US | Nasdaq (AAPL) | Twelve Data | **Vérifié avec clé démo** | Dernier prix (close courant), OHLC et volume du jour ; pas de bid/ask ; bougies ajustées des divisions | Interrogation REST toutes les 15 s ou plus (budget de crédits) | Clé Twelve Data ; offre Basic non licenciée pour usage commercial ni affichage à des tiers |
| ETF US | Nasdaq (QQQ) | Twelve Data | **Vérifié avec clé démo** | Comme les actions US | Idem | Idem |
| Devises | EUR/USD | Twelve Data | **Vérifié avec clé démo** | Prix **indicatif** uniquement (pas de prix négocié ni de bid/ask) | Interrogation REST | Clé Twelve Data |
| Crypto (cotation fournisseur) | BTC/USD | Twelve Data | **Vérifié avec clé démo** | Prix d'une plateforme source indiquée par Twelve Data | Interrogation REST | Clé Twelve Data |
| Actions US, autres symboles | NYSE, Nasdaq | Twelve Data | Connecteur prêt, **accès requis** | Comme AAPL | Interrogation REST | Clé personnelle (Basic : 8 crédits/min, 800/jour) |
| Actions Europe | Euronext, Xetra, LSE | Twelve Data | Connecteur prêt, **accès requis** | Recherche de symboles vérifiée ; cotations non vérifiées | Non mesurée | Offre Pro ou supérieure ; accord commercial hors US |
| Actions Asie | Tokyo, Hong Kong | Twelve Data | Connecteur prêt, **accès requis** | Non vérifié | Non mesurée | Couverture non confirmée par la documentation lue |
| Indices | — | Twelve Data | Connecteur prêt, **accès requis** | Indice consultable, non négociable dans ORBITE | Non mesurée | Selon l'offre |
| Matières premières | — | Aucun | **Non intégré** | Modèle de données prêt (spot, future, produit coté distincts) | — | Fournisseur à choisir |
| Futures et options | — | Aucun | **Non intégré** | Modèle prêt (échéance, multiplicateur, sous-jacent) ; ni chaîne d'options ni grecques | — | Licence de données dérivés requise |
| Obligations et taux | — | Aucun | **Non intégré** | Modèle prêt | — | Fournisseur à choisir |
| Actualités | BCE, Fed | Flux RSS officiels | **Vérifié** | Titre, date, lien d'origine | Cache 10 min | Publiques |
| Calendrier économique | — | Aucun | **Non intégré** | — | — | Source à choisir ; les alertes sur événements sont donc indisponibles |
| Simulation | SIMULATION | Générateur ORBITE | Vérifié | Données générées, statut SIMULATION partout | 1 s | — |

## Statuts affichés pour chaque instrument

- **DIRECT** : flux temps réel selon le fournisseur (Coinbase, ou place Twelve Data listée dans `TWELVEDATA_REALTIME_EXCHANGES`).
- **DIFFÉRÉ** : flux retardé par le fournisseur.
- **FIN DE JOURNÉE** : clôtures uniquement.
- **SIMULATION** : données générées par ORBITE.
- **INDISPONIBLE** : aucune donnée exploitable.

La fraîcheur est indépendante du statut : « flux interrompu » (fournisseur déconnecté), « donnée obsolète » (pas de mise à jour au-delà du seuil alors que la séance est ouverte), « marché fermé ». Elle est calculée à partir des horaires de séance de chaque place (fuseau IANA, heure d'été comprise). Les jours fériés ne sont pas modélisés.

## Documentation fournisseur consultée

- Coinbase Exchange WebSocket (canaux `ticker` et `heartbeat`, URL `wss://ws-feed.exchange.coinbase.com`) et REST `/products/{id}/candles` (300 bougies maximum par requête ; granularités 60, 300, 900, 3600, 21600, 86400 s).
- Twelve Data : `/quote`, `/time_series` (`timezone=UTC` forcé, `adjust=splits`), `/symbol_search` ; clé `demo` limitée à quelques symboles ; offre Basic à 8 crédits par minute et 800 par jour.
- Alpaca Trading API, environnement papier `https://paper-api.alpaca.markets`.
