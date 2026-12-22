# Malnuit, état de la version 1.0.1

Projet Godot 4.5 autonome dans `malnuit/`, séparé de « The Thing in the Woods » à la demande de Julien. Aucun fichier de Woods n'a été modifié. Le dossier `kit/` en est une copie partielle.

## Lancer, tester, exporter
- Jouer : `godot --path malnuit`
- Un test : `godot --headless --path malnuit -s tests/lance.gd -- <test> [arguments]`
- Exporter : préréglage « Android » de `export_presets.cfg`, APK arm64 dans `build/`. Il faut un JDK 21, le SDK Android et une clé de signature. La clé des versions 1.0.x n'est pas dans le dépôt : sans elle, une mise à jour demande de désinstaller d'abord.

## Tests exécutés
| Test | Ce qu'il vérifie | Résultat |
|---|---|---|
| `compile` | tous les scripts se chargent | OK |
| `ia` | 14 habitants pendant deux nuits et deux jours, personne perdu ni coincé | OK |
| `partie rendre`, `partie regner` | un robot joue du film au retour au titre, avec les commandes et les prix du joueur | OK, 17 à 21 min de jeu, aucune erreur de script |
| `partie … reprise` | coupure en pleine partie puis reprise | OK, sauvegarde identique |
| `tactile`, `tactile large` | deux pouces, boutons, retour Android, mise en pause, sauvegarde abîmée, 16:9 et 20:9 | OK |
| `vue_textes` | quatre répliques et deux annonces en même temps, écran des réglages | lisible |
| `vue_*` | rendus relus à l'œil : bourg, 8 maisons, interface, 8 rêves, film, fins | relus |
| `poids` | charge par image en qualité « Belle » | 260 000 triangles en maison, 477 000 dans la rue |

## Défauts et limites
- **Non mesuré, important** : la fluidité sur un vrai téléphone. Le jeu baisse seul sa qualité sous 27 images par seconde tant qu'aucun réglage n'a été choisi à la main.
- **Mineur** : l'APK pèse environ 157 Mo, surtout des textures.
- **Mineur** : deux pièces éloignées peuvent rester éclairées en plein jour (feux de cheminée allumés, voulu).

## Défauts corrigés grâce au robot
- Bloquant : en nouvelle partie, les habitants gardaient leur ancienne fiche et aucun nœud n'apparaissait.
- Erreur à l'entrée des rêves (fonction asynchrone appelée sans attente).
- Tous les pouvoirs s'achetaient en cinq minutes : prix et pertes de raison revus.
- La caméra d'intérieur traversait murs et plafonds.

## Changements 1.0.1
- Répliques et annonces ne se superposent plus.
- Réglage de luminosité, image plus claire par défaut, intérieurs de nuit relevés.
- Niveau sonore général baissé de 2 dB, limiteur à -1 dB.

## Reprendre le travail
`scripts/main.gd` orchestre. `donnees.gd` contient tous les textes, maisons, habitants et prix. `film.gd` contient le prologue et les deux fins, plan par plan.
