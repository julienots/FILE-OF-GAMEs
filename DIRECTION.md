# DIRECTION — The Thing in the Woods

Direction choisie par Julien le 2026-12-05 parmi trois propositions (maquette : `collaboration/maquette_directions.html`).

## Cyanotype (risographie deux encres)
Tout ce qui s'affiche par-dessus le monde est tiré en bleu de Prusse sur papier, comme une photographie ancienne remontée de l'eau du déversoir. Deux encres, une trame, aucun dégradé.

## Les 7 axes
| Axe | Choix | Écart avec le projet précédent (Jouet 3D) |
|---|---|---|
| Formes | Blocs nets, angles droits, aucun arrondi ; cercles seulement pour l'eau et les repères | rond → anguleux |
| Typographie | Archivo Black (titres, boutons, en capitales) + IBM Plex Mono (texte) | arrondie → grotesque noire + mono |
| Palette | Deux encres (bleu de Prusse, papier) + demi-teinte, encre profonde, papier vieilli | vive et chaude → froide et sourde |
| Matière | Papier, trame d'impression (points de 6 px), défaut de repérage de 3 px | plastique brillant → papier imprimé |
| Boutons | Aplats papier à texte bleu ; bouton principal bleu à filet papier ; à l'appui, la couche décalée revient en place | relief à rebond → décalage de couche |
| Mise en page | HUD en coins, panneaux comme des fiches d'archive, registre en colonne | cartes centrées → HUD de terrain |
| Mouvement et sons | Apparitions sèches, fondus courts, pas de rebond dans l'interface ; clic de tampon (à produire) | rebonds, pops → coupes nettes |

## 5 couleurs
- `#1E3F66` bleu de Prusse : encre principale, panneaux, bouton principal.
- `#EEE9DD` papier : texte sur bleu, fonds des boutons et des messages.
- `#9FB8D4` demi-teinte : informations secondaires, repères du plan, trame.
- `#10213A` encre profonde : ombre de repérage, voile des menus.
- `#C9BFA8` papier vieilli : légendes, éléments inactifs.

Contraste : papier sur bleu de Prusse ≈ 9,4:1 ; bleu de Prusse sur papier ≈ 9,4:1 (WCAG AA largement atteint).

## 2 polices (embarquées, licence OFL, `studio/fonts/`)
- Archivo Black 400 : titres, boutons.
- IBM Plex Mono 400/700 : texte courant, HUD, registre.

## Motif récurrent
La trame d'impression : points réguliers de 6 px sur les panneaux bleus (`studio/look.gd`, `trame()`).

## Symbole
La cloche sans battant (écran de chargement, page de titre).

## Lore du projet (sans reprendre le lore du studio)
Pour sauver le village, on a noyé le vieux bourg sous le déversoir. Quatre témoins ont gardé une voix sous la langue. La cloche n'a plus de battant et sonne quand même. Dans la forêt, l'Écho du déversoir se souvient de ce que le village a voulu oublier. Il ne blesse personne : il fait peur, pour qu'on se souvienne.

## Hors interface
Le monde 3D garde sa palette naturelle (forêt, lac, lumière du cycle jour/nuit). Une teinte cyanotype du monde lui-même reste une proposition, à valider sur téléphone (coût d'un post-traitement en GL Compatibility).
