# Sources des sons de Sève

Tout le dossier `son/` a été créé pour ce jeu par les scripts de `outils/son/`. Aucun enregistrement extérieur, aucune mélodie empruntée.

- **Musiques** (`mus/`) : composées pour Sève (`musiques.py`, puis `musiques_v2.py` pour la 2.0 et `musiques_v3.py` pour la 3.0), jouées par les instruments échantillonnés de **FluidR3 GM** (Frank Wen), licence **MIT**, rendus avec FluidSynth. FluidR3 lui-même n'est pas distribué dans le jeu.
- **Effets** (`sfx/`) : synthèse et modèles physiques écrits pour le jeu (`effets.py`, `effets_v2.py`, `effets_v3.py`, `base.py`), avec quelques notes FluidR3. Les voix des héros sont de la synthèse à formants, aucune voix réelle.
- **Ambiances** (`amb/`) : synthèse (`ambiances.py`, `ambiances_v2.py`) ; oiseaux, insectes, grenouilles, chouette et mouettes sont synthétiques.

À citer dans les crédits : « Instruments : FluidR3 GM, Frank Wen (licence MIT) ».

| Musique | Titre | Mesure, tempo, ton |
|---|---|---|
| `menu` | Au pied de l'arbre | 4/4, 90, ré majeur |
| `menu_b` | La valse des noisettes | 3/4, 108, sol majeur |
| `menu_c` | Bal à la Grande Souche | 12/8, 118, la majeur |
| `combat_a` | La course aux gouttes | 4/4, 124, ré majeur |
| `combat_b` | Ronces et rosée | 4/4, 132, si mineur |
| `combat_c` | Le funk du sous-bois | 4/4, 108, mi dorien |
| `combat_d` | Les tambours de la clairière | 12/8, 120, la mineur pentatonique |
| `combat_e` | La charge des grands bois | 4/4, 150, do mineur puis ré mineur |
| `combat_f` | Feu, givre et abîme | 4/4, 146, sol mineur puis sol majeur |
| `salon` | On n'attend plus que toi | 4/4, 118, fa majeur |
| `nuit` | Nuit blanche | 4/4, 100, ré mineur |
| `boss` | Le bois mort se lève | 4/4, 144, ré mineur |
| `final` | Le premier arbre | 4/4, 80, ré majeur |

Refaire : `/root/bl/bin/python outils/son/effets.py`, `effets_v2.py`, `effets_v3.py`, `ambiances.py`, `ambiances_v2.py`, `musiques.py`, `musiques_v2.py`, `musiques_v3.py` ; contrôler : `verifie.py`, `verifie_musique.py`, `musiques.py --controle`, `musiques_v2.py --controle`, `musiques_v3.py --controle` ; essai dans Godot : `essai_son_v3.gd`.
