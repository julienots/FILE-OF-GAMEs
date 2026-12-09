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

## 2026-12-06 — Six créatures et manoir vivant (Julien, consigné par Claude Inter)
- Julien : « 6 monstres différents, ultra terrifiants, pas pareils » et « une maison principale ultra complète avec étage, grande de l'intérieur, des habitants qui bougent, vivent, regardent, font leur vie ».
- Choix de Claude Inter (à confirmer par Julien) : les six créatures sont jouables et se choisissent sur l'écran titre (bouton « Créature »). Chacune a sa silhouette, son allure (gabarit d'animation propre) et son caractère de chasse : vitesse, bruit des pas, rayon d'Effrayer, allonge. Le choix est sauvegardé.
- Le manoir des Verne est la maison 16, au bout de la grand-rue (sud), seulement dans la chasse : le monde de l'histoire n'est pas modifié (world.gd : `manor_site` faux par défaut).

## 2026-12-06 — Cave, grenier, saut, épouvante (Julien, consigné par Claude Inter)
- Julien : « on ne peut pas sauter et pas changer de monstre, améliore le réalisme et la logique » puis « un sous-sol et un grenier dans leur maison, on doit pouvoir tuer, encore plus effrayant, ambiance horreur vraiment ».
- Choix de Claude Inter (à confirmer par Julien) : changer de créature depuis la pause plutôt que remettre l'écran titre (le chargement mène directement au jeu, BOOT-002). Espace saute dans la chasse, le pouvoir passe sur C (l'histoire garde Espace pour le pouvoir). Les enfants se cachent au grenier et à la cave : des cachettes qui deviennent des pièges. L'épouvante est un nœud à part (hunt/dread.gd) qui ne modifie aucun système existant, sauf la variable `atmosphere.dread` (0 hors de la chasse, donc l'histoire est inchangée).

## 2026-12-06 — Gore, IA, carte (Julien, consigné par Claude Inter)
- Julien : « plus gore et plus complet, IA complète, rends le jeu super cool et plus horrifique, des IA plus intelligentes, une vraie map ».
- Choix de Claude Inter (à confirmer par Julien) : le gore reste en volumes simples (pas de démembrement), cohérent avec le style ; le ralenti se coupe avec « Mouvement réduit ». Les veilleurs sont des humains à part (ids 100+) et non des habitants : ils ne changent pas le compte « Habitants 34 ». Ils ne se battent pas, ils éclairent et donnent l'alarme. Les corps cachés (bois loin des allées et des maisons, cave du manoir) échappent à la découverte de l'aube mais restent visibles d'un habitant ou d'un veilleur qui passe. La carte montre seulement les habitants que la créature « sent » à moins de 25 m, pour garder la tension.
- Note : la branche d'Astra s'appelle astra/veilleurs mais ne contient pas de veilleurs à ce jour (derniers commits : alpha et CI) ; les veilleurs de la chasse sont dans hunt/watch.gd. Si Astra en prépare d'autres, à fusionner ensemble.

## 2026-12-06 — Lore, grande carte, géant, méchants (Julien, consigné par Claude Inter)
- Julien : « crée un lore, une histoire animée, une plus grande map, plus de peur… un géant ultra horrifique et des méchants ».
- Choix de Claude Inter (à confirmer par Julien) : le lore de la chasse (hunt/lore.gd) reprend les éléments déjà présents (le déversoir, les Verne, le glas, l'Écho) et ajoute l'Ordre de Saint-Gral et le Grand Noyé ; il ne modifie pas narrative/ (zone de Claude). L'agrandissement de la carte est réservé à la chasse (`world.wide` faux par défaut : l'histoire garde son monde de ±56 m). Les méchants sont des humains armés qui blessent la créature : la créature a donc une vie, et mourir ne fait pas perdre la partie (réveil au repaire, alerte qui baisse un peu) pour ne pas casser le rythme sur téléphone. Le géant ne peut rien contre une créature réfugiée dans une maison : les maisons, terrain de chasse, deviennent aussi des abris.

## 2026-12-07 — Monde immense, ville, chasse, campagne (Julien, consigné par Claude Inter)
- Julien : « encore plus gore, un but, une histoire, une ville, une grande map, chasser, un monde nature avec animaux, super grand ».
- Choix de Claude Inter (à confirmer par Julien) : la campagne (hunt/story.gd) suit le lore de la chasse (Ordre, Grand Noyé) et se termine à la Fosse du Noyé, la nuit, avec les dix pages ; ensuite le jeu reste libre. La ville s'appelle Saint-Gral, comme l'Ordre. Le monde n'est agrandi qu'en mode large (`world.wide`) : l'histoire et world_test ne changent pas.
- Performance : distances d'affichage limitées (lots de 48 m visibles jusqu'à environ 130 m, caméra à 135 m) et herbe désactivée au réglage le plus bas, pour rester près de la v8.

## 2026-12-08 — Rendu réaliste (Julien, consigné par Claude Inter)
- Julien : « je veux plus réaliste ».
- Choix de Claude Inter (à confirmer par Julien) : réalisme visuel d'abord (couleurs, lumière, matériaux, silhouettes), sans changer les règles du jeu. Tout passe par la chasse : world.gd n'est pas modifié, atmosphere.gd reçoit un réglage `real` faux par défaut, l'histoire garde son rendu.
2026-12-09 Claude · **Le Registre** (validé par Julien : « A go ») : moteur SQL en GDScript dans le projet unique, pas de JavaScript ni de WebView. La comparaison avec SQLite se fait hors du jeu (Python en CI) ; le téléphone rejoue les cas générés et compare. Format de fichier versionné (`REGISTRE v1`, format 1). Écritures différées + journal d'annulation (choix plus simple qu'un WAL, adapté à des sauvegardes de jeu).
