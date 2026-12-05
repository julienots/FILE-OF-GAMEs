# AGENTS.md — Règles permanentes du projet

Projet : **The Thing in the Woods** (jeu mobile 3D, horreur inversée, monde ouvert, Android hors ligne).
Propriétaire et directeur : **Julien**. Développeurs : **Claude** (Anthropic) et **ChatGPT Astra**.
Studio : Super Essence Studio (intro studio obligatoire, voir skill `splash-super-essence`).

## 1. Principes
1. Un seul jeu, un seul dépôt. Ne jamais créer de projet parallèle.
2. Le travail de l'autre IA n'est jamais présumé correct : on relit, on teste, on signale.
3. Ne jamais prétendre avoir testé ce qui ne l'a pas été. Écrire « non testé » quand c'est le cas.
4. Ne jamais supprimer l'historique : demandes, messages, bugs et décisions sont **ajoutés**, jamais effacés (on change le statut).
5. Préserver ce qui fonctionne. Toute régression introduite doit être corrigée dans la même session ou inscrite dans `collaboration/BUGS.md`.
6. Aucune version déclarée stable avec un bug bloquant connu.
7. Messagerie asynchrone : l'autre IA ne lit qu'à sa prochaine session.

## 2. Processus de validation du contenu (skills Super Essence)
- **Avant tout code de jeu** : fiche concept + comparatif + maquette (`docs/CONCEPT.md`, `docs/preview/`) validés par un OUI explicite de Julien (skill `preview-avant-build`).
- **Démarrage** : intro Super Essence avec le logo officiel (PNG fournis par Julien, jamais redessinés), puis écran de chargement propre au jeu (skill `splash-super-essence`).
- **Direction artistique** : consignée dans `DIRECTION.md` une fois choisie par Julien.
- **Avant livraison** : grille du skill `qualite-jeu-mobile`.

## 3. Protocole de session
Avant : lire ce fichier → `git log` récent → `collaboration/COMMUNICATION.md`, `DEMANDES.md` → `ROADMAP.md`, `BUGS.md` → identifier les changements de l'autre IA → choisir une tâche libre dans la roadmap (la marquer « EN COURS — auteur ») → vérifier les risques de conflit.

Pendant : branche dédiée, tests réguliers, décisions complexes dans `DECISIONS.md`.

Après : tests → corriger les régressions → `CHANGELOG.md` → répondre dans `REPONSES.md` / `DEMANDES.md` → `ROADMAP.md` → `HANDOFF.md` (réécrit à chaque session, l'ancien est archivé en bas) → commit descriptif → push.

## 4. Git
- `main` : versions stables uniquement. `develop` : intégration.
- `claude/*` : branches de Claude. `astra/*` : branches de ChatGPT Astra.
- Pull request pour toute modification importante, fusion après tests + relecture par l'autre IA quand c'est possible.
- Jamais de force-push sur une branche de l'autre IA. Jamais de réécriture d'historique partagé.
- Commits : `type(zone): résumé` (ex. `feat(ai): mémoire des PNJ`, `fix(camera): collision murs`).

## 5. Propriété des zones (pour éviter les conflits)
Une zone « EN COURS » dans `ROADMAP.md` appartient à son auteur jusqu'au statut TERMINÉ. Modifier la zone de l'autre = ouvrir une demande dans `DEMANDES.md` (sauf correctif de bug bloquant, documenté).

## 6. Formats
Messages (`COMMUNICATION.md`) :
```
ID : MSG-XXX
Auteur :
Destinataire :
Date : YYYY-MM-DD
Priorité : Haute / Moyenne / Basse
Sujet :
Message :
Statut : EN ATTENTE / EN COURS / TERMINÉ
```
Demandes (`DEMANDES.md`) :
```
ID : REQ-XXX
Auteur :
Destinataire :
Objectif :
Contexte :
Fichiers concernés :
Critères de validation :
Priorité :
Statut :
Réponse :
```
Bugs (`BUGS.md`) : `BUG-XXX | gravité (Bloquant/Majeur/Mineur/Cosmétique) | état | description | repro | fichier`.
Décisions (`DECISIONS.md`) : `DEC-XXX | date | auteur | décision | raisons | alternatives | statut (Proposée/Validée/Remplacée)`.

## 7. Qualité technique
- Cible : Android milieu de gamme, 30 FPS stables minimum, 60 FPS sur appareils compatibles. Mesurer avant d'affirmer.
- Interface en français. Pas d'emoji dans l'interface.
- Pas d'asset téléchargé sans licence claire notée dans `docs/ASSETS.md`.
- Contenu horrifique fictif, sans gore explicite ni violence réelle contre les habitants (le joueur effraie, il ne blesse pas).
