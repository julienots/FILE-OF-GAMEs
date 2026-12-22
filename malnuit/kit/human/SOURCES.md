# Habitants : sources et licences

- Corps, visages, yeux, dents, peaux : MakeHuman / MPFB2, paquet « makehuman_system_assets », CC0 1.0 (https://static.makehumancommunity.org). Morphologies propres au jeu : `tools/assets/humans/cast.py`.
- Vêtements, coiffes, chapeaux, cheveux, barbes : modélisés pour le jeu (`tools/assets/humans/`). Étoffes et cuirs cuits dans les planches : textures Poly Haven, CC0 1.0 (https://polyhaven.com/license) : brown_leather, caban, cotton_jersey, crepe_satin, fabric_leather_01, fabric_pattern_05, fabric_pattern_07, floral_jacquard, gingham_check, hessian_230, knitted_fleece, poly_wool_herringbone, quatrefoil_jacquard_fabric, ribbed_corduroy, rough_linen, stretch_poplin, terlenka, velour_velvet, wool_boucle.
- `lantern`, `rifle` : Poly Haven « Lantern_01 » et « bolt_action_rifle_7_62 », CC0 1.0, allégés par `make_human_props.py`. `book` : modelé pour le jeu. `blanket_*` : Poly Haven poly_wool_herringbone, CC0 1.0.
- `flesh_*` : calculés par `make_gore_textures.py`.
- `anims.res` : captures de mouvement de la Carnegie Mellon University (http://mocap.cs.cmu.edu), libres d'usage, y compris commercial. « The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217. » Adaptées au squelette du jeu, bouclées et complétées à la main par `make_human_anims.py`.

Pour tout refaire : voir l'en-tête de `tools/assets/make_humans.py`.
