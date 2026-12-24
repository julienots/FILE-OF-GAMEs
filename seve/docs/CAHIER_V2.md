# SÈVE 2.0 « Le Réveil » : cahier des charges

Demande de Julien (24/12/2026) : nouvelles cartes, 4 ou 5 nouveaux modes, plus de contenu dans l'interface et dans le jeu, nouveaux personnages dont des légendaires, un passe, des box à ouvrir, une nouvelle monnaie, 4 ou 5 nouvelles musiques qui s'enchaînent, un jeu plus vivant avec des interactions, et des IA qui se comportent comme de vrais joueurs.

Rien de la 1.0 ne se perd : une sauvegarde 1.0 s'ouvre en 2.0 avec tout son contenu. Le cahier 1.0 reste valable (direction artistique, technique, contrats). Jamais d'argent réel, nulle part.

## 1. Modes (7 au total)
| id | Nom | Règle | Fin |
|---|---|---|---|
| floraison, nuit | inchangés | | |
| noix | La Noix d'or | 3c3. Une grosse noix au centre. On la ramasse en marchant dessus, on ne tire plus tant qu'on la porte, on la lance au bouton de tir. La noix dans l'arbre adverse = un but, l'arbre fleurit d'un stade. | 3 buts, ou le plus de buts à 2:30, puis but en or |
| escargot | L'Escargot | 3c3. Un escargot géant et affamé au centre. Il avance vers l'arbre adverse quand ton équipe est la plus nombreuse à côté. | arrivé à un arbre il le mange ; sinon le plus loin à 2:30 |
| cercle | Le Cercle de lune | 3c3. Tenir le cercle de lumière, qui se déplace toutes les 30 s. | 100 % |
| couronnes | Les Couronnes | 3c3. Chacun porte 1 couronne (5 au plus sur une tête). Un KO fait tomber celles de la victime, il faut les ramasser. | couronnes prises à l'autre camp à 2:00 |
| brume | La Brume | 6 joueurs, chacun pour soi, une vie. La brume se referme. Cosses = fruits de force. | dernier debout |

## 2. Héros (8 nouveaux, 16 au total)
Raretés : commun, rare, épique, légendaire. Même squelette, mêmes noms d'animations, mêmes budgets que la 1.0 (8 000 à 13 000 triangles, 3 habillages vraiment différents en 1024 px).
| id | Nom | Rareté | Bête et allure | Attaque | Super |
|---|---|---|---|---|---|
| noisette | Noisette | rare | écureuille artificière, lunettes d'aviatrice, grosse queue en panache, sacoche pleine de noisettes à mèche | lance deux noisettes qui ricochent sur les murs | Averse : sac vidé vers le ciel, huit noisettes tombent sur la zone |
| nacre | Nacre | rare | loutre surfeuse, conque géante tenue comme un canon, collier de coquillages, planche dans le dos | jet de six gouttes serrées | Déferlante : une vague qui traverse et emporte |
| suie | Suie | épique | corneille voleuse, cape effilochée, masque, dagues-plumes, bijoux volés à la ceinture | trois dagues, plus fortes dans le dos | Ombre : invisible et rapide 4 s, le coup suivant fait double et vole la sève |
| tisse | Tisse | épique | araignée couturière, quatre pattes fines dans le dos, chignon piqué d'aiguilles, ruban de couturière, grande aiguille | aiguille qui ralentit | Cocon : attrape le premier touché, l'emballe et le ramène |
| sylve | Sylve | légendaire | cerf-esprit de la forêt, bois immenses où poussent des feuilles lumineuses, cape de lierre, lance de bois vivant | trois traits de lumière qui cherchent un peu leur cible | Racines : une ligne de racines qui jaillit et immobilise |
| orage | Orage | légendaire | lynx femelle de la tempête, pelage bleu nuit, moustaches et touffes d'oreilles en éclairs, écharpe de nuages, tambour de foudre | arc électrique qui saute sur deux voisins | Coup de foudre : disparaît et frappe où elle réapparaît |
| brasero | Brasero | légendaire | dragonnet joufflu, petites ailes, cornes de braise, écailles sombres fendues de lave, collier de chaudron | souffle de feu continu en cône, qui brûle | Météore : s'envole et s'écrase en laissant un cratère de feu |
| selene | Séléné | légendaire | reine papillon de lune, grandes ailes vert pâle à ocelles, couronne en croissant, robe de poudre, sceptre | deux orbes de lune qui partent et reviennent | Éclipse : dôme de nuit où l'ennemi et ses tirs ralentissent |

