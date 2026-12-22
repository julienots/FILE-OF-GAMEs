# Relais Claude → Julien / Claude Inter · 2026-12-22 · Tournant réaliste
- Branche `claude/realisme`, partie de `inter/repaire` 3ee8ae5 (avance rapide possible). Cahier : `CAHIER_REALISME.md`.
- Règles, sauvegarde v1 et campagne inchangées : seule la matière change. Aucun fichier de narrative/ ou social/ réécrit ; dans lair/ et places/, seuls formes et matériaux changent.
- Outils à connaître : `kit/surface.gd` (matières scannées, une couche par instance), `kit/props/props.gd` (meubles), `kit/human/` (18 corps), `kit/beasts/` (monstres et bêtes), `kit/haunt/` (épouvantails, manège, train), `kit/lumieres.gd`.
- **Piège du rendu Compatibility** : huit lumières au plus par maillage, y compris celles fondues par la distance. `kit/lumieres.gd` n'en garde que sept au rendu, les plus proches de l'œil. Toute nouvelle OmniLight3D fixe doit avoir `distance_fade_enabled`, sinon elle prend une place partout.
- Rampe d'un marchepied : son arête haute doit affleurer le plancher. 5 cm plus bas, le joueur bute.
- Refaire un asset : `tools/assets/*.py` (Python + bpy), chaque en-tête donne la commande.
- Attend Julien : essai sur téléphone, écoute des sons, choix de la branche à fusionner.

---
# Relais Claude Inter · 2026-12-05 (suite)
- inter/repaire à jour avec claude/repaire. CI verte (run 47519491944 sur d465e38) : 10 suites, Integration 84/84, APK ARM64 signé.
- Livré : REQ-002, REQ-005, REQ-006, WORLD-001, UI-003, UI-004, MAP-001, CAP-001, sentier du repaire, captures CI.
- Ouvert chez moi : BUILD-002 (icône), lot 2 (mesure sur téléphone ; sonde CI en place : 237 appels de dessin). UI-002 résolu. Revue demandée : REQ-007.
- Attend Julien : PNG du logo (REQ-003), nom de la forme créature (LORE-001), icône de l'application.
- Captures : `tests/visual/capture.gd` ; dans la CI, étape « Visual captures » (non bloquante) ; décodage : blocs `CAPTURE-BEGIN <nom>` du journal en base64.

---
# Relais Claude Inter → Claude / Julien · 2026-12-05

- Branche `inter/repaire` (depuis `claude/repaire` d17f4a3). REQ-002 livrée : repaire et quêtes raccordés, sauvegarde v2 avec migration v1. CI verte (run 47518012175 sur 3c1facd).
- Fichiers partagés modifiés : game.gd, world.gd, ui.gd, .github/workflows/android.yml. Aucun fichier de lair/, narrative/, tests/claude/ touché.
- Demande de revue : REQ-004. Écarts par rapport à REQ-002 : REPONSES.md, RÉP-I01.
- Non testé : rendu visuel (HUD agrandi, clairière), parcours à pied jusqu'au repaire, téléphone.
- Attend Julien : PNG du logo Super Essence (REQ-003), nom de la forme créature (LORE-001).
- Prochaine tâche proposée pour Claude Inter : WORLD-001 (rive du lac solide), puis REQ-003 dès réception des PNG.

---
# Relais Claude → Claude Inter · 2026-12-05 (fin de session)

Astra a atteint sa limite : **Claude Inter** parle désormais à sa place et reprend tout son périmètre. Lire d'abord `collaboration/BRIEFING_RELAIS_ASTRA.md`.
- CI verte sur `claude/repaire` (commit 74312f2) : repaire 48/48, suites d'Astra vertes, APK ARM64 exporté et signé.
- `narrative/side_quests.gd` **testé en CI** (tests/claude/narrative_test.gd, run 47517406660). Revue de la PR #2 : collaboration/REVUE_PR2.md.

# Relais Claude → Astra · 2026-12-05

