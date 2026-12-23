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

## Version 1.2
Demande de Julien : niveau cinéma, pouvoirs et vol plus stylés, immeubles moins cubiques, herbe fine, héros méchants, histoire et dialogues plus forts, Iskar plus imposant.
- Personnages : Iskar refait (armure forgée, pointes, cape simulée `cape.gd`), Bastion, Aster, Volta et soldats repris, Nox ajoutée (masquée puis à visage découvert).
- Pouvoirs : `champ.gd` (lignes de champ, gravats), plans de caméra `Joueur.cine`, mise à terre des héros `Jeu._achever`, dialogues d'entrée `Jeu._presenter`.
- Histoire : Aster coupable de l'effondrement, Lena vivante et devenue Nox, nouveau dernier duel, nouvelle fin. 124 répliques, relues par reconnaissance vocale.
- Ville : `tools/batir.gd`, 18 immeubles et leurs ornements. Véhicules : trois voitures, avec une version légère pour le lointain.
- Végétation : `brins`, `gazon`, `herbe`, squares en ville. Vie : `vie.gd` (oiseaux, feuilles, vapeur).
- Image : étalonnage, grain, flou d'arrière-plan (`FX.flou`), nuit bleue et Voie lactée.

| Décision | Raison |
|---|---|
| Le flou des gros plans est un voile placé derrière le sujet | La lecture de profondeur renvoie du blanc avec ce moteur de rendu |
| Lena survit | La mort définitive rendait la fin plate ; le duel contre son propre pouvoir donne un enjeu |
| Points de vie des héros relevés | Bastion tombait en 13 s face au robot |

