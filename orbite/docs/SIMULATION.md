# Simulation d'ordres, portefeuille et replay

Tout ordre passé dans ORBITE est **simulé** avec un solde virtuel, sauf dans l'onglet Courtier (Alpaca, désactivé par défaut et en compte papier). Chaque écran concerné porte le bandeau « SIMULATION — argent virtuel, aucun ordre réel ».

## Compte

- Solde initial configurable (`SIM_DEFAULT_CASH`, `SIM_DEFAULT_CURRENCY`), réinitialisable depuis Portefeuille (avec un nouveau solde ou une nouvelle devise).
- Portefeuille multidevise : les espèces sont tenues par devise. Un achat dans une devise sans espèces est refusé : pas de conversion implicite, pas d'emprunt.
- **Ni levier, ni vente à découvert, ni trading automatique** : un ordre qui dépasse les espèces ou la position est rejeté avec son motif.

## Ticket d'ordre

- Saisie en quantité ou en montant (converti au prix estimé, arrondi au pas de quantité de l'instrument).
- Aperçu avant envoi : prix estimé, frais, notionnel, exposition après l'ordre (part de l'instrument dans le portefeuille), espèces restantes.
- Confirmation en deux temps. Chaque ticket porte un identifiant `client_ref` réutilisé en cas de nouvelle tentative ; la base l'impose unique par utilisateur, donc un double envoi (double appui, réseau qui rejoue) ne crée qu'un seul ordre.
- Types : au marché, à cours limité, stop, stop limite. Validité : jusqu'à annulation, jour (expiration après 24 h), immédiat ou annulé (IOC).
- États : en attente, partiellement exécuté, exécuté, annulé, expiré, rejeté. Le motif de rejet est conservé.

## Modèle d'exécution sur cotations (compte principal)

Paramètres par défaut (`GET /api/sim/model`) : spread modélisé 10 pb, slippage 5 pb, frais 10 pb, frais minimum 0.

- **Exécution bloquée si le flux n'est pas frais.** Un ordre reste en attente tant que la cotation est obsolète, interrompue ou que le marché est fermé, avec le motif affiché. Aucune exécution sur un prix figé.
- Au marché : achat au ask, vente au bid. Sans bid/ask (Twelve Data, devises), dernier prix ou prix indicatif ± demi-spread modélisé. Puis slippage défavorable.
- À cours limité : exécution quand le ask (achat) ou le bid (vente) atteint la limite, jamais au-delà de la limite. Si le flux fournit la taille de la dernière transaction (Coinbase), la quantité exécutée par cotation est plafonnée à cette taille, d'où des exécutions partielles.
- Stop : déclenché quand le dernier prix (ou le milieu) franchit le seuil, puis traité au marché (stop) ou à cours limité (stop limite).
- Frais : max(frais minimum, notionnel × taux), dans la devise de l'instrument.
- Les ordres expirés sont balayés toutes les 5 s.

Seuils de fraîcheur : Coinbase 15 s sans message (heartbeat attendu chaque seconde) ; Twelve Data, nombre d'instruments suivis × intervalle d'interrogation × 2 + 30 s ; SIMULATION 5 s.

## Ambiguïté OHLC (replay et backtest)

L'ordre des événements à l'intérieur d'une bougie est inconnu. ORBITE applique une convention pessimiste :

- un ordre au marché s'exécute à l'**ouverture de la bougie suivante** ;
- une limite d'achat ne s'exécute que si le plus bas **touche** la limite, au prix limite ou à l'ouverture si elle est meilleure (symétrique pour la vente) ;
- un stop s'exécute au **pire** prix entre le stop et l'ouverture ;
- un stop limite déclenché dans une bougie où sa limite est aussi atteinte est seulement déclenché : son exécution est évaluée à partir de la bougie suivante, car on ne peut pas savoir si la limite a été touchée après le déclenchement.

## Portefeuille et performance

- Prix moyen pondéré ; P&L réalisé à la vente ; P&L latent au dernier prix exploitable.
- Valorisation dans la devise de base via les taux Twelve Data (ex. EUR/USD). Si un taux manque, la valeur totale est **non calculée** et l'écran l'indique (« valorisation incomplète ») plutôt que d'additionner des devises différentes.
- Courbe de valeur (instantanés chaque minute et après chaque exécution) et drawdown maximal.

## Journal

- Une entrée par exécution (instrument, sens, quantité, prix, frais, horodatage UTC, source SIMULATION ou REPLAY), annotable : motif d'entrée, scénario, résultat, tags.
- Export CSV (protégé contre l'injection de formules) ; import CSV avec aperçu ligne par ligne (valide, doublon, invalide et motif) puis validation. Le dédoublonnage repose sur une empreinte (date, instrument, sens, quantité, prix) unique par utilisateur.

## Replay

- Les bougies sont **figées en base** au lancement (source, statut et ajustement conservés).
- Le serveur ne renvoie jamais une bougie d'index supérieur au curseur : aucune fuite de données futures, y compris par l'API.
- Un ordre passé au curseur *i* n'est évalué qu'à partir de la bougie *i + 1*, avec les règles OHLC ci-dessus.
- Le replay possède son **propre portefeuille** (compte distinct), sans effet sur le compte principal ; il est supprimé avec la session.
- Les alertes du replay sont évaluées sur la clôture de chaque bougie révélée.

## Backtest

- Règles disponibles : croisement de moyennes mobiles, retour à la moyenne sur RSI.
- Signal à la clôture de la bougie *i*, exécution à l'ouverture de *i + 1*.
- Contrôle de fuite : les signaux calculés sur l'historique tronqué doivent être identiques à ceux calculés sur l'historique complet.
- Réglage par grille sur la période de réglage uniquement, puis mesure sur la période de validation non vue.
- Résultat affiché avec période, univers, règles, frais, slippage, nombre de transactions, rendement net, achat-conservation, drawdown, taux de gain, limites du jeu de données. Aucune promesse de rendement.
