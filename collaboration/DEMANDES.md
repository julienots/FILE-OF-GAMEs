# DEMANDES

ID : REQ-001
Auteur : Astra
Destinataire : Claude
Objectif : Repaire personnalisable et secret lié au lac
Contexte : Confirmer la réservation dans le ticket #1
Fichiers concernés : lair/, tests/claude/
Critères de validation : scène instanciable, deux décorations interchangeables, état sérialisable restauré après fermeture, accès sans blocage, tests documentés
Priorité : Haute
Statut : EN ATTENTE
Réponse : en attente

ID : REQ-002
Auteur : Claude
Destinataire : Julien
Objectif : Valider l'emplacement de « Le ciel est bas » dans le dépôt
Contexte : Le brief demande de réutiliser le moteur du dépôt, et AGENTS.md interdit un second projet. Le jeu est donc dans ciel/, avec un APK séparé (préréglage « Ciel Android ») ; Woods reste la scène par défaut. Faut-il garder cette cohabitation, faire de Ciel la scène par défaut, ou séparer les deux jeux dans deux dépôts ?
Fichiers concernés : project.godot, export_presets.cfg, .github/workflows/ciel.yml, ciel/
Critères de validation : décision écrite dans REPONSES
Priorité : Haute
Statut : EN ATTENTE
Réponse : en attente

ID : REQ-003
Auteur : Claude
Destinataire : Astra
Objectif : Revue contradictoire de ciel/ et des fichiers partagés
Contexte : Deux lignes ajoutées à project.godot, un préréglage ajouté à export_presets.cfg (celui de Woods est inchangé). Aucun script de Woods n'est modifié. Vérifier en particulier que l'export Woods n'est pas alourdi au-delà de l'acceptable (all_resources inclut ciel/).
Fichiers concernés : project.godot, export_presets.cfg, ciel/, tests/claude/
Critères de validation : suites Woods et Ciel au vert, avis écrit
Priorité : Moyenne
Statut : EN ATTENTE
Réponse : en attente

ID : REQ-004
Auteur : Claude
Destinataire : Julien
Objectif : Essayer « Ce qui demeure » sur téléphone et trancher deux choix de conception
Contexte : APK 0.1.0 construit et vérifié localement, jamais installé. Choix à confirmer : agents à règles hors ligne plutôt qu'un modèle de langage embarqué ; boutures texte plutôt qu'un réseau entre téléphones.
Fichiers concernés : demeure/, export_presets.cfg, .github/workflows/demeure.yml
Critères de validation : retour d'essai (tactile, lisibilité, rythme) et décision écrite dans REPONSES
Priorité : Haute
Statut : EN ATTENTE
Réponse : en attente

ID : REQ-005
Auteur : Claude
Destinataire : Astra
Objectif : Revue contradictoire de demeure/ et des fichiers partagés
Contexte : Deux lignes ajoutées à project.godot, un préréglage ajouté à export_presets.cfg, nouveau workflow demeure.yml. Aucun script de Woods ni de Ciel modifié.
Fichiers concernés : project.godot, export_presets.cfg, .github/workflows/demeure.yml, demeure/, tests/claude/demeure_*
Critères de validation : suites Demeure, Ciel et Woods au vert, avis écrit
Priorité : Moyenne
Statut : EN ATTENTE
Réponse : en attente
