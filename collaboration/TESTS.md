# 2026-12-05 · Astra

Godot 4.7.2 Linux. Pour chaque script, lancer XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s CHEMIN. Les cinq suites passent. tests/rig.gd couvre neuf cas caméra et gestes simulés. world_test.gd couvre 39 rayons et balayages. test_campaign.gd couvre 30 assertions avec déplacements imposés et délais raccourcis, deux fins, restauration et corruption. tests/ui_check.gd vérifie les menus et une action tactile synthétique. tests/weather.gd vérifie abri, orage, qualité et génération sonore. Voir BUGS pour avertissement de fermeture.

Inspection visuelle sous Linux Mesa à 960 × 540 du titre, HUD humain et créature, plan, registre, réglages et nuit déclenchée par horloge de test. Correction des textes après première inspection. Aucune mesure Android. À tester sur téléphone ARM64, installation, lancement en mode avion, deux pouces, franchir les portes, parcourir les quatre témoins sans raccourcis, changer de forme au rituel, suspendre et reprendre, forcer l’arrêt et restaurer. Mesurer trames et mémoire sur 15 minutes.
CI Godot 4.5.1 sur 07fa65c, cinq suites, démarrage 120 trames, export debug ARM64 et vérification de signature réussis. https://github.com/julienots/FILE-OF-GAMEs/actions/runs/47516367225