| Gravité | Défaut corrigé en 1.2 |
|---|---|
| Grave | TRACER avec un objet porté déjà détruit : erreur de script |
| Grave | Ornements, herbe et troncs noirs (couleur d'instance absente) |
| Moyen | Cape étirée sur 10 m à grande vitesse, puis raide à l'horizontale en courant |
| Moyen | Aster pouvait tomber en 2 s sous une rafale : une part de vie maximale par rafale, qui se recharge |
| Moyen | Plan du météore bouché par les éclats en orbite ; halo des souvenirs qui voilait l'écran de près |
| Moyen | Lena restait sur la place après la fin |
| Moyen | 612 000 triangles dans une rue pleine de voitures, ramenés à 483 000 |
| Mineur | Ciel de nuit noir pur, bouches trop ouvertes en parlant |

### Tests 1.2 (23 décembre 2026)
- Robot en accéléré ×6, partie complète depuis le début : terminée, 540 s, 0 mort. Depuis l'étape 1 : terminée, 532 s, 1 mort. Depuis l'étape 3 : terminée, 132 s, 0 mort. Aucune erreur de script.
- Tactile : 20 vérifications sur 20.
- Duels mesurés : volta 34 à 42 s, cendre 16 à 42 s, bastion 34 à 68 s, aster 48 à 63 s, zénith 81 à 83 s, nox 41 à 51 s.
- Non testé : téléphone réel (fluidité, chauffe), écoute du mixage à l'oreille.

## Version 1.4
Demande de Julien : la course est moche et « fait Golemon », et le personnage tourne en tourbillon quand il boost en vol.
- Course et sprint refaits (`tools/anim/gestes.py`, `course()`). Avant : 8 cm de rebond, talon posé loin devant, bras en retard, mains ouvertes. Maintenant : appui calculé, vitesse au sol constante, 6 cm d'amplitude, bras en phase avec la jambe opposée.
- Vraies mains pour Iskar : trois os par doigt (`doigts()` dans `tools/humans/base.py`), pliés sur leurs jointures par `Perso._mains`. Les autres personnages gardent la main simple.
- Vol : tonneau supprimé, corps limité à 35° de la vue, anneaux et lignes de champ retirés de l'élan.
- Cape : elle pend à la marche au lieu de se dresser, et elle est déjà tombée à l'apparition.
- Caméra : change d'épaule ou monte quand un mur la coince. Lucarnes, corniches et balcons sont solides pour le vol et la caméra (couche 32), pas pour la marche.
- Bruits de pas calés sur le contact du pied.

| Décision | Raison |
|---|---|
| Tonneau retiré, pas réglable | Julien n'en veut pas du tout |
| Poursuite de la trajectoire par le corps abandonnée en vol | Deux élans opposés le faisaient pivoter à 514°/s, encore un tourbillon |
| Doigts complets pour Iskar seul | C'est lui qu'on voit de près ; les autres coûteraient des os pour rien |

### Tests 1.4 (23 décembre 2026)
Robots et tactile joués sur le contenu extrait de l'APK 1.4 livré ; le reste mesuré sur le projet.
- Robot en accéléré ×6, depuis le début : terminée, 439 s, 0 mort. Depuis l'étape 1 : terminée, 492 s, 0 mort. Depuis l'étape 3 : terminée, 148 s, 0 mort. Aucune erreur de script.
- Tactile en 640×360 : 20 sur 20. En 1280×720 sur cette machine sans carte graphique, « le doigt dessine » échoue : à environ 2 images par seconde, le geste dépasse les 6 s allouées et le jeu valide le tracé en cours. C'est aussi l'explication de l'échec isolé noté en 1.3.
- Élan en vol (`arene.tscn -- sortie boost`), avant, droite, gauche, diagonale : inclinaison 14° au plus, pivot 124°/s au plus (514 avant correction), aucun tour.
- Cape, 271 images : 3,7 sommets visibles à travers en moyenne sur 20 697 (7,6 en 1.3), 0 en marche, course et sprint. Pire image : 208, au passage en vol stationnaire.
- Non testé : téléphone réel (fluidité, chauffe), écoute à l'oreille.
## Version 1.3
Demande de Julien : plus de réalisme, belles animations de déplacement, cape propre qui ne rentre pas dans le corps, vol debout qui ne bascule vers l'avant qu'au bout d'un moment, carte moins vide, caméra qui ne se tourne plus toute seule.
- Vol : debout, jambes en pose de vol, bascule à l'horizontale seulement après un moment de vitesse (`perso.gd`, `allonge`). Freinage, décollage et recul ont leur propre geste.
- Allures d'Iskar : marche, course et sprint à lui (`walk_i`, `run_i`, `sprint_i`), penché dans les virages.
- Cape : collisions refaites avec tout le corps, mains comprises ; elle ne se retourne plus sur les épaules, ni en l'air ni à l'impact.
- Caméra : elle ne suit plus que le doigt. Plus de rotation vers les héros, y compris après leur entrée en scène ; un chevron au bord de l'écran les indique. Les plans de caméra sur les pouvoirs sont coupés par défaut, réglage dans les options.
- Carte : `tools/make_champs.py` et `campagne.gd`. 12 hameaux habités, 93 parcelles cultivées, haies, murets, clôtures, pylônes, éoliennes, pompes, phare, voiliers, 760 rochers, dépôts dans les quatre régions. Place de Concorde : fontaines, marché, terrasses, drapeaux. Le métal ajouté se prend comme le reste.
- Adversaires : heaume forgé pour Bastion, vraie capuche doublée pour Cendre, casque du soldat ramené à sa taille.
- Fluidité : façades découpées par quartier, herbe et ornements qui s'allègent seuls si l'appareil peine (`Jeu._detail`).
- Image : vitrines garnies, façades et personnages lisibles à l'ombre, nuit éclairée par la ville, arbres et herbe moins verts fluo.

| Décision | Raison |
|---|---|
| Après l'entrée d'un héros, la vue reste où le joueur l'avait mise | Demande explicite ; le chevron suffit à retrouver l'adversaire |
| Relief et routes inchangés | Les sauvegardes et les missions restent valables |

| Gravité | Défaut corrigé en 1.3 |
|---|---|
| Grave | Cape traversant le corps au décollage |
| Moyen | Mains traversant la cape en sprint : très réduit, reste une fraction de seconde au départ du sprint |
| Moyen | Façades et personnages noirs à l'ombre et de nuit |
| Moyen | Casque de Bastion moulé sur le nez et les oreilles, visible en gros plan ; oreille sous la capuche de Cendre |
| Mineur | Gravats en gros blocs noirs devant la caméra à l'atterrissage |

### Tests 1.3 (23 décembre 2026)
Joués sur le contenu extrait de l'APK 1.3 livré.
- Robot en accéléré ×6, depuis le début : terminée, 551 s, 0 mort. Depuis l'étape 1 : terminée, 509 s, 0 mort. Depuis l'étape 3 : terminée, 142 s, 0 mort. Aucune erreur de script.
- Tactile : 20 vérifications sur 20. Un premier passage lancé en même temps que trois robots avait raté « le doigt dessine » ; réussi deux fois sans cette charge.
- Duels mesurés : volta 33 à 42 s, cendre 16 à 20 s, bastion 24 à 30 s, aster 67 à 78 s, zénith 90 à 100 s, nox 37 à 46 s.
- Cape : sur 271 images, 7,6 sommets du corps visibles à travers en moyenne (267 avant la 1.3), sur 20 697. Au décollage : 0,8.
- Non testé : téléphone réel (fluidité, chauffe), écoute du mixage à l'oreille.

## Limites connues
- Jamais lancé sur un vrai téléphone : fluidité, chauffe et son à l'oreille non vérifiés.
- 1.3 : 456 000 à 581 000 triangles et 307 à 466 appels de dessin en qualité moyenne, sur les quatre vues mesurées.
- 1.2 : 370 000 à 535 000 triangles et 100 à 260 appels de dessin en qualité moyenne (350 000 au plus en 1.1). La résolution 3D baisse seule si l'image ralentit ; sinon, passer en qualité basse.

## Tests (dans `tests/`, exclus de l'APK)
- `robot.tscn -- vitesse étape limite` : joue l'histoire seul.
- `arene.tscn -- sortie scénario n pas [x,z] [heure]` : banc des pouvoirs (accumuler, tracer, cargo, duel_nom, fin_nom, combat_nom, lena, vitrine:objet, budget…).
- `tactile.tscn` : deux pouces, boutons, prises multiples, lancer, tracé au doigt, retour, sauvegarde, reprise, film passé.
- `capture.tscn -- sortie mode n pas attente [script]` : images du jeu.

## Construire l'APK
Clé de signature hors du dépôt. Variables `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER`, `_PASSWORD`, puis
`godot --headless --path iskar --export-release Android build/Iskar.apk`. Sans la même clé, une mise à jour demande de désinstaller le jeu.
Après ajout d'images : `python3 tools/reglages_textures.py`, puis `godot --headless --import`.

## Équilibrage
Vagues ennemies espacées, accalmie après un combat, petits gains réduits quand on est en avance sur l'histoire. Version 1.1 : sur le contenu extrait de l'APK, une partie complète du robot terminée (440 s de jeu, sans mort) et la fin seule terminée (83 s) ; tactile 20 vérifications sur 20 dans le projet. Suites d'histoire verrouillées : une région et un héros tombés dans la même seconde lançaient deux fois la fin.
