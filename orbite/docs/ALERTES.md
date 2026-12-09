# Alertes

## Évaluation

- Les alertes sont évaluées **côté serveur**, sur chaque cotation reçue, que l'application soit ouverte ou non (processus API avec `RUN_ENGINES=true`, ou `npm run worker`).
- Types : prix ≥ seuil, prix ≤ seuil, franchissement à la hausse ou à la baisse, variation en % sur une fenêtre glissante, volume ≥ seuil (Coinbase uniquement, seul fournisseur intégré à publier un volume exploitable en continu).
- Mode unique (désactivée après déclenchement) ou récurrent avec délai de réarmement (cooldown). Une alerte récurrente se réarme seulement après être repassée de l'autre côté du seuil (hystérésis), ce qui évite les rafales.
- Les cotations d'un même instrument sont évaluées en série. Les alertes sur une cotation non fraîche ne se déclenchent pas.

## Déduplication

Chaque déclenchement est inséré avec une clé d'événement (identifiant de la cotation fournisseur). La base impose l'unicité `(alert_id, event_key)` : un même événement reçu deux fois (doublon fournisseur, resynchronisation, ou deux processus d'évaluation) ne produit **qu'un** déclenchement et qu'une notification. Le test d'intégration « une alerte se déclenche une seule fois » le vérifie avec un doublon fournisseur et un second moteur.

## Délais

Pour chaque déclenchement, l'historique (onglet Alertes) affiche :

| Horodatage | Signification |
|---|---|
| `quote_time` | Heure de la cotation selon le fournisseur |
| `detected_at` | Heure serveur de l'évaluation qui a déclenché l'alerte (**détection**) |
| `notified_at` | Heure à laquelle le serveur a remis la notification au service push (**envoi**) |

L'arrivée sur l'appareil dépend du service push du système (Google, Apple, Mozilla) et n'est pas mesurable par le serveur. Le délai de détection est en pratique celui du flux : streaming pour Coinbase, intervalle d'interrogation pour Twelve Data.

## Notifications

- Web push (VAPID) dans les navigateurs compatibles, une fois les clés configurées (`npx web-push generate-vapid-keys`).
- Dans l'application ouverte : bandeau d'alerte et vibration, via le flux temps réel.
- **APK** : la WebView Android ne gère pas le web push. Les alertes y apparaissent tant que l'application est ouverte ; une notification système hors application nécessiterait Firebase Cloud Messaging (non intégré).
- Alertes sur événements du calendrier : indisponibles, car aucune source de calendrier n'est intégrée.
