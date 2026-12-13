# CASSE-COU · Journal de session (Claude)

Le dossier `collaboration/` n'existe que sur la branche d'Astra (`astra/veilleurs`). Pour ne pas toucher à son travail, ce journal tient lieu de handoff, changelog, liste de défauts et rapport de tests pour CASSE-COU. Il pourra être reporté dans `collaboration/` au moment de la fusion vers `develop`.

## Demande d'origine (Julien)

Jeu bac à sable mobile inspiré d'un reel Instagram (prototype « Mostly Ouch » : ragdoll actif, ralenti automatique, relevé automatique), avec super-pouvoirs et vol, dans la nature et pas en ville. Mode persistant et mode double.

## Décisions prises

| Décision | Raison |
|---|---|
| Jeu web Three.js + Rapier, dans `casse-cou/` avec `.gdignore` | AGENTS.md interdit un second projet Godot. Un jeu web tourne sur mobile, hors ligne, et n'interfère pas avec le projet d'Astra. |
| Même genre et mêmes mécaniques que le reel, mais héros, nom et visuels originaux | On ne recopie pas l'identité d'un jeu existant. |
| Héros procédural (pas de modèle importé) | Squelette parfaitement aligné sur les corps du ragdoll, aucun fichier lourd, zéro réseau. |
| Sons 100 % synthétisés (Web Audio) | Aucun fichier sous licence, jeu entièrement hors ligne. |
| Quilles verrouillées tant que rien ne s'approche | Le contact convexe/terrain de Rapier les faisait tomber seules (2 sur 10 en 15 s). |

## Défauts

| # | Gravité | Description | État |
|---|---|---|---|
| 1 | Majeure | Quilles qui tombent seules : défi « STRIKE » validé sans jouer | Corrigé (verrou + test dédié) |
| 2 | Majeure | `game.js` réécrivait `prop.home` dans un autre format que `world.js` : `world.resetProps()` cassé (NaN) | Corrigé (format unique `{x,y,z,q}`) |
| 3 | Mineure | Le message « Relève-toi, champion… » restait affiché après le relevé | Corrigé (minuteur en temps réel) |
| 4 | Mineure | La caméra pouvait entrer dans une caisse ou un baril | Corrigé (rayon caméra contre les objets, lissé) |
| 5 | Mineure | Coups moyens sans aucune réaction | Corrigé (réaction debout : pose additive, recul, son) |
| 6 | Mineure | Le recul faisait pivoter le héros vers la poussée | Corrigé |
| 7 | À surveiller | 700 k triangles en qualité Moyen (dont environ 40 % pour les ombres) | Ouvert : à mesurer sur un vrai téléphone. La qualité adaptative baisse la résolution si le FPS chute. |
| 8 | À surveiller | Mesures de performance faites uniquement sous SwiftShader (rendu logiciel) | Ouvert : pas d'appareil réel disponible dans cette session. |

## Tests exécutés

- `node tests/claude/casse_cou_smoke.mjs <dossier>` : **30/30** (PC 1280×720 et mobile 915×412). Couvre course, vol, turbo, crash → ragdoll, ralenti, relevé, quilles stables puis renversées, onde de choc, rayon, télékinésie, lâcher, positions finies, appels de rendu, pause, zéro erreur console.
- Sondes visuelles (hors dépôt, captures examinées) : planches d'animation (repos, marche, course, sprint, saut, vol, turbo, chute, relevé), réaction aux coups, falaise, lac, aire de jeu.
- Test ragdoll Node sans navigateur : pas de NaN, pas de traversée du sol, relevé en environ 125 images.

## Fichiers

`casse-cou/` (index.html, src/*.js, vendor/three, vendor/rapier, CAHIER_DES_CHARGES.md, JOURNAL.md, tests_world.html, tests_audio.html) et `tests/claude/casse_cou_smoke.mjs`.

## En attente de Julien

- Essai sur un vrai téléphone (ouvrir `casse-cou/index.html` via un petit serveur local ou l'hébergement de son choix).
- Validation avant une PR vers `develop` (aucune PR créée).
