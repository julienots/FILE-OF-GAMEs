# THOR — LE DERNIER TONNERRE : cahier des charges

Jeu Android 3D, paysage, tactile, hors ligne, en français. Godot 4.5.1, rendu Compatibility, arm64. Appareil visé : Samsung A26 (Mali-G68). Projet autonome dans `thor/`.

## Prompt de travail
> Fais un jeu où l'on est déjà un dieu, et où l'on a quand même peur. Chaque coup pèse. Chaque transformation change le corps, le ciel, le son et les règles, pas seulement la couleur. Le décor garde les traces : cratères, murs tombés, sol brûlé. Le noir n'est jamais vide. Rien de cubique, rien de générique, aucun texte creux. Compare chaque écran à un jeu de console récent et corrige ce qui jure. Joue-le toi-même avec un robot, regarde les images, corrige, recommence. N'annonce que ce qui a tourné.

## Direction
- Palette : bleu nuit, pierre mouillée, neige sale, or usé. La lumière vient des éclairs, des braises et du héros.
- Peur : son, attente, échelle. Pas de sursaut gratuit. CELUI QUI REGARDE apparaît, imite, se trompe un peu.
- Retournement : la Völva qui guide le joueur depuis le début est CELUI QUI REGARDE (chapitre 5).

## Monde
| Carte | Zones | Mécanique | Boss | Gain |
|---|---|---|---|---|
| `monde` 2560 m, relief continu | Ruines d'Asgard | ruine destructible, métal conducteur | Heimdall, le Veilleur crevé | forme 2 |
| | Forêt des pendus | ennemis invisibles, la foudre les révèle | La Mère des Pendus | œil d'Odin |
| | Montagnes des géants | blizzard, colosses, rochers à lancer | Hrungnir | forme 3 |
| | Royaume des morts, océan | l'eau conduit la foudre | Jörmungandr | clé des racines |
| `racines` 640 m, sol et plafond | Profondeurs d'Yggdrasil | noir, ennemis au plafond | Níðhöggr | forme 4 |
| `vide` 900 m, îles | Vide primordial | gravité faible | L'Imitateur (Thor noir) | forme 5 |
| `sanctuaire` 480 m | Sanctuaire de la création | le temps hésite | CELUI QUI REGARDE | forme 6 |

## Formes et pouvoirs
1. Dieu du tonnerre : éclair, frappe au sol, saisie, vol.
2. Fureur : pas de foudre, orage, tornade, poings.
3. Force d'Odin : gravité, télékinésie, temps lent, lances, einherjar, bouclier, jugement.
4. Maître des runes : matière, faille, doubles, arrêt du temps, désintégration, chaînes, prescience, muraille.
5. Souverain du vide : trou noir, absorption, météores, distorsion, ciel, pas du vide.
6. Origine infinie : foudre absolue, tempête-monde, effacement, reconstruction, colosse, arme cosmique, LE DERNIER TONNERRE.

## Contrat des fichiers
### Matières : `tex/mat_col.webp` (couleur + rugosité en alpha), `tex/mat_nor.webp` (normale xy, occlusion en bleu). 24 couches, grille 4 x 6
0 dalle, 1 mur, 2 roche, 3 pierre lisse, 4 écorce, 5 bois, 6 planches, 7 bardeaux, 8 fer rouillé, 9 brûlé, 10 fibre, 11 or, 12 os, 13 chair, 14 neige, 15 obsidienne, 16 boue, 17 gravier, 18 feuilles, 19 mousse, 20 pavés, 21 cendre, 22 glace, 23 sable noir.
### Décor : `modeles/decor/decor.glb` + `data/decor.json`
- Un objet Blender par élément, origine au sol au centre, échelle en mètres, y vers le haut dans Godot, transformations appliquées, un seul matériau.
- UV à l'échelle du monde (1 unité = 1 répétition, 2 à 4 m de côté). Couleur de sommet : R = occlusion cuite, G = couche de matière x 8 / 255, B = usure/mousse, A = 1.
- `decor.json` : `{nom: {tris, taille:[x,y,z], col:[{t:"boite"|"cyl", c:[x,y,z], d:[lx,ly,lz] ou [rayon,hauteur], ry:degrés}], pv, metal:bool, brise:nom_ou_""}}`. `brise` est la version cassée laissée sur place.
- LOD calculés par l'import de Godot : maillages propres, soudés, sans triangles isolés.
### Personnages : `modeles/persos/<nom>.glb` (+ textures `<nom>_col.webp`, `_nor.webp`, `_orm.webp` R occlusion G rugosité B métal, `_mas.webp` R runes/veines lumineuses, G fissures, B yeux)
- Regarde vers +Z dans Godot (avant de modèle), pieds à y = 0, taille réelle en mètres. Textures 2048 au plus (1024 pour les petits), pas embarquées dans le glb.
- Animations dans le glb, sur place (aucun déplacement horizontal de la racine), 30 i/s. `data/persos/<nom>.json` : `{taille, tris, os:{main_d, main_g, tete, dos}, anims:{nom:{duree, boucle, impacts:[s], pas:[s]}}}`.
### Sons : `audio/<nom>.ogg` ou `<nom>_1.ogg`… + `data/sons.json` : `{nom:{n, db, boucle, portee}}`. Voix : `audio/voix/<id>.ogg` d'après `data/textes.json`.

## Technique
- Relief : hauteurs R32F lues dans le vertex shader, grille à niveaux de détail continus ; cratères ajoutés à chaud ; collisions en tuiles autour du joueur.
- Décor : MultiMesh par cellule de 80 m, matière unique en tableau de textures ; destruction par instance.
- Éclairs : lumière réelle (seconde lumière directionnelle + omnis), flash global dans les shaders.
- Qualités : faible, moyenne, élevée, ultra, extrême. Images/s : 30, 60, 90, 120. Résolution 3D dynamique.
- Budget moyen : 300 000 triangles, 200 appels de dessin, 14 ennemis actifs.
- Sauvegarde : 3 emplacements, automatique, points de reprise.

## Vérification
Robot qui joue l'histoire entière ; test tactile multipoint ; banc de chaque pouvoir ; images relues ; APK vérifié (signature, orientation, contenu). Le téléphone réel n'est déclaré testé que s'il l'a été.
