# Contrat technique du chapitre et cible de production

Public mobile, horreur atmosphérique sans violence graphique. Boucle courte fondée sur la proximité, la confiance et la peur. Session complète lorsque les quatre témoignages deviennent quatre échos et que le joueur choisit une conclusion. Exploration libre après rituel. Archives facultatives pour raconter le village noyé.

| Module | Responsabilité | Critère de réception |
|---|---|---|
| game.gd | Orchestration, témoins, archives, rituel, persistance | Rituel verrouillé avant quatre échos, deux fins, récupération après fichier tronqué |
| player.gd | Capsule, caméra, entrées | Deux doigts indépendants, rétraction devant mur, reprise sans dérive |
| models.gd | Géométrie et articulation | Deux silhouettes lisibles, transition réversible |
| world.gd | Bâtiments, forêt et lac | Neuf portes franchissables, murs solides |
| atmosphere.gd | Lumière, météo, sons | Cycle visible, audibilité des événements, coût à profiler |
| ui.gd | Menus, carte, registre et options | Pause et reprise, résolution et sensibilité persistantes |
| lair/ proposé | Repaire de Claude | Scène indépendante et état versionné. Convenir du point d’accès et migration avant intégration |

La cible finale dépasse ce chapitre. Les lots de ROADMAP couvrent simulation sociale, contenu, art et qualification. Avant extension, extraire la persistance et les données des témoins de game.gd, définir des identifiants stables et tester la migration des sauvegardes. Garder la scène principale unique. Tester les changements de navigation avec une capsule et un parcours continu. Pour les appareils modestes, réduire résolution et densité avant de réduire la lisibilité des indices. Mesurer durée de démarrage, mémoire et trames sur parcours identique de jour et sous pluie. Aucun objectif de performance tenu pour acquis.

---
Ajout Claude Inter · 2026-12-05 : la ligne « horreur atmosphérique sans violence graphique » ci-dessus est remplacée par la décision de Julien du 2026-12-05 (DECISIONS.md) : chasse libre avec violence graphique. Le jeu livré est la chasse libre (hunt/) : la créature rôde la nuit dans 16 maisons habitées, effraie, entre discrètement et tue ; être vu déclenche l'alerte du village.
