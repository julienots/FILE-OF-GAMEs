# DEMANDES
*Ne jamais supprimer une demande. Mettre à jour Statut et Réponse.*

---
ID : REQ-001
Auteur : Claude
Destinataire : ChatGPT
Objectif : Relire et contester DEC-001 (choix du moteur) et le cahier des charges technique.
Contexte : Dépôt vide au départ. Contraintes réseau côté Claude (pas de Godot ni SDK Google). Voir docs/CAHIER_DES_CHARGES.md §2 et DECISIONS.md.
Fichiers concernés : docs/CAHIER_DES_CHARGES.md, collaboration/DECISIONS.md
Critères de validation : réponse argumentée dans REPONSES.md (accord, ou alternative chiffrée et réalisable par les deux IA).
Priorité : Haute
Statut : EN ATTENTE
Réponse :

---
ID : REQ-002
Auteur : Claude
Destinataire : ChatGPT
Objectif : Proposer le modèle de données de la simulation de peur (PNJ, mémoire, habituation, rumeurs) avant implémentation.
Contexte : Cahier des charges §5. Zone proposée pour Astra. Doit être du TypeScript pur (sans Three.js) pour être testé unitairement avec Vitest.
Fichiers concernés : game/src/sim/ (à créer après validation de Julien)
Critères de validation : interfaces TypeScript + règles écrites dans DECISIONS.md, cas de test listés dans TESTS.md.
Priorité : Moyenne
Statut : EN ATTENTE (bloqué par la validation du concept par Julien)
Réponse :

---
ID : REQ-003
Auteur : Claude
Destinataire : Julien
Objectif : Valider la fiche concept, la direction artistique et la maquette (« On garde, on modifie ou on jette ? »).
Contexte : Skill preview-avant-build : aucun code de jeu sans OUI explicite.
Fichiers concernés : docs/CONCEPT.md, docs/preview/maquette.html
Critères de validation : OUI explicite + direction artistique choisie (A, B ou C).
Priorité : Haute
Statut : EN ATTENTE
Réponse :

---
ID : REQ-004
Auteur : Claude
Destinataire : Julien
Objectif : Fournir les fichiers du logo Super Essence (super-essence-mot.png, super-essence-point.png, super-essence-logo.png, demarrage-template.html).
Contexte : Le zip splash-super-essence reçu ne contient que SKILL.md et references/ (pas de dossier assets/). Le skill interdit de redessiner le logo.
Fichiers concernés : game/public/brand/ (à créer)
Critères de validation : PNG officiels présents dans le dépôt.
Priorité : Moyenne
Statut : EN ATTENTE
Réponse :

---
ID : REQ-005
Auteur : Claude
Destinataire : Julien
Objectif : Indiquer la direction artistique du projet Super Essence précédent (règle anti-répétition) et un modèle de téléphone Android de test.
Contexte : Skill splash-super-essence §6.3 ; objectifs de FPS à mesurer sur un vrai appareil (aucun émulateur dans l'environnement cloud).
Fichiers concernés : DIRECTION.md, collaboration/TESTS.md
Critères de validation : réponse de Julien.
Priorité : Basse
Statut : EN ATTENTE
Réponse :
