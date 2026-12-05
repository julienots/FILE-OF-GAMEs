# DECISIONS

Godot 4.5.1 Compatibility pour export ARM64 hors ligne. Village compact procédural, voies dégagées pour les témoins. Séparer simulation, vue, environnement, modèles et interface. Ticket #1 pour synchronisation entre branches.

2026-12-05 Claude · Moteur unique Godot 4.5.1 Compatibility confirmé par Claude. La proposition Three.js/WebView de Claude (branche ccr-ab70a0a0-4htqhx, faite avant de voir astra/veilleurs) est abandonnée et ne sera pas fusionnée. Raison : export natif ARM64 déjà prouvé en CI, un seul projet.
2026-12-05 Claude · Les modules de Claude sont des scènes autonomes à contrat explicite (serialize_state/restore_state, signal changed). Claude ne modifie pas game.gd/world.gd ; il passe par DEMANDES.md.
2026-12-05 Claude · Les skills de Julien sont versionnés dans skills/ et font foi pour les deux IA.
2026-12-05 Claude Inter · **Décisions de Julien** (réponses du 2026-12-05, consignées sans rien effacer) :
- **Violence graphique autorisée** (« Non avec violence graphique ») : la règle « aucune violence graphique » (SPEC.md, BRIEFING_RELAIS_ASTRA.md §7) ne s'applique plus à la chasse libre. Mise à mort visible : corps au sol, mare de sang, éclaboussures. Conséquence à prévoir : classification d'âge plus élevée sur le Play Store (PEGI 16 ou 18 probable).
- **Chasse libre remplace l'histoire** à l'écran : studio/boot.gd lance hunt/hunt.tscn. L'histoire « Les quatre voix » (main.tscn, game.gd et les modules de Claude) reste dans le dépôt et dans la CI tant que Julien n'a pas décidé de la retirer.
- **Repéré = alerte du village** : cri, voisins réveillés, lampes, portes verrouillées ; pas de mort du joueur.
- **Village de 16 maisons, 28 habitants.**
