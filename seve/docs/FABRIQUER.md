# Fabriquer et tester

- `outils/exporter.sh` : écrit `build/Seve.apk` (arm64, signé). La clé est hors du dépôt, dans `~/.seve/seve.jks`, avec son mot de passe dans `~/.seve/mdp`. Sans cette clé, une nouvelle version ne pourra pas s'installer par-dessus l'ancienne.
- `godot --headless --import` d'abord, sur une copie neuve.
- `tests/g.sh 115 tactile` : parcours complet au doigt (leçon, menus, partie, pause, résultats, sauvegarde abîmée).
- `tests/suite.sh <dossier>` : tous les contrôles sans image, quatre à la fois, deux à trois minutes.
- `PROCS=3 tests/equilibre.sh 45 2 0.6 - floraison,noix,escargot,cercle,couronnes` : victoires par héros, par arène et par camp. `tests/g.sh 60 brume <graine> <arene>` pour la Brume.
- `tests/g.sh 58 aventure 8 0.55 braise 0 11` : l'aventure jouée par un robot, chapitres comptés à partir de 0. Mieux vaut deux chapitres à la fois.
- `tests/x.sh 55 vue <sortie> floraison marais motte 10,30` : images en jeu. `vue_menus` et `vue_fin` font pareil pour les menus et les fins.
- `tests/x.sh 95 portraits` puis `outils/ui/icone_app.py` : portraits et icône.

- `tests/x.sh 95 portraits <héros,...>` refait des portraits, `portraits coffres` les images des cosses.
- `ANIM=1 python outils/persos/<héros>.py` réexporte les gestes sans repeindre. `outils/persos/vrilles.py persos/*.glb` compte les membres qui se vrillent entre deux images.
- `TAILLE=1280x960 tests/x.sh 68 vue_menus <sortie> modes,passe` : menus au format tablette.
