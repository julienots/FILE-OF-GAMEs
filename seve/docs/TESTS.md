# État des tests, version 1.0

## Fait
| Contrôle | Résultat |
|---|---|
| Parcours complet au doigt (`tactile`) sur le projet | 65 bons, 0 raté |
| Le même parcours sur le contenu extrait de l'APK, sans écran, sous Linux | 65 bons, 0 raté |
| Équilibre, 144 parties entre robots | héros entre 42 et 58 %, camp gauche 48,6 %, 135 s par partie |
| Aventure au robot, adresse 0,55 | chaque chapitre a été gagné au moins une fois sur deux au dernier passage |
| Relecture indépendante du code | 2 bloquants, 7 majeurs, 9 mineurs trouvés |
| Images relues | menus, cinq arènes, supers, leçon, victoire, fin de l'aventure |

Les chapitres 4 et 5 n'ont pas été rejoués après les derniers réglages des héros.

## Suite de la relecture
Bloquants et majeurs : tous corrigés. Rejoués par `tactile` : boucle de menu après un chapitre, pause pendant le voile, pouce posé pendant le décompte, nuit abandonnée, gains enregistrés dès la fin.
Corrigés sans test dédié : mémoire des polices (non remesurée), Bourrasque de Hulotte, propriétaire du Rejeton, changement de taille d'écran pendant une récompense.
Mineurs : tous corrigés, sauf un laissé volontairement. Changer la date du téléphone redonne des quêtes. Le bloquer risquerait de priver de quêtes quelqu'un dont l'horloge était fausse.

## Pas fait
- Aucun essai sur un vrai téléphone : fluidité, chauffe, mémoire, vibrations, encoche.
- Personne n'a écouté les sons, ils n'ont été contrôlés que par mesure.

## Défauts connus
| Défaut | Gravité |
|---|---|
| Image chargée : jusqu'à 310 000 triangles et 280 appels, contre 200 000 et 180 visés. La qualité baisse seule sous 42 images par seconde. | à surveiller |
| APK de 122,6 Mo, contre 120 visés | mineure |
| Les pieds glissent un peu en course purement latérale | mineure |
| La lanterne de Luce passe devant son visage sous certains angles | mineure |
