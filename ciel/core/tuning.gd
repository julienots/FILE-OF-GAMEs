extends RefCounted
## LE CIEL EST BAS · réglages centralisés pour les essais.
## Toutes les valeurs de règles (caméras, passages, Nora, boucle, rythme) sont ici :
## on les modifie sans toucher à la logique. Unités : mètres, secondes, degrés.

# Couches de collision (bits). Les rayons des caméras n'interrogent QUE la couche OCCLUDER.
const LAYER_WORLD := 1          # sol, murs, rambardes : on marche dessus / contre
const LAYER_PLAYER := 2
const LAYER_OCCLUDER := 4       # collisions prévues pour masquer une caméra
const LAYER_PEOPLE := 8         # habitants (ne masquent pas les caméras)

# Caméras de surveillance
const CAM_RANGE := 30.0
const CAM_FOV := 52.0           # ouverture horizontale
const CAM_VFOV := 40.0          # ouverture verticale
const CAM_SWEEP_SPEED := 22.0   # degrés par seconde
const CAM_DWELL := 2.4          # pause aux extrémités du balayage
const CAM_TICK := 0.1           # fréquence d'évaluation de la visibilité (10 Hz)

# Passages
const PASSAGE_TOLERANCE := 0.3  # durée qu'un changement d'état doit tenir avant d'être pris en compte
const LINK_TIME := 1.2          # temps de travail de Nora avant que le lien s'établisse
const LINK_HOLD := 30.0         # durée maximale d'un lien sans regard
const THRESHOLD_DEPTH := 0.7    # profondeur de la zone de seuil de part et d'autre de la porte
const OCCUPY_RADIUS := 1.3      # un habitant plus près que ça occupe le passage

# Nora
const NORA_WALK := 1.6
const NORA_WATCH_RADIUS := 26.0 # Bernard voit la porte à moins de cette distance (ligne de vue)

# Boucle du rond-point (deux couloirs identiques décalés de LOOP_OFFSET sur X)
const LOOP_EXIT_PLANE := 80.0
const LOOP_OFFSET := 170.0      # sortie x=80 ⇄ entrée x=-90

# Joueur
const WALK_SPEED := 3.3
const RUN_SPEED := 4.6
const EYE_HEIGHT := 1.62
const INTERACT_RANGE := 2.6     # zone généreuse autour des objets
const INTERACT_ANGLE := 38.0

# Monde et rythme
const CLOCK_START := 17 * 60 + 42   # 17 h 42
const SECONDS_PER_MINUTE := 9.0     # 1 minute du quartier = 9 s de jeu
const BIRD_PERIOD := 22.0
const PLANE_PERIOD := 140.0
const RELAY_PERIOD := 30.0
const DOG_PERIOD := 47.0
const GOSSIP_DELAY := 35.0          # temps avant qu'un bavard transmette ce qu'il a entendu
const HEARING_RADIUS := 13.0        # une parole publique est entendue jusque-là
const ELISE_WAIT := 25.0            # attendre le bus avec Élise
const BERNARD_AWAY := 45.0          # durée d'une dispute du gâteau
const DISPUTE_PERIOD := 110.0

# Sauvegarde
const SAVE_VERSION := 1

# Graphismes
const RENDER_SCALE_NORMAL := 1.0
const RENDER_SCALE_LOW := 0.7
const PORTAL_SCALE_NORMAL := 0.5
const PORTAL_SCALE_LOW := 0.33
