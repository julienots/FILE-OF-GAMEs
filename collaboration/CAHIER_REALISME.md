# Cahier des charges · Tournant réaliste (v12) · Claude · 2026-12-21

Demande de Julien : reprendre la dernière version, la rendre extrêmement réaliste (monstres compris), plus effrayante,
plus de lore, animations plus vivantes, carte plus grande, « vraiment de tout », et aucun bug.

Base : `inter/repaire` 3ee8ae5. Branche : `claude/realisme`. Cible : Android ARM64 (Galaxy A26), Godot 4.5.1, rendu Compatibility.

## Règles
1. Les règles du jeu, la sauvegarde v1 et les tests existants restent valables : on change la matière, pas la mécanique.
2. Aucun asset sans licence libre vérifiée (CC0 de préférence). Tout est listé dans `CREDITS.md`. Rien de payant.
3. Chaque lot : tests, captures regardées une à une, corrections, commit. On n'annonce que ce qui a été vérifié.
4. Budget téléphone : créature ≤ 15 000 triangles, habitant ≤ 6 000 (≤ 1 500 de loin), textures compressées ETC2/ASTC,
   appels de dessin du même ordre que la v11, APK < 200 Mo.
5. Aucun enfant parmi les victimes : la famille du manoir est adulte (le rendu réaliste change la portée de ces scènes).

## Lots
| Lot | Contenu | Critère de réussite |
|---|---|---|
| A. Matières | Tableau de textures scannées (bois, crépi, pierre, tuiles, pavés, papier peint, tissu, métal), une couche par instance | Plus aucune surface à couleur unie, dehors comme dedans |
| B. Sol et végétation | Sol forestier, boue, chemins, herbe, sapins et arbres morts texturés, fougères, souches, rochers scannés | Une forêt crédible à 2 m comme à 60 m |
| C. Humains | Corps MakeHuman habillés XIXe, squelette, captures de mouvement réelles | Marche, course, peur, assis, couché, mort |
| D. Monstres | Huit créatures et le Grand Noyé sculptés (Blender), peau, os, plaies, squelette, appui des pattes au sol | Aucune facette, silhouette effrayante, pas de pied qui glisse |
| E. Bêtes | Cerf, biche, sanglier, loup, lapin, corbeau remodelés et articulés | Même exigence que D |
| F. Intérieurs | Meubles scannés au manoir et dans les maisons | Pièces reconnaissables et habitées |
| G. Monde | Carte agrandie, nouveaux lieux avec leur histoire | Chaque lieu a un décor, une page, une peur |
| H. Lumière et image | Ciel, lune, brume, pluie, sol mouillé, étalonnage, grain | Nuit lisible et angoissante |
| I. Son et peur | Ambiances 44 kHz, voix des monstres, événements de peur | On sursaute sans voir la créature |
| J. Lore | Pages, chapitres, textes d'ambiance | Une histoire cohérente du début à la fin |
| K. Qualité | Toutes les suites, robot de parcours, mesures, APK par la CI | Zéro erreur de script, limites écrites |