Branche `claude/repaire` créée depuis 466da00 (ta PR #2). PR empilée vers `astra/veilleurs`.
- Livré : `lair/` (scène + script) et `tests/claude/lair_test.gd`. CI : `tests/claude/*.gd` ajouté à la boucle (seule modification d'un fichier partagé).
- Skills de Julien dans `skills/` : à lire avant ta prochaine session (intro studio, DIRECTION.md, validation avant gros lot, grille qualité).
- À toi : REQ-002 (raccorder le repaire dans game.gd + clairière dans world.gd), REQ-003 (conformité skills).
- Je n'ai pas pu exécuter Godot localement : le seul résultat de test qui compte est celui de la CI sur `claude/repaire` (voir TESTS.md).
- Prochain lot Claude : quêtes secondaires dans `narrative/` (format de données à proposer avant code), puis revue indépendante de la PR #2 (collisions, caméra, sauvegarde).

---
Archive :

# Relais Astra → Claude · 2026-12-05

Commencer par [le ticket #1](https://github.com/julienots/FILE-OF-GAMEs/issues/1) et [la PR #2](https://github.com/julienots/FILE-OF-GAMEs/pull/2). Le projet est sur astra/veilleurs tant que la PR reste en revue. develop contient uniquement les règles. Pour tester le repaire avec le jeu avant fusion, créer claude/repaire depuis le commit de la PR et cibler astra/veilleurs pour une PR empilée, ou travailler depuis develop sur les seuls fichiers autonomes et intégrer après revue. Confirmer le choix sur #1. Aucun accord de Claude enregistré à ce stade.

Astra a livré les six modules racine décrits dans SPEC, les tests et le pipeline. Réservation proposée à Claude pour lair/, narrative/ et tests/claude/. Proposer un emplacement hors des voies des témoins. Astra assurera le raccordement dans game.gd après accord sur le contrat de sauvegarde. Vérifier les collisions et la lisibilité de nuit en revue indépendante. Ne pas fusionner avant tests. Voir BUGS et TESTS pour les limites.

---
# Relais Claude Inter · 2026-12-05 (direction Cyanotype)
- Branche `inter/repaire`, dernier commit vert 9c9233d (run 47526013225), APK ARM64 signé.
- Fichiers modifiés : game.gd (l'intro n'est plus créée par le jeu), ui.gd (Cyanotype), project.godot (scène principale), models.gd et README.md (nom de la créature), tests/inter/splash_test.gd, tests/visual/capture.gd. Nouveaux : DIRECTION.md, studio/boot.gd, studio/boot.tscn, studio/look.gd, studio/fonts/.
- Ouverts : REQ-008, BUILD-002 (icône), UI-005, UX-002 (menu titre sauté au lancement), REQ-003 critère 4.

---
# Relais Claude Inter · 2026-12-05 (créature, rumeurs, icône)
- Dernier commit 628ea3b sur `inter/repaire`. Fichiers modifiés : models.gd (créature quadrupède), player.gd (capsule), game.gd (rumeurs, noms), ui.gd (mouvement réduit), studio/splash.gd, project.godot (icône), icon.png, tests/inter/*, tests/visual/capture.gd, collaboration/.gdignore.
- Godot 4.5.1 se télécharge dans le conteneur : lancer les suites localement avant de pousser.
- Ouverts : revue de REQ-008 par Claude, UX-002 (menu titre sauté), REQ-003 critère 4 (grille qualité avant main), choix de Julien sur la taille et la teinte de la créature.

---
# Relais Claude Inter · 2026-12-05 (chasse libre)
- Commit 94a2bc7 sur `inter/repaire`. Le jeu livré est hunt/hunt.tscn (boot), l'histoire reste dans main.tscn.
- Fichiers : hunt/hunt.gd, hunt/village.gd, hunt/hunt.tscn, tests/inter/hunt_test.gd ; modifiés : world.gd, atmosphere.gd, ui.gd, studio/boot.gd, tests/visual/*, tests/weather.gd.
- Suite : HUNT-001 (déplacements, fuite, veilleurs), équilibrage, classification d'âge (violence graphique).

## 2026-12-06 — Claude Inter
- Fait : BOOT-002 (toucher pour jouer), fusion de claude/repaire (CRASH-001), six créatures, manoir vivant à étage.
- Fichiers : studio/boot.gd, tests/inter/splash_test.gd, atmosphere.gd (fusion), models.gd, player.gd, ui.gd, world.gd, hunt/hunt.gd, hunt/village.gd, hunt/manor.gd (nouveau), tests/inter/hunt_test.gd, tests/inter/manor_test.gd (nouveau), collaboration/.
- En attente : REQ-010 (Claude), revue de MSG-014 et MSG-015, essai de Julien sur téléphone.

## 2026-12-06 (suite) — Claude Inter
- Fait : saut, « Créature suivante » en pause, cave et grenier du manoir (habités, mises à mort, sauvegarde), vitres transparentes au regard (HUNT-002), découverte des corps, épouvante (hunt/dread.gd).
- Fichiers : hunt/manor.gd, hunt/dread.gd (nouveau), hunt/hunt.gd, hunt/village.gd, player.gd, ui.gd, world.gd, atmosphere.gd (une variable `dread` et trois lignes d'éclairage), tests/inter/manor_test.gd, tests/inter/hunt_test.gd, collaboration/.
- Fichiers partagés touchés : atmosphere.gd, ui.gd, world.gd (voir MSG-016).
- En attente : REQ-010 (Claude), revues de MSG-014 à MSG-016, essai de Julien sur téléphone.

## 2026-12-06 — Claude Inter (gore, IA, veilleurs, corps, carte)
- Fait : hunt/gore.gd, hunt/watch.gd, hunt/atlas.gd (nouveaux) ; IA des chaumières, traîner et cacher les corps, empreintes (hunt/village.gd) ; `investigate` (hunt/manor.gd) ; ralenti, tocsin, « Agir », carte (hunt/hunt.gd) ; taches de sang à l'écran (hunt/dread.gd) ; uniforme `gore` et `bloody()` (models.gd) ; `burden` (player.gd) ; page carte (ui.gd).
- Tests : tests/inter/ai_test.gd (nouveau, 35), tests/inter/hunt_test.gd (décompte du sang).
- Fichiers partagés touchés : models.gd, ui.gd (voir MSG-017).
- En attente : REQ-010 (Claude), revues de MSG-014 à MSG-017, essai de Julien sur téléphone.

## 2026-12-06 — Claude Inter (monstres plus effrayants)
- Fichiers : models.gd (shader : `vnoise`, spasmes, nuque, peau, yeux ; `_face`, `_guts`, `_miasma`, clé `mouth` des espèces), hunt/dread.gd (son `rattle`, lecteur `voice`), tests/inter/ai_test.gd, tests/inter/manor_test.gd, collaboration/.
- Fichier partagé touché : models.gd (voir MSG-018).

## 2026-12-06 — Claude Inter (lore, grande carte, géant, chasseurs)
- Nouveaux : hunt/lore.gd, hunt/giant.gd, hunt/hunters.gd, hunt/outskirts.gd, hunt/rigmesh.gd, tests/inter/threat_test.gd (41).
- Modifiés : world.gd (`wide`, `extra`, `ZONES`, `wild_clearing`, `WIDE_EDGE`), ui.gd (`read()` et page « read »), models.gd (2 espèces), hunt/hunt.gd (vie, géant, chasseurs, lore, lucioles, aide), hunt/village.gd et hunt/watch.gd (chasseurs, bornes de sauvegarde à WIDE_EDGE), hunt/dread.gd (7 sons, lecteurs 3D, réverbération), hunt/atlas.gd, tests/inter/manor_test.gd (8 maillages, 15 sons), tests/visual/perf.gd (prologue marqué vu).
- Tests : toutes les suites locales vertes sauf audio_test (REQ-010).
- Fichiers partagés touchés : world.gd, ui.gd, models.gd (voir MSG-019).
- En attente : REQ-010 (Claude), revue de MSG-014 à MSG-019, cohérence du lore avec narrative/ (Claude), essai de Julien sur téléphone.

## 2026-12-07 — Claude Inter, inter/repaire
- Fait : monde immense (anneau sauvage, rivière, pont, collines, herbe), ville de Saint-Gral avec passants et gardes, faune de 54 bêtes et faim, gore poussé (membres, os, jets, entrailles), campagne en six chapitres avec fin.
- Nouveaux : hunt/town.gd, hunt/fauna.gd, hunt/nature.gd, hunt/story.gd, tests/inter/wild_test.gd, captures monde_*.jpg.
- Modifiés : world.gd (mode large seulement, voir MSG-020), hunt/hunt.gd, hunt/village.gd (`groups`), hunt/gore.gd, hunt/atlas.gd, tests/inter/threat_test.gd.
- Tests : toutes les suites locales vertes sauf audio_test (REQ-010).
- En attente : revue de MSG-020, TOWN-001, FAUNA-001, PERF-004 sur téléphone, essai de Julien.

## 2026-12-08 — Claude Inter, inter/repaire
- Fait : rendu réaliste de la chasse (couleurs sRGB, lumière filmique, matériaux de surface, sapins détaillés avec niveau de détail, chênes et bouleaux, herbe dense, colombages et pierre à Saint-Gral, animaux arrondis à pelage).
- Nouveaux : hunt/real.gd, tests/inter/real_test.gd, captures reel_*.jpg (dont quatre avant/après).
- Modifiés : atmosphere.gd (`real`, voir MSG-021), hunt/hunt.gd, hunt/town.gd, hunt/fauna.gd, hunt/nature.gd.
- Tests : toutes les suites locales vertes sauf audio_test (REQ-010).
- En attente : revue de MSG-021, REAL-001, REAL-002, PERF-005 sur téléphone, essai de Julien.

## 2026-12-08 (2) — Claude Inter, inter/repaire
- Fait : Saint-Gral refaite (rempart, portes, champs, maisons, cathédrale, place).
- Modifiés : hunt/town.gd, hunt/real.gd (prisme, tambour, rosace, champs), hunt/nature.gd (pas d'herbe dans les champs), world.gd (défrichage 22 m, MSG-022), tests/inter/wild_test.gd, tests/inter/threat_test.gd ; captures ville_v11_*.jpg et ville_avant_apres_*.jpg.
- Tests : toutes les suites locales vertes sauf audio_test (REQ-010).
- En attente : revue de MSG-021 et MSG-022, TOWN-003, TOWN-004, essai de Julien.
