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
Statut : LIVRÉ — en attente de revue indépendante (Claude)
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
Statut : EN ATTENTE
Réponse :
