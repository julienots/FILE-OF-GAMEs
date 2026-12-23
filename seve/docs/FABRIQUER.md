# Fabriquer et tester

- `outils/exporter.sh` : écrit `build/Seve.apk` (arm64, signé). La clé est hors du dépôt, dans `~/.seve/seve.jks`, avec son mot de passe dans `~/.seve/mdp`. Sans cette clé, une nouvelle version ne pourra pas s'installer par-dessus l'ancienne.
- `godot --headless --import` d'abord, sur une copie neuve.
- `tests/g.sh 115 tactile` : parcours complet au doigt (leçon, menus, partie, pause, résultats, sauvegarde abîmée).
- `tests/equilibre.sh 45 3 0.6` : victoires par héros et par arène sur 135 parties.
- `tests/g.sh 58 aventure 8 0.55 braise 0 11` : l'aventure jouée par un robot, chapitres comptés à partir de 0. Mieux vaut deux chapitres à la fois.
- `tests/x.sh 55 vue <sortie> floraison marais motte 10,30` : images en jeu. `vue_menus` et `vue_fin` font pareil pour les menus et les fins.
- `tests/x.sh 95 portraits` puis `outils/ui/icone_app.py` : portraits et icône.
