# Sources des sons de Sève

Tout le dossier `son/` a été créé pour ce jeu par les scripts de `outils/son/`. Aucun enregistrement extérieur, aucune mélodie empruntée.

- **Musiques** (`mus/`) : composées pour Sève (`musiques.py`), jouées par les instruments échantillonnés de **FluidR3 GM** (Frank Wen), licence **MIT**, rendus avec FluidSynth. FluidR3 lui-même n'est pas distribué dans le jeu.
- **Effets** (`sfx/`) : synthèse et modèles physiques écrits pour le jeu (`effets.py`, `base.py`), avec quelques notes FluidR3. Les voix des héros sont de la synthèse à formants, aucune voix réelle.
- **Ambiances** (`amb/`) : synthèse (`ambiances.py`) ; oiseaux, grillons, grenouilles et chouette sont synthétiques.

À citer dans les crédits : « Instruments : FluidR3 GM, Frank Wen (licence MIT) ».

Refaire : `/root/bl/bin/python outils/son/effets.py`, `ambiances.py`, `musiques.py` ; contrôler : `verifie.py`, `verifie_musique.py`, `musiques.py --controle`.
