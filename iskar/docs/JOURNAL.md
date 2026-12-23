# Journal

## Décisions
- Personnage original (Iskar), pas Magneto ; équipe originale (le Zénith), pas les Avengers. Un APK avec ces noms ne serait pas distribuable.
- Projet rangé dans `iskar/`, indépendant de THE THING IN THE WOODS.
- Godot 4.5.1, rendu Compatibility : le plus large choix de téléphones.
- Aucun service payant utilisé.
- Monde : une île-planète stylisée de 2 km avec cinq régions, pas la Terre à l'échelle.
- Bataille finale : le monument de Concorde est masqué, il bouchait la caméra.

## Défauts trouvés et corrigés le 23/12
| Gravité | Défaut |
|---|---|
| Bloquant | Caméra au pouce inactive : `elif` rattaché au mauvais `if` en ligne |
| Grave | Dégâts de zone (météore, explosions) jamais appliqués aux ennemis, même cause |
| Grave | Foudre de Volta sans effet sur le joueur, patrouilles et passants figés, même cause |
| Grave | Relief de l'eau en R32F filtré : non géré par beaucoup de GPU mobiles, passé en R16F |
| Moyen | Textures sans mipmaps ni compression GPU ; mémoire et scintillement |
| Moyen | Pendant l'évasion, le viseur accrochait le relais intouchable |
| Moyen | Train hors cadre, Vael chauve, mine trop sombre dans le film |
| Mineur | Erreurs quand on passe le film |

## Version 1.1
**Demandé** : modèles, mouvements et mondes plus réalistes ; pouvoirs plus précis et plus forts ; course bras libres ; caméra proche ; mini-film refait ; tout métal saisissable, le lourd plus dur, la poigne qui progresse ; plusieurs objets autour de soi ; un bout de métal guidé au doigt au ralenti.

**Fait**
- Personnages, tenues et captures de mouvement refaits ; caméra plus proche.
- `metal.gd` : lampadaires, voitures garées, conteneurs, grues, cuves, cheminées, cargos… restent dans le décor tant qu'on ne les prend pas, puis deviennent de vrais corps physiques. Effort proportionnel au poids, amélioration « Poigne », rangs de maîtrise.
- EMPRISE ajoute un objet à l'orbite, LANCER en envoie un (maintenu : tout part), TRACER ralentit le temps et suit le doigt (`fil.gd`).
- Monde : matières photographiques, façades en relief avec intérieurs, ciels photo, arbres et herbe, mobilier de rue.
- Mini-film : pièce qui flotte, intérieur du wagon, séparation, effondrement, cri, clou.

| Gravité | Défaut corrigé en 1.1 |
|---|---|
| Grave | Objet du décor trop lourd : saisi malgré le refus, erreur de script (`return` rattaché au `if` voisin) |
| Grave | Tour de Vael : une météorite ratée imposait 40 s d'attente |
| Moyen | Bords de route en escalier (distance arrondie sur 8 bits) |
| Moyen | Pendant les films, le ciel ne suivait pas la caméra |
| Mineur | Herbe sans ombre, trop pâle ; fenêtres allumées en plein jour |

## Limites connues
- Jamais lancé sur un vrai téléphone : fluidité, chauffe et son à l'oreille non vérifiés.
- 190 000 à 350 000 triangles selon le lieu, davantage dans certaines vues du village (434 000 mesurés) ; la qualité s'ajuste seule si l'image ralentit.

## Tests (dans `tests/`, exclus de l'APK)
- `robot.tscn -- vitesse étape limite` : joue l'histoire seul.
- `arene.tscn -- sortie scénario n pas [x,z] [heure]` : banc des pouvoirs (accumuler, tracer, cargo…).
- `tactile.tscn` : deux pouces, boutons, prises multiples, lancer, tracé au doigt, retour, sauvegarde, reprise, film passé.
- `capture.tscn -- sortie mode n pas attente [script]` : images du jeu.

## Construire l'APK
Clé de signature hors du dépôt. Variables `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER`, `_PASSWORD`, puis
`godot --headless --path iskar --export-release Android build/Iskar.apk`. Sans la même clé, une mise à jour demande de désinstaller le jeu.
Après ajout d'images : `python3 tools/reglages_textures.py`, puis `godot --headless --import`.

## Équilibrage
Vagues ennemies espacées, accalmie après un combat, petits gains réduits quand on est en avance sur l'histoire. Version 1.1 : sur le contenu extrait de l'APK, une partie complète du robot terminée (440 s de jeu, sans mort) et la fin seule terminée (83 s) ; tactile 20 vérifications sur 20 dans le projet. Suites d'histoire verrouillées : une région et un héros tombés dans la même seconde lançaient deux fois la fin.
