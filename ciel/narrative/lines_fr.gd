extends RefCounted
## LE CIEL EST BAS · Chapitre 1 « La fête des voisins » · textes et conversations.
## Données seulement : la logique (dialogue.gd, director.gd) ne contient aucune réplique.
## Traduction : chaque texte passe par tr() à l'affichage ; un fichier .po (gettext) dont les msgid
## sont ces phrases françaises suffit pour traduire, sans toucher à la structure.
##
## Conditions : "seq>=x" "seq=x" "fact:x" "!fact:x" "ev:x" "!ev:x" "mem:qui:fait" "!mem:qui:fait"
##              "flag:qui:f" "!flag:qui:f" "public" "!public" "proof" "!proof"
## Effets     : "ev:x" "ev:x=v" "tell:fait" (selon le contexte) "tell:fait:private" "tell:fait:public"
##              "flag:qui:f" "note:texte" "obj:texte" "line" (cette réplique devient « ta » réplique)
##              "call:nom" (crochet du jeu) "obs:fait"

const NAMES := {"sacha": "Toi", "nora": "Nora", "malik": "Malik", "elise": "Élise", "bernard": "Bernard",
	"gisele": "Gisèle", "pujol": "M. Pujol", "camille": "Camille", "double": "Toi (en bas)", "voisins": "Les voisins"}

## Sujets de conversation par habitant, par ordre de priorité : le premier dont les conditions sont vraies.
const TOPICS := {
	"gisele": [
		{"if": ["seq>=bache", "!ev:cake_done"], "node": "cake_0"},
		{"if": ["fact:bird", "!mem:gisele:bird"], "node": "gis_bird"},
		{"if": ["ev:looped", "!ev:gis_loop"], "node": "gis_loop"},
		{"if": ["fact:elise_son", "!mem:gisele:elise_secret", "!ev:gis_secret_asked"], "node": "gis_secret"},
		{"if": [], "node": "gis_idle"},
	],
	"pujol": [
		{"if": ["seq>=oiseau", "!ev:cake_done"], "node": "cake_0"},
		{"if": ["!ev:pujol_dog"], "node": "pujol_dog"},
		{"if": [], "node": "pujol_idle"},
	],
	"malik": [
		{"if": ["flag:malik:guarded"], "node": "malik_guarded"},
		{"if": ["flag:malik:helps", "seq>=bache"], "node": "malik_tournee"},
		{"if": ["flag:malik:helps"], "node": "malik_helps_idle"},
		{"if": ["proof", "!ev:malik_anomaly"], "node": "malik_anomaly"},
		{"if": ["!ev:malik_met"], "node": "malik_0"},
		{"if": [], "node": "malik_idle"},
	],
	"elise": [
		{"if": ["flag:elise:closed"], "node": "elise_closed"},
		{"if": ["flag:elise:waited"], "node": "elise_after"},
		{"if": ["fact:bird", "!ev:elise_bird"], "node": "elise_bird"},
		{"if": ["ev:looped", "!ev:elise_loop"], "node": "elise_loop"},
		{"if": ["ev:elise_bird", "!flag:elise:waited"], "node": "elise_wait_again"},
		{"if": [], "node": "elise_0"},
	],
	"bernard": [
		{"if": ["seq>=bache", "ev:bernard_guarding"], "node": "bernard_guard"},
		{"if": ["flag:bernard:suspicious", "!ev:bernard_confront"], "node": "bernard_confront"},
		{"if": ["fact:elise_son", "!ev:bernard_secret_asked"], "node": "bernard_secret"},
		{"if": ["!ev:bernard_met"], "node": "bernard_0"},
		{"if": [], "node": "bernard_idle"},
	],
	"nora": [
		{"if": ["seq>=ciel"], "node": "nora_ciel"},
		{"if": ["seq=bache"], "node": "nora_bache"},
		{"if": ["seq=passage", "ev:lift_done", "!ev:local_done"], "node": "nora_local"},
		{"if": ["seq=passage"], "node": "nora_lift_remind"},
		{"if": ["proof"], "node": "nora_proof"},
		{"if": ["!ev:nora_met"], "node": "nora_0"},
		{"if": [], "node": "nora_noproof"},
	],
}

