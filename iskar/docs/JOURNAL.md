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

## Limites connues
- Jamais lancé sur un vrai téléphone : fluidité, chauffe et son à l'oreille non vérifiés.
- Environ 300 000 triangles au plus chargé ; la qualité s'ajuste seule si l'image ralentit.

## Tests (dans `tests/`, exclus de l'APK)
- `robot.tscn -- vitesse étape limite` : joue l'histoire seul.
- `tactile.tscn` : deux pouces, boutons, retour, sauvegarde, reprise, film passé.
- `capture.tscn -- sortie mode n pas attente [script]` : images du jeu.

## Construire l'APK
Clé de signature hors du dépôt. Variables `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER`, `_PASSWORD`, puis
`godot --headless --path iskar --export-release Android build/Iskar.apk`. Sans la même clé, une mise à jour demande de désinstaller le jeu.
Après ajout d'images : `python3 tools/reglages_textures.py`, puis `godot --headless --import`.

## Équilibrage
Vagues ennemies espacées, accalmie après un combat, petits gains réduits quand on est en avance sur l'histoire. Trois parties complètes du robot sur la version finale : 468 à 522 s de jeu, terminées sans erreur. Suites d'histoire verrouillées : une région et un héros tombés dans la même seconde lançaient deux fois la fin.
