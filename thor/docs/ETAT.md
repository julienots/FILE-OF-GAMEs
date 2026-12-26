# THOR, LE DERNIER TONNERRE : état de la version 1.1

## Version 1.1

- **Caméra figée sur l'écran titre** (signalé sur Galaxy A26) : en entrant par Mode libre ou Continuer, la caméra gardait le cadrage du titre, à 60 m de Thor. Corrigé. Les essais de la 1.0 démarraient directement en partie et ne pouvaient pas le voir ; `tests/parcours` part maintenant du titre, au doigt, et échoue bien sur l'ancien code.
- **Vol refait** : corps couché sur la trajectoire, marteau tendu devant, inclinaison dans les virages, geste de freinage, caméra plus proche, traînée du marteau, vapeur de la cape, pluie couchée par la vitesse, cône de choc au passage du son.
- Contrôlé sur le contenu de l'APK 1.1 : parcours libre, histoire, continuer, et 32 contrôles tactiles. Contrôlé dans le projet seulement : intro passée, voyages entre cartes, pouvoirs, gestes, deux tronçons de l'histoire au robot (260 s chacun). L'histoire complète n'a pas été rejouée d'une traite depuis la 1.0.
- Non contrôlé : fluidité du nouveau vol sur un vrai téléphone, cône de choc en image.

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
| Histoire du réveil à l'épilogue, d'une seule traite, règles normales | un robot la joue par les commandes : deux parties complètes, 28 à 30 minutes en allant tout droit ; 13 défaites dans la seconde, 2 à 4 par grand boss |
| 35 pouvoirs, gestes des 6 formes, saisie en vol, chute en éclair, exécutions | banc sans image |
| 8 genres d'ennemis, 7 boss : ils attaquent, changent de phase, meurent | banc sans image |
| Tactile à plusieurs doigts, roue des formes, déplacement et taille des boutons, sauvegarde et reprise, tous les menus | 32 contrôles avec de vrais évènements d'écran, rejoués sur le contenu extrait de l'APK |
| Mondes, formes, pouvoirs, films, menus, boss | captures regardées une à une, en rendu logiciel |
| Coût par image | environ 130 appels de dessin et 250 000 triangles en qualité moyenne |

## Jamais vérifié
- Le jeu sur un vrai téléphone : fluidité, chauffe, mémoire, confort des boutons, vibrations.
- Les sons à l'oreille : ils ont été contrôlés par mesure seulement.
- L'installation d'une mise à jour par-dessus une version précédente.

## Défaut connu du moteur
Deux plantages en une dizaine de longues parties de test, toujours au même endroit : le fil audio de Godot 4.5.1 lit un réglage de volume que le moteur vient de libérer. Il faut que ce fil soit interrompu pendant deux images entières. Les tests tournent 20 à 30 fois plus vite qu'une partie réelle, où deux images durent 17 à 66 ms au lieu de 4 : le risque y est très faible, mais pas nul. La sauvegarde automatique limite la perte.

## Partiel
- Le corps de Thor dépasse un peu son budget de triangles ; ses ailes et pointes (formes 3 et 5) peuvent traverser la cape.
- Au loin dans les racines, la jonction entre paroi et plafond est en dents de scie.
- Les pendus accrochés à la Mère s'envolent haut pendant ses gestes brusques.
- Le corps de Jörmungandr répète un même tronçon d'écailles ; on le remarque en le survolant.
- La queue du varg garde une courbe en S à la réception d'un bond.
- La cape bouge avec le vent et les gestes, mais elle ne se déchire pas.
