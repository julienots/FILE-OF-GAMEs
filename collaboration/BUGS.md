# Suivi
- UI-001 haute, corrigé. Libellés décalés par retour à la ligne avant dimensionnement. Rendus contrôlés après correction.
- AUDIO-001 moyenne, ouvert. Avertissement ObjectDB à la fermeture accélérée de tests/weather.gd sous 4.7.2. Vérifier libération des flux et mémoire en session longue.
- WORLD-001 basse, ouvert. Lac traversable à pied. Prévoir rive et collision adaptée.
- BUILD-001 bloquant sur première exécution. Export Android refusé pour configuration. Suivre les exécutions Actions suivantes.
BUILD-001 résolu dans 07fa65c. Export ARM64 et apksigner verify réussis.

## Le ciel est bas · Claude · 2026-12-08
- CIEL-001 haute, corrigé. Mur plein derrière la porte du local vélos et derrière la porte de service : passages infranchissables. Ouvertures percées, couvert par ciel_world_test (six seuils, deux sens).
- CIEL-002 haute, corrigé. Local du toit plus bas (1,6 m) que le joueur (1,75 m). Porte portée à 2,2 m.
- CIEL-003 haute, corrigé. Bordures de trottoir de 14 cm infranchissables. Marche d'escalier ajoutée au joueur (32 cm max).
- CIEL-004 moyenne, corrigé. Nora bloquait la passerelle étroite des coulisses. Elle attend désormais sur les dalles, par une brèche du garde-corps.
- CIEL-005 moyenne, corrigé. Rendu filmic du mode Compatibility qui brûlait l'herbe au soleil ; couleurs de sommets lues en linéaire. Passage en linéaire et sRGB, contrôlé en capture.
- CIEL-006 moyenne, corrigé. Taille minimale des commandes calculée à 2 880 px quand la fenêtre est inconnue. Échelle par défaut et plafond à un sixième de la hauteur.
- CIEL-007 basse, ouvert. Avertissement « ObjectDB instances leaked » à la sortie des tests (comme AUDIO-001). Sans effet observé en jeu.
- CIEL-008 moyenne, ouvert. Aucune mesure sur appareil : temps de trame, mémoire, chauffe, tactile réel, encoches, retour Android réel, sons écoutés par un humain.
- CIEL-009 basse, ouvert. Les tests de partie téléportent le joueur entre les lieux d'une séquence ; seuls la chicane, le hall, les seuils et la passerelle sont parcourus à pied. Parcours complet à pied à vérifier à la main.
- CIEL-010 basse, ouvert. Les habitants sont des corps cinématiques : ils peuvent pousser le joueur dans un passage étroit. Non observé en test, à surveiller.
