# État des tests, version 2.0

## Fait
| Contrôle | Résultat |
|---|---|
| Parcours complet au doigt (`tactile`) sur le projet | 71 bons, 0 raté |
| Le même parcours sur le contenu extrait de l'APK, sans écran, sous Linux | 71 bons, 0 raté |
| Une partie entière de chaque mode par les menus (`parcours`) | 77 bons, 0 raté |
| Économie : cosses, passe, boutique, succès, reprise d'une sauvegarde 1.0 | 28 bons, 0 raté |
| Défauts de la relecture rejoués (`relecture`) | 21 bons, 0 raté |
| Sons appelés par le jeu, présents et lisibles | 99 noms, 0 faute |
| Équilibre, 225 parties entre robots sur 9 arènes et 5 modes | héros entre 42 et 56 %, camp gauche 51,6 %, 128 s par partie |
| Brume, 18 parties | premier KO vers 15 s, fin vers 54 s |
| Aventure au robot, adresse 0,55 | deux à douze essais par chapitre, tous gagnables ; le 5 et le 8 adoucis (3 sur 6, 6 sur 12), le 10 est le plus dur (3 sur 8) |
| Relecture indépendante du code | 0 bloquant, 8 majeurs, 17 mineurs, tous traités sauf un laissé volontairement |
| Images relues | menus en 20:9, 21:9 et 4:3, huit nouveaux héros (portraits, tirs, supers), cinq nouvelles arènes, chaque mode, ouverture des trois cosses |

Laissé volontairement : changer la date du téléphone redonne le cadeau du jour. Le bloquer risquerait de priver quelqu'un dont l'horloge était fausse.

## Pas fait
- Aucun essai sur un vrai téléphone : fluidité, chauffe, mémoire, vibrations, encoche.
- Personne n'a écouté les sons ni les musiques, ils n'ont été contrôlés que par mesure.

## Défauts connus
| Défaut | Gravité |
|---|---|
| Image chargée : jusqu'à 220 000 triangles et 350 appels, contre 200 000 et 180 visés. La qualité baisse seule sous 42 images par seconde. | à surveiller |
| APK de 189 Mo, contre 180 visés | mineure |
| Les pieds glissent un peu en course purement latérale | mineure |
| Certains KO traversent un peu le sol | mineure |
| Sylve et Séléné paraissent un peu claires sur le sable du Lagon | mineure |
