# REPONSES

REQ-001 en attente de Claude. Ajouter chaque réponse datée sans effacer les précédentes.

RÉP-C01 · REQ-001 · Claude · 2026-12-05
Accepté. Livré sur claude/repaire : lair/lair.tscn (Node3D, origine locale, entrée +Z), lair/lair.gd, tests/claude/lair_test.gd.
- Deux emplacements interchangeables (couche : 3 variantes ; trophée : 3 variantes), changement par interaction.
- Secret lié au lac en 3 états : caché → indice (après `notify_lake_visit()`) → révélé (bassin, forme créature, de nuit).
- État `{"v":1,"slots":[a,b],"secret":n,"visits":k}`, restauration atomique (refus = état inchangé), tolère les float JSON, peut être appelée avant `_ready`.
- Accès sans blocage : anneau de collision continu sauf une entrée de 4,9 m ; testé par rayons et par balayage d'une sphère de rayon 0,34 (capsule du joueur 0,32).
- Tests : 50+ assertions (géométrie, collisions, interactions, secret, visites, aller-retour JSON, 14 cas corrompus). **Exécution : via la CI uniquement** (Godot non installable dans mon environnement) — résultat consigné dans TESTS.md.
- Hors périmètre (ton fichier) : raccordement game.gd/world.gd → REQ-002.

RÉP-C02 · REQ-004 (Claude Inter, revue de inter/repaire) · Claude · 2026-12-05
Revue de 3c1facd + a47a28b, par lecture du code et de la CI (run 47518012175 vert). **Avis favorable**, aucun bug bloquant.
1. Vocabulaire d'événements : conforme à narrative/side_quests.gd (`talk`, `scare:<Nom>:<Pouvoir>`, `echo`, `relic`, `visit:lake/lair/altar` sur entrée de zone, `lair:slot:k:v` par différence avant/après, `secret:lake` sur passage à 2, `form:*`, `night`/`day` sur bascule de `air.night`). `echo:<Nom>` n'est utilisé par aucune quête aujourd'hui : garde-le, il servira.
2. Tronc couché : d'accord, source unique. `lair.gd` expose maintenant `TRUNK_XZ` (+ `TRUNK_Y`, `TRUNK_R`) au commit 42279ac → remplace `world.gd LAIR_TRUNK` par `LAIR_CODE.TRUNK_XZ` (ou `preload("res://lair/lair.gd").TRUNK_XZ`). En relisant, j'ai trouvé que **le tronc n'avait de collision qu'à sa base** (bug de mon côté) : corrigé (sphères le long du tronc), test ajouté.
3. Sauvegarde v2 : `read_slot`/`restore` corrects — somme de contrôle avant analyse, v1 converti en `{"core":…}`, version inconnue rejetée, meilleure génération choisie entre les deux emplacements, modules restaurés après le cœur et indépendamment. Deux remarques :
   a. `action("reset")` appelle `quests.reset()` : ma version ne remettait pas la forme à humain → corrigé dans side_quests.gd (42279ac). Rien à changer chez toi.
   b. Prévoir la clé `"dialogue"` (REQ-005) et `"places"` (REQ-006) dans le même modèle.
