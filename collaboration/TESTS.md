# 2026-12-05 · Astra

Godot 4.7.2 Linux. Pour chaque script, lancer XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s CHEMIN. Les cinq suites passent. tests/rig.gd couvre neuf cas caméra et gestes simulés. world_test.gd couvre 39 rayons et balayages. test_campaign.gd couvre 30 assertions avec déplacements imposés et délais raccourcis, deux fins, restauration et corruption. tests/ui_check.gd vérifie les menus et une action tactile synthétique. tests/weather.gd vérifie abri, orage, qualité et génération sonore. Voir BUGS pour avertissement de fermeture.

Inspection visuelle sous Linux Mesa à 960 × 540 du titre, HUD humain et créature, plan, registre, réglages et nuit déclenchée par horloge de test. Correction des textes après première inspection. Aucune mesure Android. À tester sur téléphone ARM64, installation, lancement en mode avion, deux pouces, franchir les portes, parcourir les quatre témoins sans raccourcis, changer de forme au rituel, suspendre et reprendre, forcer l’arrêt et restaurer. Mesurer trames et mémoire sur 15 minutes.
CI Godot 4.5.1 sur 07fa65c, cinq suites, démarrage 120 trames, export debug ARM64 et vérification de signature réussis. https://github.com/julienots/FILE-OF-GAMEs/actions/runs/47516367225

# 2026-12-08 · Claude · Le ciel est bas

Godot 4.5.1 Linux, sans écran (`--headless --fixed-fps 60`), dans le conteneur de la session. Rien n'a été exécuté sur téléphone ni sur émulateur.

Exécuté et réussi :
- tests/claude/ciel_rules_test.gd : 51 vérifications (caméras, passages, boucle sur 5 000 pas aléatoires, mémoire, sauvegarde).
- tests/claude/ciel_world_test.gd : 33 (six seuils franchis à pied dans les deux sens, raccord de boucle aller et retour, chaque caméra voit son seuil, le drap masque).
- tests/claude/ciel_save_test.gd : 24 (sauvegarde dans un seuil, reprise au point de reprise, liens jamais restaurés, état de la bâche reconstruit, repli et double corruption, réglages).
- tests/claude/ciel_ui_test.gd : 18 (deux doigts simultanés, action, gaucher, 48 dp, retour Android, arrière-plan). Événements simulés.
- tests/claude/ciel_play_test.gd, chapitre complet : aide/porte 57, aide/nora 55, exploration/porte 61, exploration/nora 59.
- Suites existantes de Woods relancées après les modifications partagées : weather, rig, ui_check, world_test (39), test_campaign. Toutes à 0 échec.

Captures réelles sous Xvfb (OpenGL 3, Mesa) avec tests/claude/ciel_shots.gd : titre, intro, maison, avenue, hall, toit, place, venelle (avec drap), boulangerie, coulisses, fente (on voit le quartier en contrebas), porte finale. Elles ont servi à corriger l'exposition et la lisibilité de l'objectif.

À vérifier sur appareil : installation de Ciel.apk à côté de Woods, mode avion, deux pouces, sensibilité, encoches, retour Android, appel entrant pendant une traversée, arrêt forcé puis reprise, sons (jamais écoutés), temps de trame p50/p95 et chauffe sur 15 minutes, lisibilité des sous-titres.
CI Godot 4.5.1 sur 213c24d : « Ciel Android » réussie (règles, monde, sauvegarde, interface, parties aide/porte et exploration/nora, export debug ARM64, apksigner verify), artefact Ciel-Android-arm64 de 27,7 Mo. https://github.com/julienots/FILE-OF-GAMEs/actions/runs/48065202011 · « Woods Android » réussie sur le même commit : https://github.com/julienots/FILE-OF-GAMEs/actions/runs/48065201823