const NODES := {
	# ------------------------------------------------------------------ ouverture (obligatoire)
	"intro_0": {"who": "gisele", "text": "Tu sors, Sacha ? On commence à sept heures. Bernard a compté les chaises deux fois.", "next": "intro_1"},
	"intro_1": {"who": "sacha", "text": "Juste à la gare. Je reviens pour le gâteau.", "do": ["line"], "next": "intro_2"},
	"intro_2": {"who": "gisele", "text": "Par la rue du Stade ? C'est tout droit. Tout droit, tout droit.", "do": ["call:intro_done"]},

	# ------------------------------------------------------------------ Gisèle
	"gis_loop": {"who": "gisele", "text": "Déjà revenu ? Tu as oublié quelque chose ?", "do": ["ev:gis_loop"], "choices": [
		{"text": "La rue du Stade m'a ramené au rond-point.", "do": ["tell:loop"], "next": "gis_loop_a"},
		{"text": "Non. Rien.", "next": "gis_loop_b"}]},
	"gis_loop_a": {"who": "gisele", "text": "Ha ! Tu as tourné trop tôt. Tout le monde tourne trop tôt, la première fois.", "next": "gis_loop_c"},
	"gis_loop_c": {"who": "sacha", "text": "La première fois ?", "next": "gis_loop_d"},
	"gis_loop_d": {"who": "gisele", "text": "Tu veux une nappe ? J'ai trop de nappes."},
	"gis_loop_b": {"who": "gisele", "text": "Alors aide-moi à porter les nappes. Non ? Bon."},
	"gis_bird": {"who": "gisele", "text": "Tu fais une tête. Qu'est-ce qu'il y a ?", "choices": [
		{"text": "Sur le toit de l'immeuble, l'ombre d'un oiseau est passée sur un nuage.", "do": ["tell:bird"], "next": "gis_bird_a"},
		{"text": "Rien. Le soleil.", "next": "gis_idle"}]},
	"gis_bird_a": {"who": "gisele", "text": "Sur un nuage ? Tu as de bons yeux, toi. Bernard a de bons yeux aussi. Il faudra que je lui dise.", "do": ["note:Tu as parlé de l'oiseau à Gisèle. Elle a parlé de Bernard."]},
	"gis_secret": {"who": "gisele", "text": "Tu as vu Élise, à l'arrêt ? Elle est là tous les soirs.", "do": ["ev:gis_secret_asked"], "choices": [
		{"text": "Elle attend son fils. Le bus ne passe jamais, et elle le sait.", "do": ["tell:elise_secret"], "next": "gis_secret_a"},
		{"text": "Elle attend quelqu'un. Ça ne nous regarde pas.", "next": "gis_secret_b"}]},
	"gis_secret_a": {"who": "gisele", "text": "Oh. Oh, la pauvre. Il faudrait que quelqu'un le dise à Bernard. Enfin, que quelqu'un s'en occupe."},
	"gis_secret_b": {"who": "gisele", "text": "Tu as raison. Tu as toujours raison, toi. C'est agaçant."},
	"gis_idle": {"who": "gisele", "text": "Les Ferrand apportent encore leur taboulé. Personne ne mange leur taboulé. Ils le savent."},

	# ------------------------------------------------------------------ la dispute du gâteau (choix de ta réplique)
	"cake_0": {"who": "pujol", "text": "Sacha ! Toi qui es honnête. Le fraisier, on le coupe en douze ou en seize ?", "next": "cake_1"},
	"cake_1": {"who": "gisele", "text": "En seize. Il y a les enfants.", "next": "cake_2"},
	"cake_2": {"who": "pujol", "text": "Les enfants n'aiment pas la crème. C'est un fait. C'est scientifique.", "choices": [
		{"text": "En douze. Et je prends la part avec la grosse fraise.", "do": ["line", "ev:cake_done"], "next": "cake_a"},
		{"text": "En seize. Je prends la plus petite, je suis au régime depuis 2009.", "do": ["line", "ev:cake_done"], "next": "cake_b"},
		{"text": "Coupez-le en deux et battez-vous.", "do": ["line", "ev:cake_done"], "next": "cake_c"},
		{"text": "Je ne me mêle pas de ça.", "do": ["ev:cake_done"], "next": "cake_d"}]},
	"cake_a": {"who": "pujol", "text": "Voilà ! Quelqu'un de raisonnable. Gisèle, note-le.", "next": "cake_e"},
	"cake_b": {"who": "gisele", "text": "Depuis 2009 ! Tu entends, Pujol ? Voilà de la tenue.", "next": "cake_e"},
	"cake_c": {"who": "pujol", "text": "Ne lui donne pas d'idées.", "next": "cake_e"},
	"cake_d": {"who": "gisele", "text": "Personne ne se mêle jamais de rien, ici. C'est pour ça que ça tient.", "next": "cake_e"},
	"cake_e": {"who": "pujol", "text": "On reprendra ça quand Bernard sera là. Il tranche, Bernard. Littéralement.", "do": ["call:cake_done"]},

	# ------------------------------------------------------------------ M. Pujol
	"pujol_dog": {"who": "pujol", "text": "Tu entends le chien des Martin ? Après, le volet d'en face claque. Toujours. Je l'ai écrit au syndic.", "do": ["ev:pujol_dog"], "choices": [
		{"text": "Toujours dans cet ordre ?", "next": "pujol_dog_a"},
		{"text": "C'est le vent.", "next": "pujol_dog_b"}]},
	"pujol_dog_a": {"who": "pujol", "text": "Le chien, puis le volet. Jamais le volet d'abord. Compte, si tu ne me crois pas. Le syndic ne compte pas."},
	"pujol_dog_b": {"who": "pujol", "text": "Il n'y a jamais de vent, ici. C'est ce qui est bien."},
	"pujol_idle": {"who": "pujol", "text": "Ma femme disait que la fête, c'est le seul soir où on se regarde vraiment. Elle disait ça et elle regardait le gâteau."},

	# ------------------------------------------------------------------ Malik
	"malik_0": {"who": "malik", "text": "Bonsoir, Sacha. Il me reste deux baguettes et une tradition. La tradition, c'est pour Élise.", "do": ["ev:malik_met"], "choices": [
		{"text": "La gare, c'est bien par la rue du Stade ?", "next": "malik_0a"},
		{"text": "Une baguette, pas trop cuite.", "next": "malik_0b"},
		{"text": "Rien, merci.", "next": "malik_0c"}]},
	"malik_0a": {"who": "malik", "text": "Tout droit. Tu y vas maintenant ? Pendant la fête ?", "next": "malik_0a2"},
	"malik_0a2": {"who": "sacha", "text": "Camille m'attend.", "next": "malik_0a3"},
	"malik_0a3": {"who": "malik", "text": "Bien sûr. Repasse si tu veux du pain."},
	"malik_0b": {"who": "malik", "text": "Pas trop cuite. Un euro dix. Comme hier.", "next": "malik_0b2"},
	"malik_0b2": {"who": "sacha", "text": "Hier, je ne suis pas venu.", "next": "malik_0b3"},
	"malik_0b3": {"who": "malik", "text": "Ah. Alors comme demain."},
	"malik_0c": {"who": "malik", "text": "Comme tu veux. Le comptoir est au fond, maintenant. On y est mieux."},
	"malik_idle": {"who": "malik", "text": "Le four est chaud jusqu'à huit heures. Après, je fais ma tournée pendant que le quartier mange."},
	"malik_anomaly": {"who": "malik", "text": "Tu as la tête de quelqu'un qui a regardé en l'air.", "do": ["ev:malik_anomaly"], "choices": [
		{"text": "Venez au comptoir du fond. Il faut que je vous montre quelque chose.", "do": ["tell:bird:private", "tell:car:private"], "next": "malik_priv"},
		{"if": ["public"], "text": "Vous ne trouvez pas que le ciel est bizarre, ce soir ? L'oiseau, la voiture…", "do": ["tell:bird:public", "tell:car:public"], "next": "malik_pub"},
		{"text": "Rien. Une baguette.", "next": "malik_0b"}]},
	"malik_priv": {"who": "malik", "text": "Ici, la caméra de la rue ne voit pas. C'est pour ça que j'ai bougé le comptoir. Vas-y.", "next": "malik_priv2"},
	"malik_priv2": {"who": "sacha", "text": "Ça se répète. Exactement pareil. Je peux le refaire et ça recommence.", "next": "malik_priv3"},
	"malik_priv3": {"who": "malik", "text": "…", "next": "malik_priv4"},
	"malik_priv4": {"who": "malik", "text": "Ce soir, pendant qu'ils tendent la bâche, je fais ma tournée. Je coupe le compteur de l'arrière-boutique, comme tous les soirs, et je laisse le portail de la cour ouvert sur la venelle.", "next": "malik_priv5"},
	"malik_priv5": {"who": "malik", "text": "Ce compteur, c'est aussi celui de la caméra de la venelle. Je dis ça, je ne dis rien. Tu prends une baguette ? Il faut que tu sortes avec quelque chose.", "do": ["note:Malik coupera le compteur pendant sa tournée : la caméra de la venelle s'éteindra. Le portail de sa cour sera ouvert."]},
	"malik_pub": {"who": "malik", "text": "Les oiseaux, ça vole, Sacha. Les voitures, ça roule.", "next": "malik_pub2"},
	"malik_pub2": {"who": "malik", "text": "Tu prends quelque chose ou tu fais la météo ? Il y a du monde.", "do": ["note:Malik a coupé court quand tu as parlé devant les autres."]},
	"malik_guarded": {"who": "malik", "text": "Tu as vu le prix du beurre ? Non ? Moi non plus. Je ne regarde plus rien.", "choices": [
		{"text": "Malik, à propos de tout à l'heure…", "next": "malik_guarded2"},
		{"text": "Bonne soirée.", "next": ""}]},
	"malik_guarded2": {"who": "malik", "text": "Pas ici. Pas maintenant. Et pas devant Gisèle, jamais."},
	"malik_helps_idle": {"who": "malik", "text": "Pendant la bâche. Pas avant. Les choses ont un ordre, ici."},
	"malik_tournee": {"who": "malik", "text": "C'est l'heure de ma tournée. Le compteur est coupé, le portail est ouvert. Ne traîne pas.", "do": ["call:malik_tournee"]},

	# ------------------------------------------------------------------ Élise
	"elise_0": {"who": "elise", "text": "Bonsoir. Tu vas à la fête ?", "choices": [
		{"text": "À la gare. Camille m'attend.", "next": "elise_0a"},
		{"text": "Plus tard, oui.", "next": "elise_0b"}]},
	"elise_0a": {"who": "elise", "text": "Ah.", "next": "elise_0a2"},
	"elise_0a2": {"who": "elise", "text": "Bon courage."},
	"elise_0b": {"who": "elise", "text": "Ils ont ressorti la bâche de l'an dernier. Elle sent la cave. Tous les ans, elle sent la cave."},
	"elise_loop": {"who": "elise", "text": "Tu es déjà passé par là, non ? Tout à l'heure.", "do": ["ev:elise_loop"], "choices": [
		{"text": "La rue m'a ramené ici.", "next": "elise_loop_a"},
		{"text": "Je me suis trompé de chemin.", "next": "elise_loop_b"}]},
	"elise_loop_a": {"who": "elise", "text": "Oui.", "next": "elise_loop_a2"},
	"elise_loop_a2": {"who": "elise", "text": "Il est quelle heure ?", "next": "elise_time"},
	"elise_loop_b": {"who": "elise", "text": "Ça arrive. Il est quelle heure ?", "next": "elise_time"},
	"elise_time": {"who": "sacha", "text": "{clock}.", "next": "elise_time2"},
	"elise_time2": {"who": "elise", "text": "Alors j'ai encore le temps."},
	"elise_bird": {"who": "sacha", "text": "L'oiseau, sur le toit. Son ombre est passée sur un nuage.", "do": ["ev:elise_bird", "tell:bird"], "next": "elise_bird2"},
	"elise_bird2": {"who": "elise", "text": "Oui. Tu leur as dit que tu l'avais vu ?", "choices": [
		{"if": ["!mem:gisele:bird", "!mem:malik:bird", "!mem:bernard:bird"], "text": "Non. À personne.", "next": "elise_bird3"},
		{"if": ["mem:gisele:bird"], "text": "À Gisèle.", "next": "elise_told"},
		{"if": ["mem:malik:bird", "!mem:gisele:bird"], "text": "À Malik.", "next": "elise_told_malik"},
		{"text": "Pourquoi ? Qui ça, « ils » ?", "next": "elise_bird3"}]},
	"elise_told": {"who": "elise", "text": "Alors Bernard le sait. Gisèle n'a jamais gardé une chose plus de cinq minutes.", "next": "elise_bird3"},
	"elise_told_malik": {"who": "elise", "text": "Malik, ça va. Malik a un comptoir.", "next": "elise_bird3"},
	"elise_bird3": {"who": "elise", "text": "Tu as l'heure ?", "next": "elise_bird4"},
	"elise_bird4": {"who": "sacha", "text": "{clock}.", "next": "elise_bird5"},
	"elise_bird5": {"who": "elise", "text": "Le bus de dix-huit heures trente-deux. J'attends mon fils. Tu peux attendre avec moi, si tu veux. Sans parler.", "do": ["obs:elise_son", "note:Élise attend son fils au bus de 18 h 32, tous les soirs."], "choices": [
		{"text": "J'attends avec vous.", "do": ["call:elise_wait"], "next": "elise_wait"},
		{"text": "Une autre fois.", "next": "elise_later"}]},
	"elise_wait": {"who": "elise", "text": "Assieds-toi. Ne regarde pas la rue, ça ne la fait pas venir plus vite."},
	"elise_later": {"who": "elise", "text": "Comme tu veux. Je serai là. Je suis toujours là."},
	"elise_wait_again": {"who": "elise", "text": "Tu viens attendre ?", "choices": [
		{"text": "Oui.", "do": ["call:elise_wait"], "next": "elise_wait"},
		{"text": "Pas maintenant.", "next": ""}]},
	"elise_waited": {"who": "elise", "text": "Il ne viendra pas ce soir non plus.", "next": "elise_waited2"},
	"elise_waited2": {"who": "elise", "text": "Merci. Tout à l'heure, quand ils tendront la bâche, j'étendrai mon drap dans la venelle. La caméra n'aime pas les draps. Et mon portillon sera ouvert : on passe par l'allée, sur le côté de ma maison.", "do": ["note:Élise étendra son drap dans la venelle et ouvrira son passage pendant la bâche."]},
	"elise_after": {"who": "elise", "text": "Le drap, pendant la bâche. Pas avant : ils le verraient."},
	"elise_closed": {"who": "elise", "text": "Tu as raconté mes affaires devant tout le monde. Mon portillon est fermé, Sacha. Et Bernard est au courant que tu fouines.", "do": ["note:Élise sait que tu as raconté son secret. Elle a prévenu Bernard."]},
	"elise_broken": {"who": "elise", "text": "Tu es parti. Ce n'est pas grave. Personne ne reste jusqu'au bus."},

	# ------------------------------------------------------------------ Bernard
	"bernard_0": {"who": "bernard", "text": "Sacha ! Les chaises, c'est par là. Non, pas celles-là : celles-là sont aux Ferrand.", "do": ["ev:bernard_met"], "choices": [
		{"text": "Je vais à la gare, Bernard.", "next": "bernard_0a"},
		{"text": "Vous avez besoin d'aide ?", "next": "bernard_0b"}]},
	"bernard_0a": {"who": "bernard", "text": "À la gare ? Ce soir ?", "next": "bernard_0a2"},
	"bernard_0a2": {"who": "bernard", "text": "Bon. Sois là pour le gâteau. On ne coupe pas sans tout le monde."},
	"bernard_0b": {"who": "bernard", "text": "De l'aide, j'en ai. Ce qu'il me faut, c'est de l'ordre. La bâche à sept heures moins le quart, le gâteau à huit heures. Comme chaque année."},
	"bernard_idle": {"who": "bernard", "text": "Une fête, c'est un horaire. Les gens croient que c'est de la joie. C'est un horaire."},
	"bernard_confront": {"who": "bernard", "text": "{bernard_source}", "do": ["ev:bernard_confront"], "next": "bernard_confront2"},
	"bernard_confront2": {"who": "bernard", "text": "Ici, on regarde la table. Le ciel, il se débrouille très bien sans toi."},
	"bernard_secret": {"who": "bernard", "text": "Tu cherches quelqu'un ?", "do": ["ev:bernard_secret_asked"], "choices": [
		{"text": "Vous saviez qu'Élise attend un bus qui ne passe jamais ?", "do": ["tell:elise_secret"], "next": "bernard_secret_a"},
		{"text": "Non. Je regarde.", "next": "bernard_idle"}]},
	"bernard_secret_a": {"who": "bernard", "text": "Je sais tout ce qui se passe dans ce quartier, Sacha. Mais merci de me le dire devant les gens. C'est noté."},
	"bernard_guard": {"who": "bernard", "text": "La venelle, c'est pour le comité. Tu veux aider ? Va tenir un coin de bâche.", "choices": [
		{"text": "M. Pujol et Gisèle se disputent pour le gâteau.", "do": ["call:bernard_dispute"], "next": "bernard_guard_a"},
		{"text": "D'accord.", "next": ""}]},
	"bernard_guard_a": {"who": "bernard", "text": "Encore ! On ne coupe PAS avant huit heures. Personne ne bouge d'ici.", "next": "bernard_guard_b"},
	"bernard_guard_b": {"who": "voisins", "text": "[Bernard s'éloigne vers la place en agitant son carnet.]"},

	# ------------------------------------------------------------------ Nora
	"nora_0": {"who": "nora", "text": "Tu cherches quelque chose ?", "do": ["ev:nora_met"], "choices": [
		{"if": ["ev:looped"], "text": "La rue du Stade me ramène au rond-point.", "next": "nora_0a"},
		{"text": "Vous êtes qui ?", "next": "nora_0b"},
		{"text": "Rien.", "next": "nora_0c"}]},
	"nora_0a": {"who": "nora", "text": "Une fois, ça peut être toi. Deux fois, ça peut être la rue. Tu as regardé la voiture ?", "do": ["obj:Refaire le trajet et regarder la voiture grise.", "note:Nora : « Une fois, ça peut être toi. Deux fois, ça peut être la rue. »"]},
	"nora_0b": {"who": "nora", "text": "Nora. Troisième étage. Tu ne m'as jamais vue parce que je ne vais pas aux fêtes. Je regarde les caméras. Elles, elles y vont.", "next": "nora_noproof"},
	"nora_0c": {"who": "nora", "text": "Alors regarde en l'air. Ça occupe."},
	"nora_noproof": {"who": "nora", "text": "Reviens quand tu auras vu quelque chose que tu peux refaire. Pas une impression. Un truc qui recommence."},
	"nora_proof": {"who": "nora", "text": "Raconte.", "choices": [
		{"if": ["fact:bird"], "text": "Depuis le toit, l'ombre de l'oiseau passe sur un nuage. Toutes les vingt secondes, à peu près.", "do": ["tell:bird"], "next": "nora_p_bird"},
		{"if": ["fact:car_twice"], "text": "La même voiture grise. Le même signe de la main. Chaque fois que je prends la rue du Stade.", "do": ["tell:car"], "next": "nora_p_car"},
		{"if": ["fact:plane_twice"], "text": "Un avion. Deux fois la même courbe, au-dessus de la cheminée des Ferrand.", "do": ["tell:plane"], "next": "nora_p_plane"},
		{"if": ["fact:dog_twice"], "text": "Le chien des Martin, puis le volet. Toujours pareil, à la seconde.", "do": ["tell:dog"], "next": "nora_p_dog"}]},
	"nora_p_bird": {"who": "nora", "text": "Vingt-deux. Toutes les vingt-deux secondes. Mais tu as compté, c'est bien.", "next": "nora_reveal"},
	"nora_p_car": {"who": "nora", "text": "Il fait ce geste depuis trois ans. Il me l'a fait à moi aussi. Je lui ai répondu, une fois. Ça n'a rien changé.", "next": "nora_reveal"},
	"nora_p_plane": {"who": "nora", "text": "Le 17 h 51. Il n'atterrit jamais nulle part.", "next": "nora_reveal"},
	"nora_p_dog": {"who": "nora", "text": "Pujol l'a remarqué avant toi. Il a écrit au syndic. Le syndic, c'est Bernard.", "next": "nora_reveal"},
	"nora_reveal": {"who": "nora", "text": "Moi, un soir, j'ai entendu ma voix derrière une porte. J'étais devant la porte.", "next": "nora_reveal2"},
	"nora_reveal2": {"who": "nora", "text": "Je sais déplacer des portes, Sacha. Pas toutes. Seulement quand personne ne regarde. Et ici, ce sont les caméras qui regardent.", "next": "nora_reveal3"},
	"nora_reveal3": {"who": "nora", "text": "Prends ça. Un talkie. Quand tu me fais signe, je relie. L'ascenseur de l'immeuble et la chambre froide de Malik. Va dans le hall : quand la caméra du hall ne regarde plus l'ascenseur, appelle.", "do": ["call:nora_talkie"]},
	"nora_lift_remind": {"who": "nora", "text": "Le hall. La caméra du coin. Quand sa lentille regarde la porte vitrée, l'ascenseur est à nous. Appelle avec le talkie."},
	"nora_local": {"who": "nora", "text": "Tu vois ? Ça tient tant que personne ne regarde.", "next": "nora_local2"},
	"nora_local2": {"who": "nora", "text": "Sur le toit, il y a un local. Une armoire qui claque juste avant que le jour baisse. Je n'ai jamais pu y entrer.", "next": "nora_local3"},
	"nora_local3": {"who": "nora", "text": "La caméra de la cour regarde le local vélos, et elle ne bouge jamais. Celle du toit regarde le local, et elle tourne. Une qui dort les yeux ouverts, une qui fait la ronde. Je t'attends sur le banc de la cour.", "do": ["call:nora_to_local"]},
	"nora_bache": {"who": "nora", "text": "La venelle. La porte de service. Une caméra au coin, qui tourne entre l'avenue et la porte. Aveugle-la, ou profite de sa ronde. Je serai au fond de la venelle.", "do": ["call:nora_to_service"], "next": "nora_bache2"},
	"nora_bache2": {"who": "nora", "text": "{help_summary}"},
	"nora_ciel": {"who": "nora", "text": "Ne parle pas trop fort. D'en bas, ils entendent ce qu'ils veulent."},
}