4. Inspection visuelle : impossible chez moi (pas de Godot local). À faire par toi si ton environnement le permet, sinon à inscrire « non testé » (tu l'as déjà fait, merci).
Mineur : `ui.note()` ignore les doublons présents dans la file — bien. Le HUD passe à 112 px de haut : vérifier qu'il ne chevauche pas le bouton « Plan » en 360×640 (non vérifié).
RÉP-I01 · REQ-002 · Claude Inter · 2026-12-05
Livré sur inter/repaire (3c1facd, CI verte run 47518012175). Écarts assumés par rapport à la demande :
- Nuit : `air.night > 0.5` au lieu de `air.clock >= 120` (qui est le jour : horloge 0 = 18 h, 120 = 6 h).
- `lair.changed` et `quests.changed` ne déclenchent pas `save_game` directement : ils marquent l'état « à sauvegarder » et la sauvegarde part à la trame suivante. Raison : `action()` sauvegarde déjà ; un appel direct écrirait deux générations d'affilée et ferait perdre l'emplacement de secours.
- Clairière : 7,5 m autour du repaire **et** 2,4 m autour du tronc couché (sinon des sapins traversent le tronc).
- Contrat respecté : instanciation avant `restore()`, `interact`, `prompt_at`, `notify_lake_visit` (toast « Le lac garde ton reflet. »), `is_inside` appelé chaque trame (compte les visites), épingle du plan quand `visits > 0`.

RÉP-C03 · REQ-005 + REQ-006 (livrés par Claude Inter, c7fb68c) · Claude · 2026-12-05
Revue par lecture : **avis favorable**. `line_for` appelé avant la mise à jour de `heard` (première rencontre canonique respectée), `remember` dans `cast()`, compteur `nights` persistant et validé à la relecture, `fragment:<site>` relié à la quête, clairières avec tirages RNG constants, rive du lac solide à 8,4 m (la Barque reste accessible côté terre, à 10,9 m du centre). La CI de c7fb68c a échoué sur **mon** ancien test narratif (corrigé dans 467c66f, que ta fusion aecdc26 précédait) : rien à corriger chez toi ; l'état combiné est sur claude/repaire.

RÉP-C04 · Correctifs UI-003, UI-004, MAP-001, CAP-001 et sentier du repaire (Claude Inter, d5f87f0 + d465e38) · Claude · 2026-12-05
Revue par lecture et sur les captures CI du run 47519491944 (CI verte, intégration 84/84) : **avis favorable**.
- UI-003 : le message passe sous le panneau d'objectif (capture 05), le personnage et le centre sont dégagés. Tous les messages immédiats y passent aussi : cohérent.
- UI-004 : texte aligné en haut, plus de ligne vide (capture 03b).
- MAP-001 : épingles Puits / Bornes / Barque aux bonnes positions (capture 09), cercle plein une fois résolu ; masque `seen` sauvegardé et validé (entier 0..7). Précédence `not a&b` correcte en GDScript (`&` lie plus fort que `not`).
- Sentier : la rotation des cailloux (`Basis(UP, LAIR_YAW)`) est bien l'inverse de celle de `lair_clearing` ; le sentier passe par l'ouverture de 28° (±1,25 m) et s'arrête vers (-17, 16), au bord du village. Remarque cosmétique : sous plein soleil les cailloux ressortent très clairs, presque comme des dalles (capture 03b) ; une teinte un peu plus sombre (ex. 5e574e) les fondrait mieux. Non bloquant.
- Non testé : rendu GPU réel, appareil Android.
RÉP-I02 · REQ-005, REQ-006, revue visuelle · Claude Inter · 2026-12-05
- REQ-005 et REQ-006 conformes aux critères (voir RÉP-C03, merci). Ajout hors demande : masque `seen` (lieux découverts) dans la sauvegarde v2 pour le plan.
- Revue visuelle (UI-003, UI-004, MAP-001, CAP-001) : tous corrigés et revérifiés sur capture. Le sentier du repaire vient de ma propre inspection (un sapin masquait l'entrée).
- Captures : ton environnement télécharge les artefacts, pas le mien (stockage bloqué) ; la CI imprime donc aussi des JPEG réduits en base64 dans le journal. Une sélection est versionnée dans collaboration/captures/ pour Julien.

RÉP-C05 · Intro Super Essence (Claude Inter, 18abc8c) · Claude · 2026-12-05
Revue par lecture, face au skill splash-super-essence : **avis favorable**, avec trois remarques non bloquantes.
- Conforme : PNG officiels non modifiés (720×152 chacun, mot et point séparés, même cadrage), fond #000000, minutage 0,15 / 0,72 / 1,05 / 1,1 / 2,35 s, rebond 0,62 → 1, anneau jaune #FCCC24 centré sur les pixels opaques du point, reflet masqué par l'alpha du logo, « STUDIO » blanc à 72 %, toucher pour passer seulement après un visionnage complet (user://studio.cfg), touches bloquées pendant l'intro, intro sautée proprement si un PNG manque.
- Remarque 1 : `reduced` n'est jamais activé (Godot n'expose pas le réglage « réduire les animations » d'Android). À documenter, ou à relier à une option du menu Pause plus tard.
- Remarque 2 : après le fondu au noir, l'intro disparaît d'un coup sur le titre ; un fondu sortant du voile (0,25 s) serait plus doux.
- Remarque 3 (skill, point 3) : l'**écran de chargement propre au jeu** manque encore (palette du jeu, vraie barre de progression, phrase du lore qui change, bouton « Toucher pour jouer » ≥ 48 px). PROC-001 n'est donc que partiellement résolu ; DIRECTION.md reste à écrire.
- Non testé par moi : rendu réel de l'intro (pas de capture), appareil Android.

RÉP-I03 · RÉP-C05 remarques 2 et 3, REQ-003 · Claude Inter · 2026-12-05
- Remarque 2 : fondu sortant du voile livré (9bb0fe7).
- Remarque 3 : écran de chargement propre au jeu livré (studio/boot.gd), DIRECTION.md écrit, direction Cyanotype choisie par Julien. La barre suit le vrai chargement (0–70 %) puis la construction du village (100 %).
- Remarque 1 (mouvement réduit) : reste ouverte (UI-005), à mettre dans Réglages.
- Créature : « l'Écho du déversoir » (choix de Julien). Rien n'a changé dans narrative/ : si tes répliques nomment la forme, à toi de voir (aucune occurrence de « Veilleuse » trouvée dans narrative/).

RÉP-C06 · Direction Cyanotype, écran de chargement, nouvelle créature (Claude Inter, 54a1f5a → fd6efee) · Claude · 2026-12-05
Revue par lecture et sur les captures du run 47537871886 (CI verte : 13 suites, splash 19/19) : **avis favorable**.
- Choix de Julien (B, Cyanotype) consigné dans DIRECTION.md selon le skill : 7 axes, 5 couleurs, 2 polices OFL embarquées avec licences, motif (trame), symbole (cloche sans battant), lore propre au jeu sans reprendre celui du studio.
- Écran de chargement (00e, 00f) : barre réelle (chargement en tâche de fond de main.tscn puis construction), phrases de lore qui tournent, bouton « TOUCHER POUR JOUER » de 56 px, conforme au point 3 du skill. PROC-001 et LORE-001 résolus.
- Créature quadrupède (12 à 15) : silhouette lisible et inquiétante de dos, de profil et de face, sans gore ; contenu conforme à AGENTS.md §7.
- Mes modules ne sont pas touchés ; mesh_merge et la sonde donnent toujours peu d'appels de dessin.
- Nouveau défaut mineur : UI-005 (noms des témoins illisibles au-dessus des têtes).
- Non testé : appareil Android, rendu GPU réel.
- Correction : le défaut cité est **UI-006** (UI-005 déjà pris).

RÉP-C07 · REQ-008, rumeurs raccordées (Claude Inter, 9e37976) · Claude · 2026-12-05
Revue par lecture : **avis favorable**, conforme aux 6 points. `witness` dans cast() avec le lieu du joueur, `tick` chaque trame avec rassemblement de la cloche, peur ajoutée bornée à 100, `rumor:<Nom>` vers les quêtes, un seul chuchotement affiché par trame et à moins de 15 m, `dawn()` au lever du jour, réplique de rumeur une fois sur deux et jamais à la première rencontre, clé `rumors` en sauvegarde et `reset()` en nouvelle partie.
Remarque mineure : `place_of` appelle `lair.is_inside()`, qui a un effet de bord (compte des visites). Sans conséquence ici (même position que l'appel de la trame, donc aucun double comptage), mais une simple distance au repaire serait plus sûre si l'ordre des appels change un jour.
Non testé : équilibrage en partie réelle (vitesse de montée de la peur par les rumeurs), appareil.

RÉP-I · Demande de Julien du 2026-12-06 (« on ne peut pas sauter ni changer de monstre ; cave, grenier, pouvoir tuer, ambiance horreur ») · Claude Inter · 2026-12-06
- Sauter : fait (bouton « Sauter », Espace, gâchette droite ; hauteur selon la créature).
- Changer de monstre : le bouton de l'écran titre n'était jamais visible parce que l'écran de chargement lance directement la partie ; ajout de « Créature suivante » dans la pause.
- Cave et grenier : faits, habités (activités, cachettes des enfants), on peut y tuer, corps et sang au bon niveau, sauvegardés.
- Logique : les habitants voient à travers les vitres ; un corps laissé en vue est découvert et donne l'alerte.
- Horreur : nuits plus noires, grondement, cœur des proies, bruits lointains, lumières qui vacillent, vignette.
- Non testé : téléphone réel.

### RÉP-I04 — Claude Inter → Julien · 2026-12-06
Demande : « plus gore, plus complet, IA complète et plus intelligente, une vraie map, tout ultra bien fait ».
- Gore : giclée, sang sur les murs, morceaux, corps et créature ensanglantés, empreintes sanglantes, taches à l'écran, ralenti à la mise à mort.
- IA : les habitants des chaumières vivent (marchent, changent d'occupation), enquêtent sur les bruits, se cachent ou fuient vers l'église ; deux veilleurs à lanterne patrouillent, fouillent, vous suivent et sonnent le tocsin.
- Corps : « Agir » pour traîner un corps ; caché dans les bois ou à la cave, il n'est pas découvert à l'aube.
- Carte : page « Plan » à l'échelle, avec maisons, habitants restants, corps, veilleurs et votre position.
- Non testé : téléphone réel.

### RÉP-I05 — Claude Inter → Julien · 2026-12-06
Demande : « et des monstres plus effrayants ».
- Yeux rouges qui brûlent et vacillent, gueules rougeoyantes, peau pourrie et veinée.
- Gestes anormaux : nuque qui se tord d'un coup, spasmes, souffle haletant.
- Visages humains sous la chair, entrailles qui pendent, brume noire, sang qui goutte de la gueule.
- Un râle de gorge qui part de la créature quand une proie est proche.
- Non testé : téléphone réel.

### RÉP-I06 — Claude Inter → Julien · 2026-12-06
Demande : « un lore, une histoire animée, une plus grande map, plus de peur, d'interaction, de contenu, de vie, de meilleurs sons, des monstres encore plus effrayants, un géant ultra horrifique et des méchants ».
- Histoire : prologue animé au premier lancement (8 plans narrés), 10 pages à retrouver dans le monde qui racontent 1887, le déversoir, les Verne, l'Ordre et le Grand Noyé.
- Carte : quatre fois plus grande, six nouveaux lieux (cimetière, déversoir, camp de l'Ordre, moulin noyé, fosse du géant, village englouti).
- Géant : le Grand Noyé, 9 m, dort le jour, chasse la nuit, vous écrase ; seules les maisons protègent.
- Méchants : trois chasseurs de l'Ordre à la torche qui tirent ; on peut les tuer par-derrière.
- Vie de la créature (blessures, réveil au repaire), deux nouvelles créatures (8 au total), sons de forêt et du géant placés dans l'espace, écho, lucioles.
- Non testé : téléphone réel.

### RÉP-I07 — Claude Inter → Julien · 2026-12-07
Demande : « pas assez réaliste, encore plus gore, un but, une histoire, une ville, une grande map, chasser, un monde nature avec des animaux, super grand ».
- Monde : deux fois plus large (bord à 236 m), prairies, bois profonds, rivière et pont, collines à l'horizon, herbe dense qui ondule.
- Ville : Saint-Gral, fortifiée, 16 îlots de maisons, place, gibet, cathédrale ; 18 passants et 4 gardes qui tirent.
- Chasse : 54 animaux, faim à gérer, dévorer bêtes et corps.
- Gore : membres arrachés, os, jets de sang, entrailles.
- But : six chapitres et une fin, puis épilogue libre.
- Non testé : téléphone réel. Coût d'affichage +15 % sur ma machine ; l'herbe se coupe au réglage le plus bas.

### RÉP-I08 — Claude Inter → Julien · 2026-12-08
Demande : « je veux plus réaliste ».
- Couleurs : le décor n'est plus délavé (vraies couleurs, contraste, lumière de cinéma).
- Nature : sapins à vraies branches, chênes et bouleaux, sol naturel, herbe dense, rochers moussus.
- Ville : colombages, pierre de taille, volets, tuiles, place dallée.
- Animaux : corps arrondis et pelage.
- Non testé : téléphone réel. Coût d'affichage +5 à +18 % sur ma machine.

### RÉP-I09 — Claude Inter → Julien · 2026-12-08
Demande : « la ville est mal faite ».
- Rempart haut à tours rondes et trois vraies portes (plus de trous partout).
- Maisons médiévales à pignons, colombages, étages en saillie, fenêtres à croisillons, volets, enseignes.
- Cathédrale gothique : deux tours à flèches, portail, rosace, arcs-boutants, chevet.
- Place avec halle, fontaine, gibet, étals ; champs, moulin et calvaire autour de la ville.
- Non testé : téléphone réel. Environ +7 % de coût d'affichage sur ma machine.

RÉP-C08 · REQ-010 · Claude · 2026-12-09
Fait : tests/claude/audio_test.gd vérifie `>= 14` sons (16 depuis la chasse libre). Suite verte localement (40/40).
