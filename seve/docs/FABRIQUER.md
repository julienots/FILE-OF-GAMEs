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

## Jeu en ligne

- Les essais à plusieurs jeux passent par un courtier MQTT local sur le port 18830 (n'importe lequel, sans mot de passe).
- `tests/g.sh 110 duo couronnes 2 90 30 3 1 coupure` : un hôte et des invités dans la même machine, réseau abîmé exprès (délai, gigue, pertes). Derniers mots possibles : `ecart`, `coupure`, `depart`, `perdu`, `hote`, `flou`. `IDS=ignis,fenrir` impose des héros.
- `tests/reseau.sh nom couronnes "vite=60" "hote:1" "invite dort=10-40"` : plusieurs jeux complets, vrai transport. Options : `perte`, `delai`, `gigue`, `sans_udp=1`, `coupe`, `coupe_salon`, `dort`, `quitte`, `meurt`, `encore`. Le rôle `rapide` passe par la partie rapide.
- `tests/ligne.sh` : le parcours en ligne au doigt, des deux côtés.
- `tests/g.sh 100 faux 300` : paquets faux, abîmés ou signés par un autre.
- Changer quoi que ce soit au combat ou aux messages : augmenter `Canal.VERSION`, sinon deux versions différentes se retrouvent dans la même partie.
- Tout hasard qui compte passe par `c.rng`, tout état qui compte est dans `Etat` : c'est ce qui garde les téléphones d'accord.
