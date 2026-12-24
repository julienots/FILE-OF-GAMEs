# Avant l'œuf : la suite, chapitres 4 à 8

Demande du développeur, le 2026-12-23 : « Continue, fais le jeu complet ». Ce document complète `CAHIER_DES_CHARGES.md` et fait foi pour la version 1.0.

## 1. Le ton
Réaliste, inquiétant, avec un humour sec : c'est une poule, et personne n'y croit. Phrases courtes. Aucune formule creuse, aucun emoji. Rien de cubique : arêtes usées, toits qui penchent, formes qui ont vécu.
Époque : une France de 1960 environ. Voitures rondes, tuiles, lignes électriques, chars et hélicoptères de ce temps-là. Aucune marque, aucun vrai lieu, aucune vraie personne.
Violence suggérée : pas de membres, pas de tripes. Les gens courent, puis il n'y a plus personne. Un chapeau, une chaussure, un silence.
Les yeux : noirs à la ferme, rouges dans les champs, le ciel et la ville, blancs à la fin.

## 2. Les étapes (à la suite des 17 premières)
| Étape | Chapitre affiché | Ce que fait le joueur | Réussite |
|---|---|---|---|
| 17 `il_compte` | 4. Le fermier | Il a compté. Il fouille la cour avec sa lanterne et son fusil. Rester dans le noir, casser trois lampes. | Trois lampes cassées |
| 18 `dans_le_noir` | 4 | Il n'a plus que sa lanterne. L'approcher par-derrière. | L'ombre sur le mur, puis plus rien |
| 19 `personne_ne_compte` | 4 | L'aube. Le poulailler ouvert. Bulle demande s'il va revenir. Choisir : la laisser, ou non. | Le choix |
| 20 `les_ailes` | 5. L'envol | Prendre son élan, battre, tomber, recommencer. Puis rester en l'air. | 12 secondes de vol |
| 21 `la_route` | 5 | Suivre les oies au-dessus des champs, la nuit tombe, une lueur à l'horizon. | La lueur |
| 22 `le_village` | 6. La ville | Se poser. Avaler ce qui tient dans le bec, grandir. | 4 m |
| 23 `les_faubourgs` | 6 | Voitures, arbres, maisons. La police, puis l'armée. | 14 m |
| 24 `la_capitale` | 6 | Immeubles, cathédrale, chars, avions. | 45 m |
| 25 `la_tour` | 6 | La grande tour, ses six jambes, et tout ce qui vole. | La tour est tombée |
| 26 `la_coquille` | 7. La Terre | La Terre est ronde, elle a une coquille. Toquer là où elle cède, sous les missiles. | Elle s'ouvre |
| 27 `le_jaune` | 7 | Dedans, il y a un jaune. Le boire. | Avalé |
| 28 `les_grains` | 8. La fin de tout | Lune, planètes, astéroïdes : des grains. | Tous picorés |
| 29 `le_soleil` | 8 | Passer entre les éruptions, ouvrir la gueule assez grand. | Il fait noir |
| 30 `les_etoiles` | 8 | Douze galaxies, une par une. Les autres comprennent. Puis la dernière étoile. | Zéro étoile |
| 31 `qui_etait_la` | 8 | Quelque chose ouvre un œil. C'est le sien. Couver, pondre. | L'œuf |
| 32 `avant_l_oeuf` | Fin | Dans la coquille, un cœur bat. Générique. | Retour au titre |

Après la fin, le menu « Chapitres » permet de rejouer chaque chapitre atteint.

## 3. Règles de jeu communes
- Commandes identiques du début à la fin : manche à gauche, vue au glissé à droite, bouton d'action, gratter, battre, crier. Leur sens grandit avec elle : picorer devient avaler une voiture, puis une Lune.
- Elle ne meurt jamais pour de bon : un échec ramène quelques secondes en arrière.
- Chaque étape se recrée seule, pour reprendre n'importe où.

