# BRUME — Handoff (session Claude, 2026-12-14/15)

## Contexte et décision de placement
Julien a demandé un nouveau jeu mobile (barque, océan réaliste, monde ouvert, histoire).
La racine du dépôt est réservée au projet Godot « The Thing in the Woods » (branche astra/veilleurs).
Pour ne rien casser, BRUME est un projet Godot autonome dans `brume/`. Aucun fichier d'Astra n'a été modifié.
Fichiers partagés touchés : aucun en dehors de `brume/`.

## Construire
```
godot --headless --path brume --import
GODOT_ANDROID_KEYSTORE_RELEASE_PATH=... GODOT_ANDROID_KEYSTORE_RELEASE_USER=brume \
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=... godot --headless --path brume --export-release Android build/brume.apk
```
Godot 4.5.1 + templates Android 4.5.1, SDK Android (build-tools 34), JDK 21.
Le keystore de release n'est PAS dans le dépôt (il est dans ~/.android/ du conteneur de build, éphémère) :
pour publier sur un store, générer un keystore définitif et le conserver hors dépôt.

## Tests (exécutés, verts)
- `godot --headless --path brume res://tests/run_tests.tscn` : 684 vérifications (vagues CPU/GPU,
  périodicité 600 s, inversion de hauteur, 10 min de navigation aléatoire avec tempête, collisions sur
  toutes les îles et marche arrière, sauvegarde/chargement, sauvegarde corrompue/hostile, récupération .bak,
  bouton retour Android, scénario).
- `godot --path brume -- --test-run [--full] --shots=DIR` (avec Xvfb + Vulkan lavapipe) : partie jouée
  automatiquement jusqu'à la fin, captures d'écran, aucune erreur.

## Architecture
scripts/ocean.gd (autoload, vagues), game.gd (autoload, état/sauvegarde/textes), main.gd (orchestration),
world.gd + terrain.gd (archipel), boat.gd (simulation + modèle), sailor.gd (personnage IK),
weather.gd (jour/nuit/tempête/brume), water.gd + shaders/water.gdshader (océan LOD), hud.gd + ui_widgets.gd,
audio.gd, wake.gd, lighthouse.gd, bottle.gd, camera_rig.gd. Outils : tools/gen_textures.py, tools/gen_audio.py, tools/gen_foam_cells.py (écume en bulles + gouttelettes). Debug : BRUME_DEBUG_LAYERS=1 avec --test-run ajoute des captures sans gerbes/sillage.

## Revue contradictoire
Un agent de revue indépendant a audité le code ; ses 12 points ont été traités (voir CHANGELOG).
