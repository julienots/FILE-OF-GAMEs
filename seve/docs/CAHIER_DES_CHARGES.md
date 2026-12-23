# SÈVE : cahier des charges

Demande de Julien (23/12/2026) : « un jeu complet like Brawl Stars mais un autre but, envoie l'APK, mode double ».

## 1. L'idée
Arène 3 contre 3 vue de haut, deux pouces, parties de 3 minutes, héros à collectionner. **Le but n'est pas de tuer ni de garder des gemmes : on fait pousser un arbre.**
La forêt se dessèche. Au centre, une source crache des gouttes de sève. On les ramasse, on les porte (plus on en porte, plus on est lent et plus on brille), on les verse au pied de son arbre. L'arbre grandit pour de vrai à l'écran et le sol verdit autour. Premier arbre en fleur : gagné.

Comparaison honnête : Brawl Stars pour la nervosité et la lisibilité, Zooba pour les animaux, Pokémon Unite pour la livraison. Ce qu'aucun n'a : l'arbre qui pousse, change le terrain et donne des bonus à l'équipe.

## 2. Règles de FLORAISON (mode principal, 3c3)
- Source : 1 goutte toutes les 2,2 s, 1,4 s dans la dernière minute (« la Crue »). Au plus 14 gouttes au sol.
- Cosses : 6 par carte, à casser, 2 gouttes chacune, repoussent en 25 s.
- Portage : 10 gouttes au plus. −2,2 % de vitesse par goutte. À partir de 5 on est visible même dans les hautes herbes.
- Dépôt : être à moins de 3,2 m de son arbre, une goutte toutes les 0,12 s.
- Arbre : graine 0, pousse 8, arbrisseau 20, arbre 36, **en fleur 55 = victoire**.
- Bonus d'équipe : pousse = soin près de l'arbre ; arbrisseau = +8 % de vitesse ; arbre = +12 % de dégâts.
- Vol : chaque tranche de 1500 dégâts sur l'arbre adverse en fait tomber une goutte. On ne perd pas un stade atteint.
- KO : on lâche tout ce qu'on porte. Retour en 4 s, 2 s d'invulnérabilité.
- À 3:00 le plus grand arbre gagne. Égalité : « dernière goutte », le prochain dépôt gagne.

## 3. Autres modes
- **NUIT BLANCHE** (coop 3 contre la nuit) : protéger le vieux chêne contre des vagues de Secs. Boss toutes les 5 vagues. Record sauvegardé.
- **AVENTURE** : 12 chapitres avec dialogues, règles spéciales et boss. Fin : le Grand Sec est le tout premier arbre, celui qu'on a oublié d'arroser. On ne le tue pas, on lui verse 60 gouttes pendant qu'il se débat, et il refleurit.
- **ENTRAÎNEMENT** : apprentissage guidé des commandes, au premier lancement, passable.

## 4. Héros (8, tous originaux). Hauteur 1,5 à 2,1 m, grosse tête, grandes mains, silhouette lisible de haut
| id | Nom | Bête et allure | Attaque | Super |
|---|---|---|---|---|
| braise | Braise | renarde rousse, foulard turquoise, tromblon taillé dans une courge avec un cœur de braise, grosse queue touffue | éventail de 7 braises, courte portée | Traînée : ruée qui enflamme le sol |
| pic | Pic | hérisson bougon, gilet de cuir, dos couvert de longues épines, une épine à la main comme une sagaie | rafale de 5 épines en ligne, longue portée | Roule-boule : roule 2,2 s et rebondit sur les murs |
| mousse | Mousse | ours énorme couvert de mousse et de petits champignons, poings gantés de pierre | deux coups de poing à onde courte | Grondement : étourdit autour + bouclier |
| glouk | Glouk | grosse grenouille ronde, bretelles, seau sur la tête en casque, pipe à bulles géante | bulles en cloche au-dessus des murs | Grand saut : bond et plouf qui ralentit |
| motte | Motte | taupe trapue, casque de mineur avec lampe, énormes griffes roses, lunettes rondes | balayage de griffes au contact | Tunnel : sous terre 2,5 s, ressort en projetant |
| hulotte | Hulotte | chouette élégante, monocle, écharpe, longue sarbacane | plume précise, plus loin = plus fort | Bourrasque : repousse ennemis et gouttes |
| luce | Luce | luciole-scarabée menue, élytres brillants, abdomen lumineux, antennes, lampe-tempête au bout d'un bâton | rayon qui blesse l'ennemi et soigne l'allié | Halo : dôme de soin 4 s |
| aman | Aman | champignon amanite, grand chapeau rouge à points, barbe de lichen, bâton tordu | nuage de spores qui reste | Rejeton : plante une tourelle champignon |

