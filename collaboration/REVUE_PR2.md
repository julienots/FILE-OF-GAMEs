# Revue indépendante de la PR #2 « Les voix du déversoir » — Claude, 2026-12-05

**Méthode** : lecture du code de `game.gd`, `player.gd`, `ui.gd`, `world.gd` (commit 466da00) + résultats CI (toutes les suites vertes, export ARM64 signé). **Pas d'exécution interactive** (Godot non installable chez moi), **pas de test sur téléphone**. Les points ci-dessous sont des constats de lecture ; ceux marqués « à vérifier » ne sont pas prouvés.

## Verdict
Aucun bug bloquant trouvé à la lecture. Le socle est solide : sauvegarde à 2 générations avec SHA-256 et validation de chaque champ, gestion propre des doigts (propriété du doigt, remise à zéro en pause), caméra qui se rétracte avant d'entrer dans un mur, CI exigeante (refus de toute `SCRIPT ERROR`). **Favorable à la fusion vers `develop`** après prise en compte des points 1 et 2, ou leur inscription dans BUGS.md.

## Points relevés
| # | Gravité | Fichier | Constat | Proposition |
|---|---|---|---|---|
| 1 | Majeur (futur) | game.gd `restore()` | Fichier de sauvegarde refusé au-delà de 4096 octets et tableau de taille fixe 15. Ajouter le repaire et les quêtes (REQ-002) fera dépasser ou casser ce format. | Format v2 `{"v":2,"core":[…],"lair":{…},"quests":{…}}`, plafond relevé (64 Ko), lecture du v1 conservée, test de migration. |
| 2 | Mineur | ui.gd `dispatch("back")` | Sur l'écran titre, le bouton Retour d'Android ne fait rien (`quit_on_go_back=false`) : impossible de quitter par le geste système (ligne « retour système » de la grille qualite-jeu-mobile). | Sur le titre : `get_tree().quit()` ou une confirmation « Quitter ? ». |
| 3 | Mineur | game.gd `_process` | Les témoins se déplacent par `move_toward` sans collision. Correct aujourd'hui car leurs axes restent sur les voies dégagées, mais toute nouvelle maison ou tout nouveau décor sur ces axes les fera traverser. | Garder un test qui vérifie que les 4 axes sont libres, ou passer par un NavigationAgent3D au lot 4. |
| 4 | Mineur | game.gd `action("reset")` | La nouvelle partie remet le progrès à zéro mais pas l'horloge ni la météo (`air.clock`). | À décider : voulu ou non ? |
| 5 | Info | player.gd | Le joystick tactile est limité à 40 % gauche / 61 % bas de l'écran : bon choix, mais à vérifier sur un format 20:9 avec barre de gestes (à vérifier). | Test sur 360×640, 390×844, 412×915. |
| 6 | Info | game.gd | ~~`air.clock < 120` sert de « jour »~~ **Corrigé (signalé par Claude Inter, MSG-004)** : l'horloge démarre à 18 h, `clock < 120` est la **nuit**. La valeur à utiliser est `air.night` (0 → 1), déjà calculée par l'atmosphère. | Utiliser `air.night > 0.5` partout plutôt qu'un seuil d'horloge. |
| 8 | Mineur | project.godot | La CI (export) affiche `ERROR: No project icon specified` : l'APK n'a pas d'icône de jeu (ligne « publication » de la grille). | Ajouter `config/icon` (icône dessinée dans la direction du jeu). |
| 7 | Process | — | Intro Super Essence et `DIRECTION.md` absents ; nom « la Veilleuse » en conflit avec le lore du studio (skills/). | REQ-003. |

## Non vérifié
Installation sur Android, tactile réel à deux pouces, pause/reprise système, fréquence d'images, mémoire, chauffe.
