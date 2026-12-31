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
world.gd + terrain.gd (archipel), boat.gd (simulation, modèle models/skiff.glb), sailor_real.gd (marin models/sailor.glb, IK ; l'ancien sailor.gd procédural n'est plus instancié), perf_governor.gd (régulateur fps),
weather.gd (jour/nuit/tempête/brume), water.gd + shaders/water.gdshader (océan LOD), hud.gd + ui_widgets.gd,
audio.gd, wake.gd, lighthouse.gd, bottle.gd, camera_rig.gd. Outils : tools/gen_textures.py, tools/gen_audio.py, tools/gen_foam_cells.py (écume en bulles + gouttelettes), tools/gen_ocean_normals.py (normales d'eau FFT), tools/build_skiff.py (bateau, bpy), tools/sailor/ (marin : mh_body.py puis build_sailor.py sous bpy 5 avec les données MakeHuman CC0, tan_hands.py), tools/inspect_glb.gd. Debug avec --test-run : BRUME_DEBUG_LAYERS=1 (captures sans gerbes/sillage), BRUME_WATER_SHOTS=1 (vues d'eau : normal / reflet / écume / déclencheur des moutons, calme, couchant, tempête), BRUME_SAILOR_SHOTS=1 (gros plans du marin), --bench (coût des passes). tests/sailor_turntable.gd : rendu du marin seul. scripts/conifer.gd (épicéa procédural, proche/loin) + shaders/foliage.gdshader, textures via tools/gen_conifer_tex.py ; tests/tree_view.gd : rendu des 3 maillages d'arbre. BRUME_SAILOR_DBG=1 : vêtements en jaune (faces avant) / magenta (faces arrière) pour traquer les déchirures de skinning.

## Revue contradictoire
Un agent de revue indépendant a audité le code ; ses 12 points ont été traités (voir CHANGELOG).

## Session 2026-12-16
Demandes : « ça bug (saccades), le bateau n'est pas beau, personnage ultra réaliste », puis « eau plus réaliste encore ».
Fait : régulateur de perf + eau lite, skiff Blender, marin MakeHuman, eau FFT + moutons. Version 1.0.2.
Mesures (lavapipe 1280x720) : eau complète 166 -> 174 ms/image après optimisation (pré-test des moutons, groupe en varying).
Reste : test sur vrai téléphone (défaut 1), trace de manche (12).

## Session 2026-12-18
Demande : « Continue ». Choix (mode autonome) : épicéas réalistes à la place des cônes, correction de la manche (12).
Fait : conifer.gd + foliage.gdshader + forêts en chunks LOD ; poids des vêtements recopiés entre couches et lissés. Version 1.0.3.
Mesures (lavapipe, bruit ±15 ms) : arbres neufs ≈ +2 à +27 ms selon le passage, accepté ; autoplay --bench errors=0, 684 tests verts.
Reste : test sur vrai téléphone (défaut 1).

## Session 2026-12-31
Demande : « Rends ce jeu aussi réaliste que lui » (capture d'une démo temps réel de mer d'orage). Version 1.1.0 (code 5).
Fait : voir CHANGELOG 1.1.0 et CDC_1.2_REALISME.md. Textures : tools/gen_realism.py, tools/gen_spray.py.
Tests : 816 vérifications vertes ; autoplay --full (dont segment Profondeurs) errors=0 ; scènes de créatures sans erreur de script.
Outils de rendu (avec --test-run) : BRUME_LOOK=sun,storm,cliff,... (vues fixes), BRUME_BENCH=1|2 (coût, ablation),
BRUME_NAN=1 (pixels noirs), BRUME_GUN=1 (premières images d'un effet). Sur lavapipe les textures compressées sont
décodées par le processeur : mesurer sur une copie avec compress/mode=0.
Reste : essai sur vrai téléphone (défauts 1, 16, 17).
