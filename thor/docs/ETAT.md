# THOR, LE DERNIER TONNERRE : état de la version 1.0

## Installer l'APK
1. Copier `THOR-Le-Dernier-Tonnerre.apk` sur le téléphone (câble, Drive ou téléchargement direct).
2. L'ouvrir depuis « Mes fichiers ». Android demande d'autoriser cette source : accepter, puis « Installer ».
3. Si Play Protect prévient que l'application est inconnue : « Plus de détails », puis « Installer quand même ». Elle n'est pas passée par le Play Store, c'est normal.

Android 7 ou plus récent, processeur ARM 64 bits. Le jeu ne demande aucune autorisation, ne se connecte jamais et ne contient ni publicité ni achat.
Pour mettre à jour, installer par-dessus : les sauvegardes restent, à condition que l'APK soit signé avec la même clé.

## Reconstruire
Godot 4.5.1 : ouvrir `thor/project.godot`. Export : préréglage « Android ». La clé de signature n'est pas dans le dépôt.
Les fichiers Blender sont dans `outils/thor/blend`, `outils/decor` et `outils/bestiaire/blend`, avec les scripts qui les fabriquent.

## Vérifié, et comment
| Quoi | Comment |
|---|---|
| Histoire du réveil au dernier tonnerre | un robot la joue par les commandes, par segments, pas d'une seule traite |
| 35 pouvoirs, gestes des 6 formes, saisie en vol, chute en éclair, exécutions | banc sans image |
| 8 genres d'ennemis, 7 boss : ils attaquent, changent de phase, meurent | banc sans image |
| Tactile à plusieurs doigts, roue des formes, sauvegarde et reprise, tous les menus | 28 contrôles avec de vrais évènements d'écran, rejoués sur le contenu extrait de l'APK |
| Mondes, formes, pouvoirs, films, menus | captures regardées une à une, en rendu logiciel |
| Coût par image | environ 130 appels de dessin et 250 000 triangles en qualité moyenne |

## Jamais vérifié
- Le jeu sur un vrai téléphone : fluidité, chauffe, mémoire, confort des boutons, vibrations.
- Les sons à l'oreille : ils ont été contrôlés par mesure seulement.
- Le déplacement et le redimensionnement des boutons au doigt.

## Partiel
- Le corps de Thor dépasse un peu son budget de triangles ; ses ailes et pointes (formes 3 et 5) peuvent traverser la cape.
- Au loin dans les racines, la jonction entre paroi et plafond est en dents de scie.
- Les pendus accrochés à la Mère s'envolent haut pendant ses gestes brusques.
- La capture de la physique de cape est simplifiée : elle ne se déchire pas.