## Ce que Nora dit en refusant ou en reliant (le refus donne toujours une information exploitable).
const NORA := {
	"no_trust": "Pas encore. Montre-moi que tu sais regarder.",
	"no_talkie": "",
	"not_there": "Attends, je n'y suis pas. J'y vais.",
	"arrived": "J'y suis. Fais-moi signe quand c'est bon.",
	"seen": "Non. {cam} regarde {end}.",
	"occupied": "Quelqu'un est dans le passage. Je ne relie pas sur quelqu'un.",
	"watched": "Pas devant Bernard. Il regarde la porte.",
	"busy": "Je suis déjà dessus.",
	"working": "Je relie. Ne bouge pas.",
	"failed": "Elle a tourné. Rien n'a bougé. Recommence quand tu veux.",
	"linked": "C'est ouvert. Vas-y.",
	"closed": "Ça s'est refermé. Une caméra a retrouvé la porte.",
	"no_passage": "Il n'y a rien à relier par ici.",
}

const END_LABELS := {"lift": "l'ascenseur", "froide": "la chambre froide", "velos": "le local vélos", "local": "le local du toit",
	"service": "la porte de service", "dessus": "l'autre porte"}

## Indices facultatifs, trois niveaux : un détail, la règle, puis l'action précise.
const HINTS := {
	"rondpoint": ["Regarde la voiture grise quand elle te croise.", "Un point en hauteur montrerait où mène la rue du Stade.", "L'escalier de secours de l'immeuble, à droite du hall, monte jusqu'au toit."],
	"oiseau": ["Sur le toit, regarde le grand nuage au-dessus de la cour.", "Reste près de la rambarde : l'oiseau repasse toutes les vingt secondes environ.", "Raconte ce que tu as vu à Nora (au muret de la venelle), à Malik ou à Élise."],
	"lift": ["La caméra du hall tourne. Regarde où pointe sa lentille.", "Nora ne relie que si aucune caméra ne voit ni l'ascenseur ni la chambre froide.", "Reste dans le hall. Quand la caméra regarde la porte vitrée, appelle Nora avec le talkie."],
	"local": ["Dans la cour, une caméra ne bouge jamais.", "Un objet assez haut, posé entre une caméra et une porte, l'empêche de la voir. Celle du toit, elle, tourne.", "Pousse le bac à cartons à deux pas du local vélos, du côté de la caméra de la cour. Puis appelle quand la caméra du toit regarde ailleurs."],
	"service": ["La caméra du coin de la venelle regarde tour à tour l'avenue et la porte.", "On peut l'aveugler : un objet haut, un drap, ou plus de courant. Sinon, il reste sa ronde.", "Pousse le chariot de chaises dans la venelle, juste avant la porte, ou appelle Nora quand la caméra regarde l'avenue. Si Bernard surveille, fais-le partir."],
	"ciel": ["Regarde par la fente, au-dessus de la table du gâteau.", "Nora t'attend au bout de la passerelle.", "Franchis la porte, ou reste auprès de Nora."],
}

