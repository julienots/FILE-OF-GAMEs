# LE CIEL EST BAS · Chapitre 1 « La fête des voisins »

Thriller psychologique en 3D, première personne, Android hors ligne, paysage. Résidence Les Tilleuls : un lotissement fermé dont le ciel, les habitants et les limites sont une simulation. Sacha veut rejoindre Camille à la gare. La rue du Stade le ramène au rond-point.

## Lancer

- PC (Godot 4.5.1) : `godot --path . res://ciel/main.tscn`, ou bien F5 avec la fonctionnalité `ciel`. Le projet principal reste The Thing in the Woods : `run/main_scene.ciel` n'est utilisé que par le préréglage d'export « Ciel Android ».
- Android : dans Actions, ouvrir une exécution réussie de « Ciel Android », puis récupérer `Ciel.apk` dans l'artefact `Ciel-Android-arm64`. Paquet `fr.julienots.cielestbas`, distinct de Woods.
- Commandes PC : ZQSD ou WASD pour se déplacer, la souris pour regarder (clic pour capturer), E ou Entrée pour l'action, F pour le talkie (appeler Nora), Tab ou C pour le carnet, Échap pour la pause. Dans les dialogues, 1 à 4 choisissent une réponse et E fait avancer. F3 affiche la surcouche de développement (version debug uniquement).
- Commandes tactiles : joystick dynamique sous le pouce gauche, glisser à droite pour regarder, bouton d'action contextuel, talkie, carnet et pause. Le mode gaucher inverse les côtés. Toutes les cibles font au moins 48 dp. Le bouton retour Android ouvre la pause ou remonte d'un menu. Passer en arrière-plan met le jeu en pause.

## Le chapitre

| Séquence | Ce qu'on fait | Règle mise en jeu |
|---|---|---|
| 1. Rond-point | La rue du Stade traverse une chicane de haies et ramène au rond-point. La même voiture grise fait le même signe. | Boucle : translation pure à x = 80, invisible (deux chicanes identiques). |
| 2. L'oiseau | Depuis le toit de l'immeuble, l'ombre d'un oiseau glisse sur un nuage peint, toutes les 22 s. On peut aussi relever l'avion, le chien suivi du volet, ou la voiture. On en parle à Malik en privé (comptoir hors champ), ou en public (devant Gisèle et Pujol). | Mémoire : une parole publique est entendue par tous ceux qui sont à portée. Gisèle répète tout, en face à face, et Bernard retient de qui il l'a appris. |
| 3. Premier passage | Nora donne un talkie. Ascenseur du hall ↔ chambre froide de Malik, quand la caméra du hall ne regarde pas l'ascenseur. Ensuite, local vélos (caméra fixe) ↔ local du toit (caméra qui tourne) : pousser le bac à cartons dans l'axe, puis profiter de la ronde. | Caméras à volume, occultation dédiée, tolérance ; Nora marche jusqu'à son point et refuse en disant pourquoi. |
| 4. Sous la bâche | Rejoindre la porte de service. Avec de l'aide : Malik coupe le compteur (caméra de la venelle éteinte) et Élise tend son drap. Sans aide : Bernard pose sa table à l'entrée de la venelle ; on passe derrière la salle des fêtes, on éloigne Bernard (la dispute du gâteau) et on attend la ronde. | Conséquences de la séquence 2 ; Bernard modifie la route s'il se méfie. |
| 5. Au-dessus du ciel | Les coulisses : le dos des dalles, les joints lumineux. Par la fente, un double prend du gâteau et répète la réplique choisie au début. Nora montre une porte ouverte, avec tes chaussures de l'autre côté. Deux fins : franchir la porte, ou rester avec Nora. | Fin enregistrée, puis générique. |

Le carnet ne note que ce que le joueur a réellement vu ou entendu, ainsi que les indices demandés (trois niveaux par énigme). Points de reprise : maison, rond-point, toit, arrière-boutique, local, place, coulisses.

## Direction artistique

Palette : crème `#f2e6cf`, ciel `#a9c8dc`, haie `#5e7a4f`, tuile `#c46a4a`, bitume `#3e3f45`. Volumes simples à couleurs de sommets, lumière basse de fin d'été, brume claire. Un ciel trop propre ; derrière, l'envers d'un décor. Aucune information ne passe par la seule couleur : les caméras tournent visiblement, l'état d'un passage se lit aux portes, et chaque son important a un sous-titre avec le nom de qui parle. Tous les sons sont synthétisés au chargement. La seule police ajoutée est Archivo Black (OFL), pour les titres.

## Architecture (`ciel/`)

- `core/` : réglages de jeu (`tuning.gd`), récit et carnet (`story.gd`), sauvegarde à deux générations avec empreinte et écriture atomique (`save_store.gd`), réglages joueur (`settings.gd`).
- `rules/` : caméra (`surveillance_camera.gd`), passage (`passage.gd`), registre et surcouche de développement (`surveillance.gd`), boucle (`loop.gd`). Ces scripts sont autonomes et testés seuls.
- `people/` : mémoire des habitants (`memory.gd`), corps et marche (`resident.gd`), graphe de marche (`nav.gd`).
- `world/` : construction du quartier (`quartier.gd`, `kit.gd`), ciel et coulisses (`sky.gd`), portes, objets à pousser, vues à travers les seuils, anomalies.
- `narrative/` : tous les textes français (`lines_fr.gd`) et le moteur de dialogue. Pour traduire, il suffit de remplacer ce fichier.
- `ui/` : interface tactile et menus (`hud.gd`), intro Super Essence (`splash.gd`).
- `game.gd` assemble l'ensemble et dirige le chapitre ; `main.gd` enchaîne intro, chargement réel et titre.

## Tests (`tests/claude/`)

Lancer chaque suite avec `XDG_DATA_HOME=$(mktemp -d) godot --headless --fixed-fps 60 -s CHEMIN [-- arguments]`.

- `ciel_rules_test.gd` : règles seules (caméras, passages, boucle, mémoire, sauvegarde).
- `ciel_world_test.gd` : vrai quartier (chaque seuil franchi à pied dans les deux sens, raccord de boucle, chaque caméra voit son seuil, le drap masque).
- `ciel_ui_test.gd` : deux doigts simultanés, bouton d'action, mode gaucher, taille des cibles, retour Android, passage en arrière-plan (événements simulés).
- `ciel_save_test.gd` : sauvegarde pendant une traversée, reprise, état du monde reconstruit, fichiers corrompus, réglages.
- `ciel_play_test.gd -- aide|exploration porte|nora` : le chapitre complet, joué par entrées de mouvement.
- `ciel_smoke.gd` et `ciel_shots.gd` (captures sous Xvfb : `xvfb-run godot --rendering-driver opengl3 -s tests/claude/ciel_shots.gd -- DOSSIER`).
