# Avant l'œuf : cahier des charges

OUI du développeur le 2026-12-23 (« Go le jeu »), avec une consigne en plus : **paysage**.

## 1. Le jeu
3D réaliste, troisième personne, Android paysage, hors ligne, sans publicité ni achat. On vit la vie d'une poule de l'œuf au monstre.
Toute la demande du développeur et le lore sont dans `FICHE.md`.

## 2. Chapitres
| N° | Chapitre | Ce que le joueur fait | Réussite |
|---|---|---|---|
| 1 | L'œuf | Film joué de l'intérieur : cœur, voix, lumière rouge. Coups de bec là où l'on touche. | La coquille cède |
| 2 | La basse-cour | Poussin : suivre la mère, picorer, gratter. Puis poule : bain de poussière, rang, ponte, perchoir. | Première nuit perchée |
| 3 | La graine noire | La nuit, quelque chose bat sous le poulailler. Ramper, gratter, avaler. | La graine est mangée |
| 4 | La nuit du renard | Il entre par le trou de la clôture et saisit une collègue. La mâchoire surgit. | Le renard est mangé |
| 5 | Le fermier | Il cherche le coupable. Il entre la nuit avec sa lanterne. | Hors-champ, ombres et sons |
| 6 | Les grands champs | Monde ouvert : proies, renards qui fuient, graines noires, mues. | Taille suffisante |
| 7 | L'envol | Vol, village, ville, foule, armée. | La ville est vide |
| 8 | La fin de tout | Terre, Lune, Soleil, étoiles. Puis l'œuf. | Retour au plan 1 |

Livraison 0.1 : chapitres 1 à 4, puis promenade libre. Livraison 1.0 : tous les chapitres, de l’œuf à l’œuf (détail des étapes 17 à 32 dans SUITE.md).

## 3. Repère commun
- Mètres, Y vers le haut, +X est, -Z nord. Les personnages regardent vers **-Z**.
- Couches physiques : 1 décor, 2 poule joueuse, 3 autres bêtes et humains.
- Poule joueuse : capsule rayon 0,13 m, hauteur 0,42 m. Poussin : hauteur 0,12 m.
- Poulailler en (0, 0), façade et trappe vers +Z (sud). Intérieur praticable de 6 x 4 m. Plancher sur piles : on rampe dessous (0,55 m libres).
- Enclos grillagé 26 x 20 m autour. Trou du renard au coin nord-ouest.
- Ferme en (34, -8), grange en (20, -38), cour entre les deux. Blé à l'ouest, prés à l'est, forêt au nord, étang en (-70, 90), chemin vers le sud.

## 4. Découpage
| Lot | Dossiers | Contrat |
|---|---|---|
| Monde | `monde/`, `matieres/`, `outils/blender/batiments.py` | `monde/monde.gd`, `monde/ciel.gd` |
| Renard | `modeles/renard*`, `outils/blender/renard.py` | `scripts/renard_corps.gd` |
| Son | `son/`, `outils/gen_sons.py` | `scripts/son.gd` (singleton `Son`) |
| Poule, film, jeu, interface, export | le reste | `scripts/*.gd` |

Personne n'écrit hors de son lot. Un besoin chez un autre se signale dans le rapport.

## 5. Budget téléphone
Rendu GL Compatibility. Moins de 300 000 triangles et 250 appels de dessin à l'écran. Textures 1024 au plus, en JPG ou WebP, avec mipmaps. Une lumière directionnelle avec ombre, quatre lumières ponctuelles au plus sans ombre. APK sous 250 Mo. Réglage de qualité automatique.

## 6. Direction artistique
Réaliste, chaud à l'aube, inquiétant la nuit. Interface : Caprasimo pour les titres, Figtree pour le texte, formes rondes, cinq couleurs de la fiche, aucune icône emoji.

## 7. Réaliste, concrètement
- La tête d'une poule qui marche reste fixe dans l'espace puis se projette en avant : c'est animé ainsi.
- Pattes posées au sol par cinématique inverse, aucun glissement.
- Plumes en vraies nappes de plumes, pas une texture peinte sur un ballon.
- Vision : très large sur les côtés, faible la nuit.

## 8. Vérification avant livraison
Grille du skill `qualite-jeu-mobile`, robot qui joue la partie entière, captures relues à l'œil, reprise de sauvegarde, trois formats d'écran paysage (16:9, 19,5:9, 20:9). La fluidité réelle se mesure sur le téléphone du développeur.
