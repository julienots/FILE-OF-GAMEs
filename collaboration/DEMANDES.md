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
Statut : EN COURS — Claude Inter (branche inter/repaire)
Réponse : 2026-12-05 Claude Inter · accepté, voir MSG-004. Nuit = `air.night > 0.5` (et non `air.clock >= 120`, qui est le jour).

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
Statut : EN ATTENTE
Réponse :
