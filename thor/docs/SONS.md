# Les sons de THOR

285 fichiers dans `audio/` (effets mono, ambiances et musiques stéréo, Ogg Vorbis 44,1 kHz) et 57 répliques dans `audio/voix/` : 27,6 Mo en tout. Aucun fichier d'origine n'est livré tel quel : chaque son est coupé, transposé, superposé ou calculé par les scripts de `outils/son/`. Aucun service payant, aucune voix imitant une personne réelle.

## Origines et licences

Tout est CC0, domaine public ou MIT, sauf le modèle de voix, qui est sous OpenRAIL-M. Les licences MIT demandent de conserver leur mention : la recopier dans les crédits du jeu (bloc en fin de page).

| Matière | Licence | Où elle sert |
|---|---|---|
| VSCO 2 Community Edition, Versilian Studios (Sam Gossner), https://github.com/sgossner/VSCO-2-CE | CC0 | cordes, cors, trombone, tuba, grosse caisse, tambours géants, gongs, cymbales : musiques, coups, transformations |
| Versilian Community Sample Library, https://github.com/sgossner/VCSL | CC0 | enclume, tambour sur cadre, psaltérion à archet, harpe, cloches tubulaires, verres frottés, vibraphone à archet |
| Paquets OpenGameArt repris des projets voisins (liste plus bas) | CC0 | pas, pluie, tonnerre lointain, bêtes, chair, bois |
| Bruits d'os, de mâchoires, de bois, rugissements et cri d'effroi du projet « Avant l'œuf » : USC Cinema / Sunset Editorial (versée par Craig Smith), collection UCS de Nicholas A. Judy, archive.org ; enregistrements aporee 29624 (Vincent Duseigne) et 64058 (maciej janasik) ; iNaturalist 223060797 (Rel) et 336201886 (Damien Wallace) | CC0 ou domaine public | draugar, varg, rampants, Nidhogg, exécutions |
| FluidR3 GM, Frank Wen et Toby Smithe, https://packages.debian.org/fluid-soundfont-gm | MIT | doublure du chœur, musiques seulement. Le son joué est livré, pas la banque |
| Supertonic 2, Supertone Inc., https://github.com/supertone-inc/supertonic | modèle : **OpenRAIL-M** ; code : MIT | les voix, transformées ensuite (hauteur, gorge, souffle) |
| sherpa-onnx (Apache 2.0), WORLD et pyworld (BSD et MIT), Whisper (MIT), CED | outils | fabrication et contrôle ; rien n'est livré |

Du projet « Avant l'œuf », les sons sous CC BY (renards, chouette, poule d'Aix, vaches) **ne sont pas utilisés**.

**À relire avant de publier le jeu.** Le README de Supertonic place son modèle sous OpenRAIL-M, une licence assortie de restrictions d'usage. Son texte (https://huggingface.co/Supertone/supertonic-2/blob/main/LICENSE) n'a pas pu être ouvert depuis la machine de travail : ses clauses sur les sons produits, la vente et la mention de voix synthétique restent à vérifier. Par prudence, indiquer dans les crédits que les voix sont synthétiques.

Paquets OpenGameArt, tous CC0, auteurs nommés sur chaque page (https://opengameart.org/content/…) : 100-cc0-sfx-2, 40-cc0-water-splash-slime-sfx, 42-snow-and-gravel-footsteps, 80-cc0-creature-sfx, 80-cc0-creture-sfx-2, ambient-horror, big-scary-troll-sounds, birdcricketfrog-and-mosquito-sounds, dog-snarl-grunt-grumble, excited-horror-sound, fantozzis-footsteps-grasssand-stone, ghost-monster-voice-moaning-growling, horror-scream1, monster-or-beast-sounds, monster-snarls, monster-sound-effects-pack, monster-sound-pack-volume-1, rain-long-thunder, storm-arwen-2022, tree-creaking, wolf-monster-sound.

Entièrement calculés : foudre proche, arcs, vents, ondes graves, chœur d'hommes, souffles, pierre broyée, réverbérations.

## Musiques

Écrites pour le jeu dans `outils/son/musiques.py`, note à note. Le thème de Thor tient en six notes : ré, la, la bémol, fa, mi, ré. Il est entier au titre, au sanctuaire, à Helheim, à Asgard, au combat et chez les boss. Il revient tordu (notes fausses, glissées, une de trop) dans les racines, le vide, le sanctuaire, le boss 1 et l'ouverture du combat final, quand CELUI QUI REGARDE est là. Le vrai thème le recouvre à la fin de `mus_final`. `mus_foret` ne le cite pas, `mus_montagnes` n'en garde que des bribes.

## Niveaux

`data/sons.json` donne `n` (variantes), `db` (correction à l'écoute), `boucle` et `portee` (mètres, 0 = non spatialisé). `db` est calculé par `verifier.py` : niveau voulu moins sonie mesurée. Musiques et ambiances portent déjà leur niveau (`db` = 0), parce que `scripts/son.gd` ne leur applique pas `db`. `data/voix.json` donne la durée de chaque réplique en secondes.

## Refaire les sons

Il faut Python avec numpy, scipy, pyworld et sherpa-onnx, puis ffmpeg, fluidsynth et `fluid-soundfont-gm`. `REF_SONS` désigne les projets voisins (`/opt/ref`), `REF_ORCH` les banques et modèles (`/opt/son_ref`).

    cd outils/son
    python3 effets_1.py ; python3 effets_2.py ; python3 effets_3.py
    python3 ambiances.py ; python3 voix.py ; python3 musiques.py
    python3 verifier.py --rapport

Chaque script accepte des débuts de noms : `python3 musiques.py mus_boss`. `voix.py` et `effets_2.py` se croisent : la première fois, lancer `voix.py` d'abord.

## Mentions MIT à garder dans les crédits

FluidR3 GM, copyright © 2000-2002, 2008 Frank Wen, © 2008 Toby Smithe. Supertonic, copyright © 2025 Supertone Inc. Licence MIT :

> Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions: The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software. THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