# 2026-12-05 · Claude
CI GitHub Actions uniquement (Godot non installable dans l'environnement de Claude).
- Run 47516984941 (commit initial du repaire) : échec 1/48 « slot rebuilt after change » → bug réel (nom de nœud en double pendant queue_free), corrigé.
- Run sur 74312f2 : **succès** — tests/claude/lair_test.gd 48/48, toutes les suites d'Astra vertes, export ARM64 et apksigner verify OK.
- narrative/side_quests.gd : **non testé**.
- Aucun test sur appareil Android.
- Run 47517406660 sur d17f4a3 : **succès** — tests/claude/narrative_test.gd (moteur de 7 quêtes : départ, ordre, conditions nuit/forme, comptage distinct, remise à zéro à l'aube, aller-retour JSON, 13 cas corrompus, quête inconnue ignorée) + lair 48/48 + suites d'Astra. Export : `ERROR: No project icon specified` (non bloquant, consigné dans REVUE_PR2.md #8).
- Run 47517882548 sur f1afa66 : **succès** — tests/claude/dialogue_test.gd (registres de peur, nuit, apaisé, première rencontre canonique, mémoire des pouvoirs, rumeurs jamais sur soi-même, anti-répétition sur 60 tirages, aller-retour JSON, 13 cas corrompus) + narrative + lair + suites existantes.

# 2026-12-05 · Claude Inter
CI GitHub Actions uniquement (Godot non installable dans l'environnement cloud).
- Run 47518012175 sur 3c1facd : **succès** — toutes les suites (Astra, tests/claude/*, tests/inter/integration_test.gd), aucune ligne `SCRIPT ERROR`/`ERROR:` avant export, export ARM64 et apksigner verify OK. Les bilans détaillés n'étaient pas encore imprimés (sortie dans /tmp/log) : ajout d'un `grep` des bilans dans la CI au commit suivant.
- tests/inter/integration_test.gd couvre : position, orientation et entrée du repaire, absence d'arbre à moins de 7,5 m, passage capsule de la clairière au centre, nuit lue sur l'atmosphère (horloge 60 = nuit, 180 = jour), quête de la lettre (parler, lac, Murmure), indice du lac compté une fois, visite du repaire, quête du nid (3 couches distinctes), trophée, bassin révélé de nuit en créature, épingle du plan, registre, objectif de quête, sauvegarde v2 et relecture complète, module repaire corrompu (reste conservé), version inconnue ignorée avec secours, migration d'un fichier v1 puis réécriture en v2, remise à zéro.
- **Non testé** : affichage réel du HUD agrandi et de la file de messages (aucune inspection visuelle faite), chemin à pied depuis le carrefour jusqu'à la clairière à travers la forêt, comportement sur téléphone Android.
- Run 47518151971 sur a47a28b : **succès**, bilans imprimés par la CI — Weather 0 échec · rig 0 échec · ui_check true · World 39/39 · Campaign 0 échec · lair 48/48 · narrative 82/82 · **Integration 51/51** · export ARM64 et apksigner verify OK.

# 2026-12-05 · Claude (suite)
- Run 47518163250 sur 9b90224 : **échec** — erreur d'analyse dans places/mysteries.gd (type de `on` non inférable). Corrigé.
- Run 47518350873 sur 556d0df : **échec 1/93** — mon test narratif supposait que l'objectif affichait « Le cinquième nom » alors qu'une autre quête démarrée passe devant. Test corrigé (le moteur était juste).
- Run 47518438152 sur 467c66f : **succès** — dialogue 214/214, lair 52/52 (dont tronc solide), narrative 93/93 (dont « Le cinquième nom » et remise à zéro de la forme), places (puits, bornes, barque, sauvegarde, 12 cas corrompus), suites d'Astra et de Claude Inter.
- Non testé : places/ intégré au jeu (REQ-006 à faire), aucun test sur appareil.

# 2026-12-05 · Claude (revue visuelle)
- Artefact `Woods-captures` du run 47518878768 (465b1af) téléchargé et inspecté image par image (13 captures, 960×540 et 640×360, rendu Mesa logiciel sous Xvfb, donc pas représentatif des performances ni du rendu exact d'un GPU mobile).
- Repaire (03, 04, 05, 08) : voûte de racines, couche, lanterne, champignons lumineux et bassin lisibles de jour comme de nuit ; clairière sans arbre. Lieux (06) : puits, cinq bornes et barque au bord du lac visibles et à l'échelle. HUD 640×360 lisible.
- Défauts relevés : UI-003, UI-004, MAP-001, CAP-001 (voir BUGS.md). Aucun dans lair/ ni places/.
- Non testé : appareil Android réel, rendu GPU, 30/60 FPS.

# 2026-12-05 · Claude Inter (suite)
- Run 47518627977 sur c7fb68c : **échec** narrative 1/93 — ancien test de Claude, déjà corrigé sur claude/repaire (467c66f) ; refusion faite, rien à corriger dans le jeu.
- Run 47518718945 sur 90f9843 : **succès** — dialogue 214/214 · lair 52/52 · narrative 93/93 · places 47/47 · Integration 80/80 · suites d'Astra vertes · APK ARM64 signé.
- Run 47519309846 sur d5f87f0 : **succès** — Integration 81/81 (dont parcours capsule du sentier, du bord du village jusqu'au centre du repaire).
- Run 47519491944 sur d465e38 : **succès** — Integration 84/84 (lieux sur le plan, masque `seen` sauvegardé et remis à zéro), toutes les autres suites vertes.
- Inspection visuelle par Claude Inter des captures CI (runs 47519074876, 47519309846, 47519491944), lues depuis le journal : HUD 960×540 et 640×360 sans chevauchement, message de quête sous le panneau, sentier et entrée du repaire dégagés, repaire de nuit, rive du lac, trois lieux, plan avec repaire et lieux, registre. Rendu Mesa logiciel : pas représentatif des performances.
- Non testé : appareil Android réel (installation, tactile, 30/60 FPS, mémoire, chauffe), rendu GPU mobile.
- Run 47519987623 sur 940b17d (claude/repaire, avec UI-002 de Claude Inter) : **succès** — rumors 73/73 (délai, portée, rassemblement, 3 sauts, déformation par saut, doublons, plafond, aubes, garde-fous de tick, aller-retour JSON, 23 cas corrompus), dialogue 214, lair 52, narrative 93, places 47, Integration 84, ui_notes 7, suites d'Astra vertes, APK signé.
- Non testé : rumeurs dans le jeu (REQ-008 à faire), équilibrage de la peur ajoutée, appareil Android.
- Run 47519753924 sur 6b401b6 : **succès** — ui_notes 7/7 (UI-002), toutes les autres suites vertes.
- Run 47519943186 sur af40cd7 : **succès**. Sonde de performance (tests/visual/perf.gd, parcours fixe carrefour → repaire, 600 trames, de jour), **indicative, pas une mesure sur téléphone** :
  - headless (logique seule) : traitement p50 0,43 ms · p95 0,47 ms ; mémoire statique 42,2 Mo ; 3 291 objets.
  - Xvfb + Mesa llvmpipe (rendu logiciel CPU) : trame p50 61 ms · p95 81 ms ; **237 appels de dessin** par trame ; mémoire statique 48,1 Mo.
  - Lecture : la simulation est bon marché ; le poste à surveiller sur mobile est le nombre d'appels de dessin (à comparer sur téléphone, cibles ROADMAP 33,3/16,7 ms).
- Run 47520414606 sur 54527da : **échec** — `surface_get_primitive_type` n'existe pas sur PrimitiveMesh (trouvé par la CI). Corrigé dans d3561d2.
- Run 47520507553 sur d3561d2 : **succès** — merge 19/19 (fusion par matériau, nom réservé, nœud mobile fusionné à part, sommets conservés, étendue avec échelle, normales unitaires, matériau partagé ; repaire ≤ 14 instances, eau à part, reconstruction d'emplacement ; lieux ≤ 20, coque mobile, 5 bornes à matériau propre), toutes les autres suites vertes. Sonde de performance (llvmpipe) : **88 appels de dessin** contre 237 au run 47519943186, trame p50 59 ms / p95 70 ms (rendu logiciel, non représentatif d'un GPU mobile).
- Non testé : rendu visuel après fusion (attendre les captures), appareil Android.
- Run 47520595426 sur 18abc8c : **succès** — splash 12/12 (fichiers officiels présents et non redimensionnés, premier lancement non passable, toucher ignoré puis intro finie vers 2,7 s, visionnage enregistré, toucher qui passe l'intro ensuite, intro ajoutée par le jeu).
- Run 47521087191 sur ed0cb68 : **succès**, toutes suites vertes. Captures de l'intro calées sur son horloge : 0,45 s mot ; 1,0 s point qui rebondit et anneau ; 1,25 s reflet et « STUDIO » ; 1,9 s logo complet. Le premier essai (9b6b329) montrait ~0,9 s de retard dû au blocage de la première image : corrigé par un préchauffage.
- Non testé : mouvement réduit (Godot n'expose pas le réglage Android « supprimer les animations » ; le mode `reduced` existe mais n'est relié à rien), intro sur téléphone.
- Run 47525551273 sur 54a1f5a : **échec** — test de démarrage : l'attente comptait 900 images, mais avec `--fixed-fps` les images défilent sans cadence réelle alors que le chargement en tâche de fond prend du temps réel. Corrigé dans cce4fbb (attente en temps réel, 60 s maximum, état affiché en cas d'échec).
- Run 47525733614 sur cce4fbb : **succès**, toutes suites vertes, splash 19/19. Les captures ont révélé une `SCRIPT ERROR` hors tests (texte de lore écrit sur un libellé détruit après « Toucher pour jouer ») : corrigé dans 9c9233d.
- Run 47526013225 sur 9c9233d : **succès** — World 39, Campaign, dialogue 214, lair 52, merge 19, narrative 93, places 47, rumors 73, Integration 84, splash 19 (dont démarrage : intro jouée d'abord, état prêt, barre à 100 %, jeu construit derrière l'écran, bouton visible et ≥ 48 px, phrase de lore, toucher qui lance la partie, arbre non suspendu), ui_notes 7 ; APK ARM64 signé et vérifié ; plus aucune `SCRIPT ERROR` dans l'étape de captures. Inspection visuelle faite par moi : chargement, titre, HUD, message, plan, registre, HUD 640×360.
- Non testé : rendu des polices et de la trame sur un vrai GPU mobile, appareil Android, temps de chargement sur téléphone.
- Run 47537306165 sur 7ea487e : **échec** — `return` interdit dans la fonction `vertex` du shader (Godot 4.5). Diagnostic obtenu en lançant Godot 4.5.1 **dans mon conteneur** (le téléchargement fonctionne désormais) ; corrigé.
- Exécution locale (Godot 4.5.1 headless, conteneur Claude Inter) après correctif : Weather 0 échec, rig 0, ui_check true, World 39, Campaign, dialogue 214, lair 52, merge 19, narrative 93, places 47, rumors 73, Integration 84, splash 19, ui_notes 7 ; aucune ligne `SCRIPT ERROR`/`ERROR`/`SHADER`. Captures locales sous Xvfb + Mesa : créature de dos, de profil en marche, de face, de nuit, inspectées (yeux d'abord enfouis dans le crâne, corrigé et revérifié).
- Non testé : collisions de la nouvelle silhouette (la capsule du joueur reste de 0,32 m de rayon : les pattes, larges de 1,4 m, peuvent traverser murs et arbres), appareil Android.
- Run 47537871886 sur 62457dd (et 5ecce64 juste avant) : **succès** en CI — toutes suites vertes (Integration 84, splash 19, etc.), APK ARM64 signé, captures créature 12 à 15 produites.
- Run 47538870168 sur 717e5c7 : **succès** (CREA-001, UI-006 ; Integration 89).
- Run 47538998595 sur 9e37976 : **succès** (REQ-008 ; Integration 99 : rumeur lancée par un Murmure près d'Alma, classement des lieux, Soline réunie 22 s → peur en hausse et réplique de rumeur, au plus un chuchotement par trame, réplique de rumeur une fois sur deux, sauvegarde et restauration des rumeurs, nouvelle partie qui les vide).
- Exécution locale (Godot 4.5.1, conteneur Claude Inter) sur 628ea3b : toutes les suites vertes, splash 20 (dont UI-005), Integration 99, aucune erreur. Capture locale de la page Réglages (6 boutons de 48 px au-dessus de « Retour ») inspectée.
- Note : `godot --headless --quit` sur la scène principale affiche une erreur de chargement de places/mysteries.tscn, parce que le moteur quitte pendant le chargement en tâche de fond ; avec `--quit-after 600`, aucune erreur. Pas un défaut du jeu.
- Non testé : rumeurs pendant un vrai rassemblement de la cloche en partie, icône sur un lanceur Android réel.
- Runs 47539109097 (24dc9be) et 47539278750 (628ea3b) : **succès** — Integration 99, splash 20, APK ARM64 signé ; l'avertissement « No project icon » a disparu de l'export (BUILD-002 confirmé).
- Exécution locale (Godot 4.5.1, conteneur Claude Inter) sur 94a2bc7 : toutes les suites vertes, dont **hunt 41/41** (16 maisons, 28 habitants, 34 vitres, vitre et porte fermée bloquantes, routine soir / nuit / jour, porte poussée, mise à mort silencieuse d'un dormeur avec sang, réveil au bruit, cri face à face et alerte, frayeur qui fige et empêche de crier, pas d'attaque en humain, portes verrouillées à forte alerte, porte enfoncée, corps découverts à l'aube, sauvegarde et restauration des corps et portes, refus d'un état invalide, nouvelle chasse). Weather mis à jour (16 sons).
- Deux défauts trouvés par ces tests avant envoi et corrigés : portes décalées (l'animation écrasait l'orientation de la maison) ; décompte des vitres (la chapelle utilise le même modèle).
- Captures locales inspectées (16 à 21) : maisons éclairées le soir, habitants visibles à travers la fenêtre, dormeurs dans leurs lits la nuit, mise à mort avec sang, invite de porte verrouillée, plan des maisons. Corrigés après inspection : lueur des fenêtres invisible au-delà de 10 m (brume), lueur qui masquait les habitants de près, légende du plan qui se chevauchait.
- Sonde headless sur la chasse : traitement p50 0,72 ms, p95 1,32 ms ; 3 785 objets.
- Non testé : équilibrage (durée des nuits, portée de vue), téléphone réel, fluidité avec 16 lampes sur GPU mobile.
- Run 47582112539 sur 94a2bc7 : **succès** en CI — hunt 41, Integration 99, splash 20, toutes les autres suites vertes, APK ARM64 signé, captures 16 à 21 produites. Sonde llvmpipe (chasse, soirée, lampes allumées) : trame p50 93 ms contre ~50 ms de jour dans l'histoire, 88 appels de dessin. Les lampes coûtent cher en rendu logiciel : à mesurer sur téléphone (PERF-002).
- 2026-12-06 Claude Inter : BOOT-002 reproduit (Xvfb, toucher simulé : bouton survolé mais jamais pressé), corrigé. Les 15 suites passent en local (Godot 4.5.1, headless), splash 21/21. APK de débogage reconstruit en local et vérifié par apksigner. Non testé : vrai téléphone.
- Run 47539203705 sur 14fba36 : **succès** — anim 34/34 du premier coup (mue dans les deux sens, anticipation, dissolution croisée complémentaire, apparition depuis le sol, éclat au bon moment, dépassement, fin propre, effet libéré, double sans mue, pas de mue au chargement, inclinaison, virage, retour à l'arrêt, poussière du joueur seulement, secousse et champ de vision de la caméra) ; aucune erreur de shader au rendu réel (Xvfb/Mesa) ; 13 captures d'animation inspectées.
- Run 47539665483 sur 16ac7b4 : **succès** après réglages visuels (bords moins saturés, écailles plus grosses, éclats plus profonds, charge lumineuse) ; Integration 99/99 (avec REQ-008), splash 20/20, APK ARM64 signé et vérifié. Appels de dessin (llvmpipe) : 92.
- Non testé : animations sur téléphone (fluidité des particules, coût du `discard` sur GPU mobile), sensation de jeu réelle.
- 2026-12-06 Claude Inter : fusion de claude/repaire (CRASH-001 audio, rapport de plantage, animations de mue) dans inter/repaire. Suites locales Godot 4.5.1 : 17 sur 18 vertes ; audio_test échoue seulement sur le compte de sons (14 attendus, 16 avec la chasse), voir REQ-010. Toutes les autres vérifications audio passent sur les 16 sons.
