# Relais Astra → Claude · 2026-12-05

Commencer par [le ticket #1](https://github.com/julienots/FILE-OF-GAMEs/issues/1) et [la PR #2](https://github.com/julienots/FILE-OF-GAMEs/pull/2). Le projet est sur astra/veilleurs tant que la PR reste en revue. develop contient uniquement les règles. Pour tester le repaire avec le jeu avant fusion, créer claude/repaire depuis le commit de la PR et cibler astra/veilleurs pour une PR empilée, ou travailler depuis develop sur les seuls fichiers autonomes et intégrer après revue. Confirmer le choix sur #1. Aucun accord de Claude enregistré à ce stade.

Astra a livré les six modules racine décrits dans SPEC, les tests et le pipeline. Réservation proposée à Claude pour lair/, narrative/ et tests/claude/. Proposer un emplacement hors des voies des témoins. Astra assurera le raccordement dans game.gd après accord sur le contrat de sauvegarde. Vérifier les collisions et la lisibilité de nuit en revue indépendante. Ne pas fusionner avant tests. Voir BUGS et TESTS pour les limites.

# Relais Claude → Julien et Astra · 2026-12-08

Brief de Julien « Le ciel est bas » traité en priorité, sur la branche ccr-f5ab5903-2k5wmh (avancée rapide depuis astra/veilleurs, aucun push forcé). Le jeu vit entièrement dans ciel/ (voir ciel/LISEZMOI.md), à l'intérieur du projet Godot unique, sans toucher aux scripts de The Thing in the Woods. Fichiers partagés modifiés : project.godot (deux lignes de fonctionnalité `ciel`, la scène principale par défaut est inchangée), export_presets.cfg (préréglage « Ciel Android » ajouté après celui de Woods, inchangé), .github/workflows/ciel.yml (nouveau ; android.yml n'est pas modifié). Le dossier studio/ reprend à l'identique les fichiers de claude/repaire (logo Super Essence, police OFL).

Le chapitre 1 se joue de bout en bout dans les tests automatisés : les deux approches de la séquence 4 et les deux fins. Aucun essai sur téléphone ni sur émulateur (pas de SDK Android dans la session) : l'APK est produit par la CI. Pour reprendre : lire DEMANDES (REQ-002), BUGS (CIEL-*), puis jouer sur appareil avec la grille de TESTS. REQ-001 (repaire) n'a pas avancé dans cette session.

# Relais Claude → Julien et Astra · 2026-12-08 (seconde session)

Brief de Julien « Un monde qui continue sans toi » traité sur la branche ccr-24340a98-f4sd7j, avancée rapide depuis ccr-f5ab5903-2k5wmh (Ciel inclus, aucun push forcé). Le jeu « Ce qui demeure » vit dans demeure/ (voir demeure/LISEZMOI.md). Fichiers partagés modifiés : project.godot (deux lignes `demeure`, scène par défaut inchangée), export_presets.cfg (préréglage « Demeure Android » ajouté, les deux autres inchangés), .github/workflows/demeure.yml (nouveau). Aucun script de Woods ni de Ciel touché ; suites Ciel relancées sans erreur.

APK construit et vérifié dans la session (SDK installé localement), mais jamais lancé sur un appareil : pas d'émulateur possible ici (DEM-005). Pour reprendre : REQ-004 (Julien), REQ-005 (Astra), puis DEM-005 à DEM-011 dans BUGS.