const OBJECTIVES := {
	"start": "Rejoindre Camille à la gare : rue du Stade, tout droit vers l'est.",
	"looped": "La rue du Stade ramène au rond-point. Comprendre pourquoi : demander son chemin, ou trouver un point en hauteur.",
	"toit": "Observer le ciel depuis le toit de l'immeuble.",
	"tell": "Raconter ce que tu as vu à quelqu'un : Nora, Malik ou Élise.",
	"nora": "Montrer à Nora quelque chose qui se répète.",
	"lift": "Dans le hall de l'immeuble, appeler Nora quand la caméra ne voit pas l'ascenseur.",
	"after_lift": "Écouter Nora, dans l'arrière-boutique.",
	"local": "Relier le local vélos (cour) au local du toit : aucune caméra ne doit voir l'un ou l'autre.",
	"armoire": "Examiner l'armoire du local technique.",
	"bache": "Rejoindre la place pendant qu'ils tendent la bâche. Trouver la porte de service.",
	"service": "Ouvrir la porte de service de la salle des fêtes avec Nora, sans qu'aucune caméra ne la voie.",
	"ciel": "Regarder par la fente.",
	"porte": "La porte, au bout de la passerelle.",
}

const MESSAGES := {
	"camille": "Camille : Je suis à la gare à 19 h. Tu prends la rue du Stade, c'est tout droit. Tu ne peux pas te tromper.",
	"camille2": "Camille : Tu es où ? Le train est à quai.",
}