## 3. Cartes (5 nouvelles, 9 en rotation)
`verger` (cerisiers en fleur, printemps, pluie de pétales roses, ruisseau), `ruines` (temple englouti par la jungle, dalles, statues moussues, lianes, lumière verte et dorée), `canyon` (terre ocre, cactus, arches de roche, ombres longues), `cendres` (forêt brûlée, coulées de lave à la place de l'eau, braises volantes, pousses vertes qui percent), `lagon` (plage, palmiers, eau turquoise, coquillages, étoiles de mer).
Objets de carte sur toutes les cartes sauf `chene` : **champignons-ressorts** (on saute par-dessus un mur) et **terriers** (on entre d'un côté, on sort de l'autre).

## 4. Vie
- Faune : papillons, lapins, oiseaux, libellules, poissons selon la carte. Ils fuient quand on approche ou quand ça tire.
- Fruits qui poussent en partie : vitesse, force, bouclier.
- Émotes pour tout le monde, bulles de réplique, danses de victoire.
- Accueil : le héros réagit quand on le touche, les autres héros possédés vivent autour (assis, discutent, passent), la faune aussi.

## 5. Des bots qui se comportent comme des gens
- 40 habitués fixes : pseudo, titre, héros favoris, niveau, caractère, façon d'écrire. Ils se souviennent de toi (parties ensemble, qui a gagné), progressent d'un jour à l'autre, ont leur place au classement de la forêt.
- Caractères : fonceur, prudent, voleur, protecteur, collectionneur, chasseur, farceur, débutant. Ils changent les buts, les prises de risque, les émotes.
- Gestes humains : temps de réaction, visée qui se corrige, petits pas d'esquive, hésitations, erreurs, tir gardé quand il reste une munition, embuscade dans l'herbe, vérification des buissons, agacement après deux KO de suite, fête après un beau coup, entraide.
- Honnêteté : l'interface parle d'« habitués de la forêt », jamais de joueurs en ligne.

## 6. Économie (sans argent réel)
- Graines (existantes), **Ambre** (nouvelle, plus rare), pétales (rang), points de saison.
- **Cosses surprises** : Cosse, Grosse cosse, Cosse royale. Chances affichées, garantie d'un légendaire au bout d'un nombre fixe de cosses royales, doublon remboursé en ambre.
- **Passe de saison** : 30 paliers par mois, voie libre et voie d'or ouverte avec de l'ambre gagné en jouant.
- Boutique du jour, cadeau quotidien, succès, profil, classement, journal de la forêt.

## 7. Musiques
Cinq nouvelles, qui s'enchaînent en fondu avec les anciennes, au menu comme en partie.

## 8. Contrats entre chantiers
### PERSOS (`persos/`, `outils/persos/<id>.py`, clés ajoutées à `persos/fiches.json`)
Contrat 1.0. Animations : `attente, course, tir, touche, depot, super, apparition, victoire, defaite, menu, ko`, plus `super_boucle` et `super_fin` pour `brasero` (vol) et **une danse `emote` de 1,6 à 2,4 s pour chacun des 16 héros** (les 8 anciens compris), en boucle propre. Os `canon` = sortie du tir. Un légendaire doit se reconnaître tout de suite : silhouette plus riche, matières lumineuses (masque d'émission s'il existe), pièces souples animées par ressorts.
### ARÈNES (`decor/`, `data/arenes/`, `scripts/arene.gd`, `outils/decor/`)
Contrat 1.0 plus : `var ressorts: Array` de `{"de": Vector2, "vers": Vector2}` (2 à 4, symétriques, passent au-dessus d'un mur, 4 à 7 m), `var terriers: Array` de `[Vector2, Vector2]` (une paire), `var solos: Array[Vector3]` (6 départs répartis sur le pourtour, au moins 7 m entre eux). Les cases visées sont libres (mur > 0,8 m).
### OBJETS ET FAUNE (`objets/`, `scripts/faune.gd`, `scripts/objet.gd`, `outils/objets/`)
- `class_name Objet extends Node3D` : `static func creer(nom) -> Objet`, `func jouer(anim)`, noms : `escargot` (1,9 m de haut, coquille peinte ; `attente`, `marche`, `mange`, `peur`), `noix` (0,8 m, dorée), `ressort` (champignon ; `attente`, `rebond`), `terrier`, `fruit_vitesse`, `fruit_force`, `fruit_bouclier`, `couronne`, `coffre_0`, `coffre_1`, `coffre_2` (cosse, grosse cosse, cosse royale ; `attente`, `secoue`, `ouverture` tenue ouverte à la fin, os ou nœud `coeur` d'où sort la lumière).
- `class_name Faune extends Node3D` : `static func creer(id_arene: String, arene: Arene) -> Faune`, `func bouge(dt: float, gens: PackedVector3Array)`, `func bruit(p: Vector3, force: float)` (un tir ou un choc : les bêtes proches fuient). Budget : 12 000 triangles et 12 appels au total.
### SON (`son/`, `scripts/son.gd`)
Contrat 1.0 plus : musiques `menu_b`, `menu_c`, `combat_c`, `combat_d`, `combat_e` (avec leur `_tension`), `Son.liste(noms: Array)` qui enchaîne les pistes en fondu sans reprendre deux fois la même, `Son.titre(nom) -> String`, signal `piste(nom)`. Sons des 8 héros (mêmes suffixes), des modes, des cosses surprises, des émotes, de la faune et des objets.
### JEU : le reste, fait par le chef d'orchestre.

## 9. Qualité
Les mêmes contrôles que la 1.0, sur 16 héros, 10 cartes et 7 modes, plus la reprise d'une sauvegarde 1.0. APK visé sous 180 Mo.
