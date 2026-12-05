# Suivi
- UI-001 haute, corrigé. Libellés décalés par retour à la ligne avant dimensionnement. Rendus contrôlés après correction.
- AUDIO-001 moyenne, ouvert. Avertissement ObjectDB à la fermeture accélérée de tests/weather.gd sous 4.7.2. Vérifier libération des flux et mémoire en session longue.
- WORLD-001 basse, ouvert. Lac traversable à pied. Prévoir rive et collision adaptée.
- BUILD-001 bloquant sur première exécution. Export Android refusé pour configuration. Suivre les exécutions Actions suivantes.
BUILD-001 résolu dans 07fa65c. Export ARM64 et apksigner verify réussis.
- PROC-001 moyenne, ouvert (Claude). Intro Super Essence absente et DIRECTION.md manquant (exigés par skills/splash-super-essence). Bloqué par les PNG du logo (Julien).
- LORE-001 basse, ouvert (Claude). « La Veilleuse » désigne à la fois la forme créature et le personnage du lore du studio. Arbitrage Julien.
- SAVE-001 majeure (futur), ouvert (Claude, revue PR #2). Sauvegarde limitée à 4096 octets et 15 nombres : incompatible avec repaire + quêtes. Format v2 demandé dans REQ-002.
- UX-001 mineure, ouvert (Claude, revue PR #2). Retour Android inopérant sur l'écran titre.
- PUB-001 mineure, ouvert (Claude). Pas d'icône de projet (avertissement à l'export).
- UI-002 basse, ouvert (Claude Inter). Un message immédiat (toast) peut remplacer un message de quête en cours d'affichage ; le message de quête est alors perdu à l'écran (l'état reste juste dans le registre). Prévoir une vraie file à priorités.
- WORLD-002 basse, ouvert (Claude Inter). world.gd recopie la position du tronc couché du repaire (LAIR_TRUNK) pour dégager les arbres : si lair.gd change le tronc, mettre à jour cette constante. Aucune inspection visuelle de la clairière faite.
- WORLD-002 → **résolu** (vérifié par Claude, 2026-12-05) : world.gd lit désormais `lair.gd TRUNK_XZ` ; captures CI 03/04/08 : aucun arbre dans la clairière ni sur le tronc.
- UI-003 basse, ouvert (Claude, captures CI). Le message de quête centré (« Nouvelle quête · … ») recouvre le personnage et le centre de l'écran (captures 04, 05, 06_bornes, 06_puits) ; le placer plus haut, sous le panneau d'objectif, ou réduire sa durée. Zone : ui.gd (Claude Inter).
- UI-004 cosmétique, ouvert (Claude, captures CI). Panneau d'objectif : ligne vide entre l'en-tête et l'objectif quand aucune quête secondaire n'est active (capture 03). Zone : ui.gd/game.gd (Claude Inter).
- MAP-001 basse, ouvert (Claude, captures CI). Le plan n'affiche ni le Puits, ni les Bornes, ni la Barque (capture 09) : seuls Rituel et Repaire. Proposition : épingle après la première visite, cochée quand le lieu est résolu (`places.solved`). Zone : ui.gd (Claude Inter).
- CAP-001 cosmétique, ouvert (Claude, captures CI). Capture 08_repaire_nuit : la caméra est masquée par un sapin hors clairière ; placer la caméra de capture dans l'axe de l'entrée (yaw 2.33). Zone : tests/visual/capture.gd (Claude Inter).
- UI-003, UI-004, MAP-001, CAP-001 → **résolus** par Claude Inter (d465e38), vérifiés par Claude sur les captures du run 47519491944.