## 4. Lots et contrats
Chaque lot vit dans ses dossiers et n'écrit nulle part ailleurs. Mètres, Y vers le haut, -Z devant. Budget à l'écran, niveau moyen : 250 000 triangles et 200 appels au plus, poule comprise (35 000). Textures de 1024 (2048 pour la Terre), JPG ou WebP avec mipmaps. Rendu GL Compatibility : ni compute, ni SSR, ni volumétrie, ni decals.

### Ville : `ville/`, `matieres_ville/`, `outils/ville/`
`ville/ville.gd` (Node3D). Le jeu l'ajoute à l'arbre à la place de `monde`, `ciel` (groupe « ciel ») reste.
- `pret: bool`, `progres: float`, `qualite(0..3)`, `hauteur(x, z) -> float`, `sol(x, z) -> String`, `LIEUX` et `lieu(nom)`.
- `cible: Node3D` (la poule), `taille: float` (sa hauteur en mètres, tenue à jour par le jeu).
- `mange(p, r, force, bouche: Callable) -> Dictionary` : tout ce qui est à moins de r de p et dont la taille est inférieure à `force` part vers `bouche.call()` (petit) ou s'effondre (grand). Retour : `{"gens", "voitures", "arbres", "maisons", "immeubles", "volume"}`.
- `ecrase(p, r, force) -> Dictionary` : un pas. `souffle(p, dir, r, force)` : un battement d'ailes. `cri(p, r)` : un rugissement, vitres et panique.
- `proche(p, force, genre := "")` : le point du prochain morceau intéressant, ou null. `reste(zone) -> float` : 1 intact, 0 rasé.
- `alerte(n)` : 0 rien, 1 police, 2 soldats et chars, 3 hélicoptères et avions. Ils visent `cible`. `frappe(p, r)` : un coup de bec ou de gueule contre eux.
- Signaux : `avale(genre, p)`, `tombe(p, hauteur)`, `tir(de, vers, genre)`, `touche(force)`, `explose(p, r)`.
- Collisions : couche 1 pour le sol et les bâtiments debout.

### Cosmos : `cosmos/`, `matieres_cosmos/`, `outils/cosmos/`
`cosmos/terre.gd`, `cosmos/espace.gd`, `cosmos/vide.gd` : trois Node3D autonomes, avec leur propre WorldEnvironment et leurs lumières. Le jeu retire `ciel` et `monde` de l'arbre.
- Commun : `pret`, `progres`, `qualite(0..3)`, `bouche: Callable` (point du monde où tout s'engouffre).
- `terre.gd` : globe de rayon 100. `coup(dir, force) -> float` casse la croûte à cet endroit et rend l'avancement 0..1 ; `faible() -> Vector3` : direction du prochain point fragile ; `avancement`; `salve(n)` : missiles qui montent vers `cible: Node3D`, signal `touche(force)` ; `ouvre(t)` : la coquille s'écarte, le jaune apparaît ; `boit(x)` : 0 plein, 1 bu.
- `espace.gd` : `astres: Array[Dictionary]` `{"nom", "noeud", "rayon", "avale"}` ; `avale(i, t)` : l'astre s'étire et entre dans `bouche` ; `soleil: Node3D`, `eruption()` prévient 1,5 s avant, signal `touche(force)` ; `avale_soleil(x)` 0..1.
- `vide.gd` : `galaxies: Array[Dictionary]` pareil ; `eteint(x)` 0 ciel plein, 1 noir ; `derniere: Node3D` (dernière étoile) ; `oeil(x)` 0..1 : l'œil immense s'ouvre ; `oeuf: Node3D` et `naissance(x)` 0..1 : l'univers dans l'œuf.

### Son : `son/`, `scripts/son.gd`, `outils/gen_sons.py`, `outils/sources_sons.py`
Mêmes appels qu'avant, noms ajoutés selon la liste du lot.

### Le jeu : le reste
Fermier, vol, monstre, caméra géante, interface, récit, sauvegarde, chapitres, robot de test, export.

## 5. Vérification
Le robot joue les 33 étapes, d'un seul trait et étape par étape. Captures relues à l'œil pour chaque étape. Grille `qualite-jeu-mobile`. Rien n'est déclaré testé sans l'avoir été ; la fluidité se mesure sur le téléphone du développeur.