## Observations écrites au carnet (uniquement ce que le joueur a réellement vu ou entendu).
const NOTES := {
	"car_1": "Une voiture grise m'a laissé passer. Le conducteur a levé la main.",
	"car_twice": "La même voiture grise, le même geste de la main, au même endroit.",
	"loop": "La rue du Stade m'a ramené au rond-point de l'entrée.",
	"plane_1": "Un avion au-dessus de la cheminée des Ferrand.",
	"plane_twice": "Le même avion, la même courbe au-dessus de la cheminée. Deux fois.",
	"dog_1": "Un chien aboie, puis un volet claque, en face.",
	"dog_twice": "Le chien, puis le volet. Exactement le même intervalle. Encore.",
	"bird": "Depuis le toit : un oiseau à hauteur de la rambarde… et son ombre sur un nuage.",
	"relay": "Dans le local du toit : un clac de relais, puis la lumière du dehors a baissé.",
	"armoire": "Schéma du local : « Plafond. Trappe de service : salle des fêtes, côté venelle. »",
	"transmit": "{from} est allé parler à {to}.",
	"slit": "Par la fente : la fête, en bas. Quelqu'un avec mes chaussures prend du gâteau.",
}

## Sous-titres des sons requis : le chapitre se joue sans le son.
const CAPTIONS := {
	"relay": "[Clac sec d'un relais, dans l'armoire]",
	"dog": "[Un chien aboie]",
	"shutter": "[Un volet claque]",
	"bird": "[Un oiseau crie près de la rambarde]",
	"motor": "[Moteur de caméra]",
	"beep": "[Bip du talkie]",
	"car": "[Une voiture approche]",
	"laugh": "[Rires, en bas]",
	"chairs": "[Chaises qu'on déplie, sur la place]",
	"ding": "[Ding de l'ascenseur]",
	"plane": "[Un avion, très haut]",
}

const CREDITS := [
	["LE CIEL EST BAS", "Chapitre 1 · La fête des voisins"],
	["Direction et idée originale", "Julien"],
	["Développement, écriture, sons", "Claude (Anthropic)"],
	["Socle Godot et chaîne Android du dépôt", "Astra"],
	["Studio", "Super Essence Studio"],
	["Police des titres", "Archivo Black (SIL Open Font License)"],
	["Moteur", "Godot Engine 4.5 (licence MIT)"],
	["", "Merci d'avoir joué. Qui a posé les chaussures ?"],
]

const LORE := [
	"Ici, le pain est chaud à dix-huit heures. Tous les jours. À la minute.",
	"La fête des voisins commence à sept heures. Bernard a compté les chaises deux fois.",
	"Le bus de 18 h 32 est le seul de la grille.",
	"Le ciel est très propre, ce soir. Personne ne le dit.",
	"Les caméras ne regardent pas les gens. Elles regardent les passages.",
]
