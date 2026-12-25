# État des tests, version 3.0

## Fait
| Contrôle | Résultat |
|---|---|
| Parcours complet au doigt (`tactile`), projet puis contenu extrait de l'APK | 71 bons, 0 raté, deux fois |
| Parcours en ligne au doigt, deux jeux complets (`ligne`), projet puis contenu de l'APK | hôte 16 bons, invité 13 bons, 0 raté, deux fois |
| Une partie entière de chaque mode par les menus (`parcours`) | 77 bons, 0 raté |
| Partie partagée sur les 7 modes, réseau abîmé exprès : jusqu'à 150 ms, 8 % de pertes, coupures, départs, écarts provoqués, hôte perdu (`duo`) | 0 raté |
| Vrais jeux reliés par le vrai transport (`reseau`) : direct, relais seul avec 6 % de pertes, partie rapide à trois | mêmes résultats partout |
| Téléphone en veille 30 s en pleine partie, puis retour | mêmes résultats des deux côtés |
| Jeu tué en pleine partie, puis repris | mêmes résultats des deux côtés |
| Coupure de 10 et 14 s au salon | la place est retrouvée sans rien toucher |
| Départ de l'hôte en pleine partie | l'invité finit avec des habitués |
| Paquets faux, abîmés, ou signés au nom d'un autre (`faux`) | 21 bons, 0 raté |
| Économie, dont garantie mythique et reprise d'une ancienne sauvegarde | 31 bons, 0 raté |
| Défauts de la relecture 2.0 rejoués (`relecture`) | 21 bons, 0 raté |
| Sons appelés par le jeu, présents et lisibles | 99 noms, 0 faute |
| Relecture indépendante de la 3.0 | 2 bloquants, 13 majeurs, 10 mineurs, tous traités |
| Équilibre, 450 parties entre robots, 5 modes, 9 arènes | camp gauche 49,3 %, 131 s par partie ; héros entre 39 et 57 %, mythiques entre 47 et 64 %, à cinq points près |
| Images relues | les 13 héros (portraits, tirs, supers, révélation), salon, code, partie avec interface, vols au-dessus des murs |

## Pas fait
- Aucun essai sur un vrai téléphone : fluidité, chauffe, mémoire, vibrations, encoche.
- Aucun essai par un vrai courtier public ni entre deux vrais réseaux : la machine de travail n'y a pas accès. Tout a été essayé avec un courtier local.
- Deux téléphones de versions Android différentes peuvent calculer un sinus autrement au dernier chiffre. C'est prévu et simulé (`duo ... flou`), jamais vu en vrai.
- Personne n'a écouté les sons ni les musiques, ils n'ont été contrôlés que par mesure.

## Défauts connus
| Défaut | Gravité |
|---|---|
| Les courtiers publics sont gratuits et sans garantie. S'ils sont fermés, il reste le même Wi-Fi. | à surveiller |
| Quelqu'un qui a le code peut se faire passer pour l'hôte au moment exact où un ami entre. Ensuite ce n'est plus possible. | mineure |
| Image chargée : au-delà de 200 000 triangles par moments. La qualité baisse seule sous 42 images par seconde. | à surveiller |
| APK de 221 Mo, contre 200 visés : 29 héros en trois tenues | mineure |
| Au KO, certaines pièces traversent un peu le sol | mineure |
| Petites vrilles par instants : chaînes de Fenrir, crête d'Ignis, fouets d'Abysse | mineure |
| Kabuto : la lame passe à côté du fourreau une ou deux images, la main s'écarte un peu de la poignée | mineure |
| Les pieds glissent un peu en course purement latérale | mineure |

Laissé volontairement : changer la date du téléphone redonne le cadeau du jour. Le bloquer risquerait de priver quelqu'un dont l'horloge était fausse.
