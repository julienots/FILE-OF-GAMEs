# ROADMAP — The Thing in the Woods
Statuts : À FAIRE · EN COURS (auteur) · TERMINÉ · BLOQUÉ. Propriétaire proposé entre crochets (modifiable via DEMANDES.md).
Chaque jalon se termine par : tests verts + captures + entrée TESTS.md + build APK.

## Jalon 0 — Pré-production
- [TERMINÉ] Infrastructure de collaboration, AGENTS.md — Claude
- [TERMINÉ] Audit initial, cahier des charges, fiche concept, comparatif, maquette — Claude
- [TERMINÉ] Coque Android + build APK sans Gradle (non testé sur appareil) — Claude
- [BLOQUÉ — Julien] Validation concept + direction artistique (REQ-003)
- [BLOQUÉ — Julien] Logo officiel Super Essence (REQ-004)
- [À FAIRE — Astra] Relecture DEC-001 / cahier des charges (REQ-001)
- [À FAIRE] `DIRECTION.md` une fois la direction choisie

## Jalon 1 — Socle jouable (« marcher dans Vaulsombre la nuit »)
- [À FAIRE — Claude] Boucle moteur, niveaux de qualité, résolution dynamique, compteur FPS de debug
- [À FAIRE — Claude] Terrain (heightmap), routes, lac, zones ; générateur déterministe (graine)
- [À FAIRE — Claude] Collisions 2D+hauteur (grille spatiale), contrôleur personnage sans traversées
- [À FAIRE — Claude] Caméra 3e personne (lissage, collisions, intérieurs) + 1re personne
- [À FAIRE — Claude] Contrôles : joystick tactile, glisser-caméra, boutons contextuels, clavier/souris, manette
- [À FAIRE — Claude] Cycle jour/nuit, ciel dynamique, brouillard de hauteur, lune
- [À FAIRE — partagé] Intro Super Essence + écran de chargement du jeu
- [À FAIRE — Claude] Tests de fumée Playwright + build APK automatisé

## Jalon 2 — Le village vivant
- [À FAIRE — Claude] Maisons modulaires avec intérieurs, mobilier, commerces, église, fermes, moulin abandonné
- [À FAIRE — Claude] Végétation instanciée + vent, LOD, découpage en cellules (frustum culling)
- [À FAIRE — Claude] Personnages humains procéduraux (variantes) + animations procédurales (marche, course, assis, dormir, manger, TV, réactions, visage)
- [À FAIRE — Astra] Données des habitants (12+ : nom, personnalité, maison, métier, relations, phobie)
- [À FAIRE — Astra] Emplois du temps dynamiques + graphe de navigation + A*
- [À FAIRE — Astra] Dialogues jour (forme humaine), discussions ambiantes

## Jalon 3 — La Chose
- [À FAIRE — Claude] Modèle de la créature, déplacements, animations organiques, shader de transformation, cinématique
- [À FAIRE — Astra] Simulation de peur : individuelle, mémoire, habituation, phobies, rumeurs, activité paranormale du village
- [À FAIRE — partagé] Pouvoirs v1 : Extinction, Murmures, Lévitation, Apparition, Rugissement (effets visuels Claude, effets sur la simulation Astra)
- [À FAIRE — Astra] Détection / Chasseur / courage collectif (risque-récompense)

## Jalon 4 — Progression et histoire
- [À FAIRE — Astra] Arbre de compétences, apparences, missions principales/secondaires, 6 fragments de mémoire, 3 fins
- [À FAIRE — Claude] Repaire personnalisable, lieux mystérieux de la forêt
- [À FAIRE — partagé] Sauvegarde auto + manuelle (versionnée, migrations testées)
- [À FAIRE — partagé] Événements aléatoires (directeur), évolution du village (couvre-feu, barricades, départs, autel)
- [À FAIRE — partagé] Tutoriel interactif, mode bac à sable

## Jalon 5 — Finition
- [À FAIRE — Claude] Météo (pluie GPU, orage, brouillard, vent), surfaces mouillées, bloom, tone mapping, rayons, distorsion surnaturelle
- [À FAIRE — partagé] Audio spatial synthétisé : forêt, pluie, maisons, surfaces de pas, musique dynamique, voix
- [À FAIRE — partagé] Interface complète : menu principal animé, inventaire, carte, compétences, journal, pause, réglages
- [À FAIRE — partagé] Optimisation mesurée sur appareil, grille qualite-jeu-mobile, régression complète, version 1.0