Adversaires (Nuit blanche, Aventure), bois mort, écorce craquelée, lueur orange dans les fentes : `sec_rampant` (petit, à quatre pattes), `sec_cracheur` (échassier maigre qui crache des échardes), `sec_colosse` (gros, bras-massues), boss `grand_sec` (4,5 m, arbre mort qui marche, couronne de branches).

## 5. Direction artistique
« Jouet sculpté dans une forêt vivante ». Formes rondes, pleines, asymétriques, **jamais de blocs carrés**. Matières lisses, dégradés peints, occlusion peinte, contre-jour net. Couleurs franches et chaudes, sol plus calme que les personnages pour la lisibilité. Lumière principale de haut-gauche. Équipe alliée bleu `#35A7FF`, équipe adverse corail `#FF4D5A`, joueur lime `#B8FF3C`, sève or-ambré lumineux `#FFC23A`.
Caméra : perspective, champ 32°, plongée 56°, environ 24 m de large visibles en 20:9, elle suit le joueur et regarde vers −Z. Équipe alliée à gauche (−X), adverse à droite (+X).

Arènes : `clairiere` (été, matin), `automne` (forêt rousse, fin d'après-midi dorée), `marais` (nuit bioluminescente, eau, violet et turquoise), `givre` (neige, matin rose et bleu), `chene` (nuit douce, arène de Nuit blanche, arbre unique au centre).

## 6. Technique
Godot 4.5.1, rendu Compatibility, APK arm64, paysage, hors ligne, aucun paiement, aucune permission réseau. 1 unité = 1 m. Cible : Galaxy A26 (Mali-G68) à 60 i/s. Budget à l'écran : 200 000 triangles, 180 appels de dessin, APK sous 120 Mo. Pas de moteur physique : collisions par champ de distance 2D.
Python/Blender : `/root/bl/bin/python` (bpy 5.3, numpy, scipy, PIL, skimage, soundfile, mido). Godot : `/usr/local/bin/godot`. Rendu hors écran : `xvfb-run -a -s "-screen 0 1600x900x24" godot --path seve ...`.
Code et noms en français. Textures avec mipmaps et compression GPU.

### Contrat PERSOS (`seve/persos/`, `scripts/corps.gd`, `outils/persos/`)
- `persos/<id>.glb` : un seul maillage peau, un matériau, squelette commun (mêmes noms d'os partout), regard vers +Z dans Godot, pieds à y=0. 8 000 à 13 000 triangles par héros, 4 influences max. Textures `persos/<id>_0.webp` (base), `_1`, `_2` (deux habillages vraiment différents), 1024 px.
- `class_name Corps extends Node3D`
  - `static func creer(id: String, habillage := 0) -> Corps`
  - `func allure(vitesse: Vector3, regard: float)` à chaque image : vitesse monde en m/s et angle de visée (rad, 0 = +Z). Jambes dans le sens du déplacement, buste vers la visée, recul géré.
  - `func jouer(nom: String)` : `tir`, `super`, `touche`, `victoire`, `defaite`, `apparition`, `menu`, `depot`
  - `func mourir()`, `func revivre()`
  - `func flash(c: Color, duree := 0.12)`, `func opacite(a: float)`, `func contour(c: Color)` (équipe), `func bouche() -> Vector3` (sortie du tir), `var hauteur: float`
- Animations faites sous Blender avec anticipation, dépassement, retard des oreilles et queues ; pieds sans glissade (`course` calée sur une vitesse documentée).

### Contrat ARÈNES (`seve/decor/`, `data/arenes/`, `scripts/arene.gd`, `outils/decor/`)
- Plans dessinés en texte (`data/arenes/<id>.txt`, environ 40×22 cases, symétriques gauche-droite), murs rendus en rochers, souches, haies aux contours arrondis, jamais en cubes.
- `class_name Arene extends Node3D`
  - `static func creer(id: String) -> Arene`
  - `var taille: Vector2`, `var arbres: Array[Vector3]` ([allié, adverse], un seul pour `chene`), `var source: Vector3`, `var departs: Array` ([[Vector3×3],[Vector3×3]]), `var cosses: Array[Vector3]`, `var entrees: Array[Vector3]` (arrivée des Secs, `chene`)
  - `func mur(p: Vector2) -> float` : distance signée en m au mur le plus proche (positive dehors, bord de carte compris, arbres et source compris) ; `func eau(p) -> float` pareil pour l'eau (bloque les pas, pas les tirs) ; `func herbe(p) -> bool` : hautes herbes. p = (x, z).
  - `func pousse(equipe: int, stade: int, progres: float)` : arbre au stade 0..4 (grandit avec élasticité), sol qui verdit autour ; `func fleurir(equipe)` : grand final ; `func souffrir(equipe)` : l'arbre est frappé
  - `func jet()` : la source crache ; `func pietiner(positions: PackedVector3Array)` : herbe couchée
  - lumière, ciel, ambiance, particules, eau animée compris.
- Modèles partagés : `decor/goutte.glb` (0,45 m, lumineuse), `decor/cosse.glb` (0,9 m), `decor/rejeton.glb` (tourelle champignon d'Aman, 1 m).

### Contrat SON (`seve/son/`, `scripts/son.gd` autoload `Son`, `outils/son/`)
- `Son.jouer(nom, pos = null, volume_db = 0.0, hauteur = 1.0)` : lecteurs en réserve, variation légère, atténuation selon la distance à `Son.oreille: Vector3`, limite de voix.
- `Son.musique(nom)` fondu enchaîné, boucle propre ; `Son.tension(0..1)` : couche de percussions en plus ; `Son.ambiance(id_arene)` ; `Son.volumes(musique, effets)` 0..1.
- Musiques jouées par de vrais instruments échantillonnés (FluidR3, licence MIT), composées pour le jeu : `menu`, `combat_a`, `combat_b`, `nuit`, `boss`, `final` (fin de l'Aventure), jingles `victoire`, `defaite`, `egalite`.
- Effets : par héros `<id>_tir`, `<id>_super`, `<id>_voix_ko`, `<id>_voix_joie`, `<id>_voix_super`, `<id>_voix_choix` ; `impact`, `impact_mur`, `ko`, `retour`, `goutte_prise`, `goutte_depot`, `goutte_tombe`, `source_jet`, `cosse_casse`, `arbre_stade`, `arbre_fleur`, `arbre_coup`, `soin`, `bouclier`, `explosion`, `super_pret`, `sans_munition`, `pas_herbe`, `herbe_entree`, `compte`, `partez`, `crue`, `dix_secondes`, `sec_rampant_*`, `sec_cracheur_*`, `sec_colosse_*`, `grand_sec_*` (`cri`, `attaque`, `ko`), `vague`, `ui_clic`, `ui_retour`, `ui_onglet`, `ui_achat`, `ui_refus`, `ui_deblocage`, `ui_petales`, `ui_compteur`, `texte`.

### Contrat JEU (`scripts/`, `ui/`, `tests/`) : combat, IA, effets, interface, sauvegarde, aventure, tests, export.

## 7. Progression (hors ligne, sans argent réel)
Pétales gagnés ou perdus par héros. Chemin des saisons : récompenses à paliers (héros, habillages, graines). Graines : niveaux de héros (1 à 9, +5 % par niveau) et habillages. Trois quêtes par jour. L'IA adverse suit le niveau en pétales.

## 8. Ressenti
Tir : recul du corps, éclair, trace, impact, chiffre de dégâts, secousse dosée, vibration courte. Visée au pouce droit avec forme de portée au sol, appui bref = visée automatique. Munitions : 3, recharge visible. Super au bouton jaune, chargé en touchant. KO : ralenti bref et gerbe de feuilles. Dépôt : gouttes qui volent une par une avec une note qui monte.

## 9. Qualité : rien ne sort sans
1. Test de tous les scripts, robot jouant les trois modes jusqu'au bout, zéro erreur.
2. Test tactile à deux doigts, retour Android, mise en pause, sauvegarde abîmée.
3. Équilibrage mesuré par parties simulées : aucun héros sous 42 % ni au-dessus de 58 %, côtés gauche et droit à égalité.
4. Images relues une par une : chaque héros sous plusieurs angles, chaque arène, chaque écran en 16:9 et 20:9.
5. Relecture contradictoire par un agent indépendant.
6. Contenu de l'APK final vérifié, et test sur téléphone si possible.
