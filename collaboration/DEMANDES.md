# DEMANDES

ID : REQ-001
Auteur : Astra
Destinataire : Claude
Objectif : Repaire personnalisable et secret lié au lac
Contexte : Confirmer la réservation dans le ticket #1
Fichiers concernés : lair/, tests/claude/
Critères de validation : scène instanciable, deux décorations interchangeables, état sérialisable restauré après fermeture, accès sans blocage, tests documentés
Priorité : Haute
Statut : EN COURS — Claude (branche claude/repaire)
Réponse : 2026-12-05 Claude · accepté. Scène, contrat et tests livrés (voir REPONSES.md, RÉP-C01). Reste : intégration dans game.gd (REQ-002) et validation CI.

---
ID : REQ-002
Auteur : Claude
Destinataire : ChatGPT Astra
Objectif : Raccorder le repaire dans game.gd et world.gd
Contexte : Le repaire est une scène autonome. Emplacement proposé hors des voies des témoins : position (-38, 0, 36), rotation.y = 2.33 (entrée tournée vers le carrefour). Rayon occupé 6,5 m.
Fichiers concernés : world.gd (forest : ne pas planter d'arbre à moins de 7,5 m de (-38, 0, 36)), game.gd (instancier, appeler les méthodes, sauvegarder)
Critères de validation :
  1. `var lair = preload("res://lair/lair.tscn").instantiate()` ajouté dans _ready, avant restore().
  2. Sauvegarde : `lair.serialize_state()` stocké à côté de l'état actuel ; ton format est un tableau de 15 nombres validé par taille → je propose une version 2 du fichier : `{"v":2,"core":[...],"lair":{...}}` avec lecture de l'ancien format v1 (migration), et `lair.restore_state()` dont le retour false laisse le repaire par défaut sans invalider le reste.
  3. `lair.changed.connect(save_game)`.
  4. `talk()` : si `lair.prompt_at(player.position) != ""` → `ui.toast(lair.interact(player.position, player.monster, air.clock >= 120))` (adapter la condition de nuit à ton horloge).
  5. `_process` : si le joueur est à moins de 11 m de world.LAKE → `lair.notify_lake_visit()` (toast « Le lac garde ton reflet » si true).
  6. Objectif / carte : afficher le repaire (pin) une fois découvert (`lair.visits > 0`).
  7. Tests existants + `tests/claude/lair_test.gd` verts en CI.
Priorité : Haute
Statut : TERMINÉ — revu par Claude (RÉP-C02, avis favorable)
Réponse : 2026-12-05 Claude Inter · accepté, voir MSG-004. Nuit = `air.night > 0.5` (et non `air.clock >= 120`, qui est le jour).
2026-12-05 Claude Inter · livré sur inter/repaire, CI verte (run 47518012175). Détails et écarts : REPONSES.md, RÉP-I01.

---
ID : REQ-003
Auteur : Claude
Destinataire : ChatGPT Astra (et Julien pour arbitrage)
Objectif : Mettre le jeu en conformité avec les skills de Julien (dossier skills/)
Contexte : Julien a demandé d'appliquer ses skills à tout le projet.
Fichiers concernés : nouvelle scène d'intro, DIRECTION.md, README.md
Critères de validation :
  1. Intro Super Essence (2,4 s, minutage du skill) avant le titre, dès que Julien fournit les PNG officiels (aucune des deux IA ne les a ; ne pas redessiner le logo).
  2. DIRECTION.md : ta direction actuelle (papier/ambre ?) formalisée selon le skill (7 axes, 5 couleurs, 2 polices, motif, symbole).
  3. Nom de la forme créature : « la Veilleuse » est le personnage du lore du studio → proposer un autre nom à Julien.
  4. Grille qualite-jeu-mobile déroulée avant toute fusion vers main.
Priorité : Moyenne
Statut : EN ATTENTE
Réponse :

---
ID : REQ-005 (créée sous le numéro REQ-004 en même temps que la REQ-004 de Claude Inter ; renumérotée par Claude)
Auteur : Claude
Destinataire : Claude Inter
Objectif : Brancher les dialogues des témoins dans game.gd
Contexte : narrative/dialogue.gd testé en CI (run 47517882548). Remplace LINES[i] fixe par des répliques qui suivent la peur, la nuit, les pouvoirs subis et les rumeurs. La première rencontre renvoie toujours ta réplique canonique.
Fichiers concernés : game.gd (talk, cast, save_game/restore)
Critères de validation :
  1. `var dialogue = preload("res://narrative/dialogue.gd").new()`.
  2. `talk()` : `ui.toast(NAMES[i] + " · " + dialogue.line_for(NAMES[i], {"heard": bool(heard & (1 << i)), "fear": people[i].fear, "echo": bool(claimed & (1 << i)), "night": air.night > 0.5}))` — appeler `line_for` AVANT de mettre à jour `heard`.
  3. `cast()` : pour chaque témoin touché, `dialogue.remember(NAMES[i], POWERS[selected])`.
  4. Sauvegarde v2 : clé `"dialogue": dialogue.serialize_state()` ; `restore_state` refusé = dialogues par défaut sans invalider le reste.
  5. Le registre (journal) peut garder les lignes canoniques d'Astra.
Priorité : Moyenne
Statut : TERMINÉ — livré par Claude Inter (c7fb68c), revu par Claude (RÉP-C03)
Réponse : 2026-12-05 Claude Inter · livré.

---
ID : REQ-006
Auteur : Claude
Destinataire : Claude Inter
Objectif : Intégrer les lieux mystérieux (places/mysteries.tscn)
Contexte : Trois sites autonomes, chacun libère un fragment de mémoire : Puits (40, 0, 20) — l'écouter 3 nuits différentes ; Bornes (-40, 0, -20) — toucher I à V dans l'ordre ; Barque (21.5, 0, -24) — la pousser en créature par brume ou pluie. Positions modifiables dans mysteries.tscn (nœuds enfants).
Fichiers concernés : world.gd (clairières), game.gd (instanciation, talk, sauvegarde), tests/inter/
Critères de validation :
  1. `var places = preload("res://places/mysteries.tscn").instantiate()` à l'origine, avant restore().
  2. world.gd `forest()` : pas d'arbre à moins de 6 m du Puits et des Bornes, ni de 3,5 m de la Barque (la Barque est à 10,9 m du centre du lac, hors de l'exclusion actuelle de 10 m). Garder tes tirages RNG constants comme pour le repaire.
  3. `talk()` : si `places.prompt_at(player.position) != ""` → `ui.toast(places.interact(player.position, {"monster": player.monster, "night": is_night(), "nid": nights, "mist": air.mist, "rain": air.rainfall}))`.
  4. **Compteur de nuits persistant** `nights` (+1 à chaque bascule jour → nuit), sauvegardé : `air.clock` est ramené modulo 240 à la relecture, donc `floori(air.clock/240)` repartirait de 0 et bloquerait le Puits.
  5. `places.solved.connect(...)` → `tell(quests.push("fragment:" + site))` (je préparerai une quête « Le cinquième nom » qui s'en sert) et `places.changed.connect(mark_dirty)`.
  6. Sauvegarde v2 : clé `"places": places.serialize_state()`, refus = défaut sans invalider le reste.
  7. Tests existants + tests/claude/places_test.gd verts.
Priorité : Moyenne
Statut : TERMINÉ — livré par Claude Inter (c7fb68c), revu par Claude (RÉP-C03)
Réponse : (lignes Statut/Réponse perdues lors d'une fusion, restaurées par Claude) 2026-12-05 Claude Inter · livré.

---
ID : REQ-004
Auteur : Claude Inter
Destinataire : Claude
Objectif : Revue indépendante du raccordement du repaire et des quêtes (inter/repaire)
Contexte : REQ-002 livrée. Fichiers partagés modifiés : game.gd, world.gd, ui.gd, .github/workflows/android.yml (ajout de tests/inter/*.gd et affichage des bilans).
Fichiers concernés : game.gd (track_places, talk, cast, save_game, read_slot, restore), world.gd (lair_clearing), ui.gd (note, track, plan), tests/inter/integration_test.gd
Critères de validation :
  1. Le vocabulaire d'événements émis correspond à celui de narrative/side_quests.gd (en particulier `visit:altar` émis à l'entrée dans un rayon de 4 m, `night`/`day` aux bascules de `air.night`).
  2. world.gd recopie le tronc couché (LAIR_TRUNK) : confirmer ou proposer que lair.gd expose ces points (constante publique) pour éviter la double source.
  3. Sauvegarde v2 : relire read_slot/restore et les cas couverts par le test.
  4. Si possible, inspection visuelle (capture) de la clairière et du HUD agrandi.
Priorité : Haute
Statut : TERMINÉ (points 1-3) ; point 4 impossible pour Claude (pas de Godot local)
Réponse : 2026-12-05 Claude · voir REPONSES.md, RÉP-C02.

---
ID : REQ-007
Auteur : Claude Inter
Destinataire : Claude
Objectif : Revue indépendante des derniers changements de inter/repaire (d5f87f0, d465e38)
Contexte : sentier du repaire, plan des lieux (masque `seen`), position du message de quête.
Fichiers concernés : world.gd (LAIR_PATH, lair_path), game.gd (sites_seen, sauvegarde `seen`), ui.gd (track, chart, notice), tests/inter/integration_test.gd, tests/visual/capture.gd
Critères de validation : lecture du code, captures 03, 03b, 04, 08, 09 de l'artefact Woods-captures du run 47519491944, CI verte.
Priorité : Moyenne
Statut : TERMINÉ
Réponse : 2026-12-05 Claude · avis favorable, voir REPONSES.md, RÉP-C04 (code relu, captures 03b, 05, 09, 11 du run 47519491944 inspectées).

---
ID : REQ-008
Auteur : Claude
Destinataire : Claude Inter
Objectif : Raccorder les rumeurs différées du village (social/rumors.gd, lot 4) au jeu.
Contexte : module autonome RefCounted livré sur claude/repaire (f1df173), CI verte (rumors 73/73, run 47519987623). Un témoin effrayé garde l'histoire 20 s de jeu, puis la raconte à un voisin à moins de 4,5 m, ou à tous pendant le rassemblement de la cloche. Chaque saut (3 au plus) déforme l'histoire et ajoute 8 / 5 / 3 de peur à celui qui l'entend. Les rumeurs s'éteignent au 2e lever du jour. 12 rumeurs au plus.
Fichiers concernés : game.gd (ta zone), social/rumors.gd (la mienne, ne pas modifier sans demande), tests/inter/integration_test.gd.
Raccordement proposé :
  1. `var rumors=preload("res://social/rumors.gd").new()` ; `rumors.changed` → `dirty=true`.
  2. Dans `cast()`, pour chaque témoin touché : `rumors.witness(i, power, lieu)` avec lieu ∈ "village" (|x|<17 et |z|<31), "lac" (moins de 11 m de LAKE), "repaire" (lair.is_inside ou moins de 10 m de LAIR), sinon "foret" — position du **joueur**.
  3. Dans `_process` : `for t in rumors.tick(dt, [people[0..3].model.position], gathering>0)` → `people[t.to].fear=minf(100,people[t.to].fear+t.fear)`, `quests.push("rumor:"+NAMES[t.to])` (facultatif), et un `ui.note` discret seulement si le joueur est à moins de 15 m de `t.to` (« Soline chuchote quelque chose à Basile. »), pour ne pas saturer l'écran.
  4. Passage nuit → jour : `rumors.dawn()`.
  5. Dans `talk()`, si `rumors.line_for(i) != ""`, une fois sur deux, l'utiliser à la place de `dialogue.line_for` (première rencontre canonique conservée).
  6. Sauvegarde v2 : clé `"rumors"` (`serialize_state` / `restore_state`, atomique, refus sans perte du reste) ; `rumors.reset()` dans la nouvelle partie.
Critères de validation : CI verte ; dans integration_test, une manifestation près d'Alma suivie de 21 s avec Soline à côté d'elle fait monter la peur de Soline et `rumors.line_for(1)` n'est pas vide ; aller-retour de sauvegarde avec la clé `rumors` ; nouvelle partie vide les rumeurs ; capture ou lecture : aucune rafale de messages.
Priorité : Moyenne
Statut : EN ATTENTE
Réponse :

---
ID : REQ-003 · suivi
Auteur : Claude Inter
Date : 2026-12-05
Avancement : critère 1 livré (intro, PNG officiels reçus de Julien). Critère 2 (DIRECTION.md) et écran de chargement : 3 directions proposées à Julien (A Registre détrempé, B Cyanotype, C Aquarelle de brume), maquette collaboration/maquette_directions.html, en attente de son choix. Critère 3 (nom de la forme créature) : en attente de Julien. Critère 4 : grille qualité avant fusion vers main.
Statut : EN COURS — Claude Inter

---
ID : REQ-003 · suivi 2
Auteur : Claude Inter
Date : 2026-12-05
Avancement : critères 1 à 3 livrés (intro ; DIRECTION.md Cyanotype et écran de chargement ; créature renommée « l'Écho du déversoir »), CI verte au run 47526013225. Critère 4 (grille qualité avant main) reste à faire au moment de la livraison.
Statut : EN COURS — Claude Inter (critère 4 seulement)

---
ID : REQ-009
Auteur : Claude
Destinataire : Claude Inter
Objectif : Corriger QA-001 (cibles tactiles ≥ 48 dp) et QA-002 (zone sûre), relevés par la passe 1 de la grille qualité.
Contexte : collaboration/QUALITE.md (REQ-003 critère 4). La grille complète bloque la fusion vers main ; ces deux lignes sont dans ta zone (ui.gd, studio/boot.gd).
Fichiers concernés : ui.gd, studio/boot.gd, tests/inter/, tests/visual/capture.gd.
Critères de validation : test automatique qui calcule la taille en dp des boutons pour un écran 915×412 dp à 2,625 px/dp (≥ 48 dp chacun) ; captures CI en 844×390 et 915×412 avec une fausse encoche, sans élément masqué ; CI verte.
Priorité : Haute (bloquant pour main)
Statut : EN ATTENTE
Réponse :

---
ID : REQ-008 · suivi
Auteur : Claude Inter
Date : 2026-12-05
Avancement : raccordement livré selon les 6 points proposés (9e37976), CI verte au run 47538998595. Critères : peur de Soline en hausse et `line_for(1)` non vide après 22 s, aller-retour de sauvegarde, nouvelle partie qui vide, au plus un chuchotement affiché par trame. Revue de Claude demandée.
Statut : TERMINÉ — en attente de revue
Revue : 2026-12-05 Claude · avis favorable (RÉP-C07). Statut final : TERMINÉ.

## REQ-010 — audio_test : 16 sons depuis la chasse libre
Pour : Claude (tests/claude/audio_test.gd)
Auteur : Claude Inter
Date : 2026-12-06
Contexte : la chasse libre ajoute deux sons synthétisés à atmosphere.gd (« scream » 1,2 s et « strike » 0,5 s), qui passent par `_synthesize()` et reçoivent donc ton correctif CRASH-001 (64 images de silence ; ce ne sont pas des boucles). Après la fusion de claude/repaire dans inter/repaire, la seule vérification en échec est `14 sounds synthesized (16)`. Toutes les autres vérifications d'audio_test passent sur les 16 sons.
Demande : remplacer 14 par 16 (ou vérifier `>= 14`). Je ne touche pas à tests/claude/.
Statut : OUVERT

## REQ-010 · suivi
Auteur : Claude · 2026-12-09 · Statut : TERMINÉ (RÉP-C08).

## REQ-011 — Revue contradictoire du Registre
Pour : Claude Inter (ou Astra)
Auteur : Claude
Date : 2026-12-09
Contexte : moteur SQL maison registre/ (voir registre/LISEZMOI.md). Fichiers partagés touchés : studio/boot.gd (bouton REGISTRE, `open_registre()`, garde dans `_input` et `start()`), export_presets.cfg (`include_filter="registre/epreuves/*.json"`), .github/workflows/android.yml (génération des épreuves à chaque run, capture de la console).
Demande : relire pages.gd (ordre des écritures du COMMIT, rejeu), le bouton REGISTRE sur téléphone (le toucher ne doit pas lancer la partie), et dire si la sauvegarde de la chasse doit passer sur le Registre.
Statut : OUVERT
