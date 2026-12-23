class_name Donnees
## Toutes les valeurs du jeu : héros, Secs, progression, quêtes, chapitres.

const ALLIE := Color("35a7ff")
const ADVERSE := Color("ff4d5a")
const JOUEUR := Color("b8ff3c")
const SEVE := Color("ffc23a")

const SEUILS: Array[int] = [0, 8, 20, 36, 55]
const STADES: Array[String] = ["Graine", "Pousse", "Arbrisseau", "Arbre", "En fleur"]
const PORTAGE := 10
const ORDRE: Array[String] = ["braise", "pic", "mousse", "glouk", "motte", "hulotte", "luce", "aman"]

## genre du tir : eventail, rafale, onde, balayage, cloche, plume, rayon, nuage
const HEROS := {
	"braise": {"nom": "Braise", "titre": "La renarde qui souffle le chaud", "role": "Assaut", "couleur": "ff8a2b",
		"pv": 4000, "vitesse": 4.35, "genre": "eventail", "n": 7, "ouverture": 0.62, "degats": 252, "portee": 5.6, "v": 15.0, "r": 0.2, "recharge": 1.55, "delai": 0.06,
		"super": "ruee", "super_nom": "Traînée", "super_portee": 6.8, "super_degats": 700, "super_cout": 4400,
		"tir_txt": "Un éventail de sept braises. De près, tout touche.", "super_txt": "Fonce tout droit et laisse le sol en feu.",
		"histoire": "Elle a gardé le dernier feu de l'hiver dans une courge. Depuis, elle refuse de prêter sa courge."},
	"pic": {"nom": "Pic", "titre": "Le hérisson qui n'a rien demandé", "role": "Tireur", "couleur": "b98a5a",
		"pv": 3500, "vitesse": 4.2, "genre": "rafale", "n": 5, "ouverture": 0.05, "degats": 445, "portee": 9.2, "v": 19.0, "r": 0.17, "recharge": 1.7, "delai": 0.05, "cadence": 0.075,
		"super": "boule", "super_nom": "Roule-boule", "super_portee": 9.0, "super_degats": 620, "super_cout": 4300,
		"tir_txt": "Cinq épines à la file, loin et droit.", "super_txt": "Se met en boule et rebondit sur tout ce qui dépasse.",
		"histoire": "Il voulait dormir jusqu'au printemps. Le printemps n'est pas venu. Il est très fatigué et très fâché."},
	"mousse": {"nom": "Mousse", "titre": "L'ours qu'on prend pour une colline", "role": "Colosse", "couleur": "7fae4b",
		"pv": 6300, "vitesse": 4.05, "genre": "onde", "n": 2, "ouverture": 0.7, "degats": 440, "portee": 3.5, "v": 15.0, "r": 0.5, "recharge": 1.05, "delai": 0.08, "cadence": 0.2,
		"super": "grondement", "super_nom": "Grondement", "super_portee": 4.6, "super_degats": 500, "super_cout": 4200,
		"tir_txt": "Deux coups de poing qui font trembler l'air devant lui.", "super_txt": "Un rugissement qui assomme autour et l'enveloppe d'écorce.",
		"histoire": "Il est resté assis si longtemps que la forêt lui a poussé dessus. Il n'ose plus se laver, il y a des locataires."},
	"glouk": {"nom": "Glouk", "titre": "Le crapaud au seau", "role": "Lanceur", "couleur": "4fc56a",
		"pv": 3900, "vitesse": 4.2, "genre": "cloche", "n": 1, "ouverture": 0.0, "degats": 1245, "portee": 7.8, "v": 10.5, "r": 1.65, "recharge": 1.6, "delai": 0.06,
		"super": "bond", "super_nom": "Grand saut", "super_portee": 8.2, "super_degats": 900, "super_cout": 4000,
		"tir_txt": "Une grosse bulle par-dessus les murs. Elle éclate là où elle tombe.", "super_txt": "Saute, écrase et ralentit tout le monde.",
		"histoire": "Sa mare a séché. Il a sauvé l'essentiel : un seau. L'eau, il l'a oubliée."},
	"motte": {"nom": "Motte", "titre": "La taupe qui prend des raccourcis", "role": "Assassin", "couleur": "8f7bd6",
		"pv": 4900, "vitesse": 4.6, "genre": "balayage", "n": 1, "ouverture": 2.3, "degats": 1030, "portee": 2.7, "v": 0.0, "r": 0.4, "recharge": 1.0, "delai": 0.1,
		"super": "tunnel", "super_nom": "Tunnel", "super_portee": 2.8, "super_degats": 900, "super_cout": 4200,
		"tir_txt": "Un grand coup de griffes, large et brutal, au contact.", "super_txt": "Disparaît sous terre et ressort où ça dérange.",
		"histoire": "Elle a creusé jusqu'aux racines du monde et dit qu'il y a quelqu'un en bas. Personne ne l'écoute, elle est myope."},
	"hulotte": {"nom": "Hulotte", "titre": "La chouette qui avait raison", "role": "Précision", "couleur": "c9b8ff",
		"pv": 3200, "vitesse": 4.15, "genre": "plume", "n": 1, "ouverture": 0.0, "degats": 1020, "portee": 10.8, "v": 24.0, "r": 0.2, "recharge": 1.75, "delai": 0.08, "bonus_loin": 1.15,
		"super": "bourrasque", "super_nom": "Bourrasque", "super_portee": 9.5, "super_degats": 450, "super_cout": 4300,
		"tir_txt": "Une plume rapide. Plus la cible est loin, plus elle fait mal.", "super_txt": "Un mur de vent qui repousse et fait lâcher la sève.",
		"histoire": "Elle avait prédit la sécheresse il y a cent ans. Elle est ravie. Enfin, triste. Mais ravie."},
	"luce": {"nom": "Luce", "titre": "La luciole de garde", "role": "Soutien", "couleur": "ffe066",
		"pv": 3600, "vitesse": 4.4, "genre": "rayon", "n": 1, "ouverture": 0.0, "degats": 950, "soin": 560, "portee": 7.8, "v": 17.0, "r": 0.32, "recharge": 1.25, "delai": 0.06,
		"super": "halo", "super_nom": "Halo", "super_portee": 3.8, "super_degats": 0, "super_cout": 3900,
		"tir_txt": "Un éclat qui blesse les adversaires et soigne les amis qu'il traverse.", "super_txt": "Un dôme de lumière qui soigne pendant quatre secondes.",
		"histoire": "Les autres lucioles sont parties chercher la lumière. Elle est restée, au cas où la lumière reviendrait."},
	"aman": {"nom": "Aman", "titre": "Le sage qu'il ne faut pas lécher", "role": "Contrôle", "couleur": "ff5d6c",
		"pv": 3900, "vitesse": 4.1, "genre": "nuage", "n": 1, "ouverture": 0.0, "degats": 405, "portee": 7.2, "v": 12.0, "r": 1.6, "recharge": 1.7, "delai": 0.07,
		"super": "rejeton", "super_nom": "Rejeton", "super_portee": 5.0, "super_degats": 420, "super_cout": 4300,
		"tir_txt": "Un nuage de spores qui reste sur place et ronge.", "super_txt": "Plante un petit champignon très mal élevé qui tire tout seul.",
		"histoire": "Il parle aux racines. Elles répondent, mais très lentement. Leur dernière conversation dure depuis onze ans."},
}

const SECS := {
	"sec_rampant": {"nom": "Rampant", "pv": 1500, "vitesse": 3.3, "degats": 380, "portee": 1.5, "cadence": 1.0, "delai": 0.21, "rayon": 0.5, "gouttes": 1, "points": 1},
	"sec_cracheur": {"nom": "Cracheur", "pv": 1700, "vitesse": 2.6, "degats": 420, "portee": 7.0, "cadence": 1.9, "delai": 0.16, "rayon": 0.5, "gouttes": 1, "points": 2},
	"sec_colosse": {"nom": "Colosse", "pv": 6500, "vitesse": 2.0, "degats": 950, "portee": 2.3, "cadence": 1.9, "delai": 0.43, "rayon": 0.9, "gouttes": 3, "points": 5},
	"grand_sec": {"nom": "Grand Sec", "pv": 30000, "vitesse": 1.8, "degats": 1300, "portee": 4.2, "cadence": 2.6, "delai": 0.43, "rayon": 1.6, "gouttes": 10, "points": 25},
}

const HABILLAGES := {
	"braise": ["Rousse", "Renarde polaire", "Cendre"], "pic": ["Ronchon", "Cactus", "Hérisson des neiges"],
	"mousse": ["Forestier", "Ours des neiges", "Mousse d'automne"], "glouk": ["Mare", "Dendrobate", "Mare bleue"],
	"motte": ["Mineuse", "Rose des sables", "Charbon"], "hulotte": ["Grand bois", "Harfang", "Crépuscule"],
	"luce": ["Lanterne", "Coccinelle", "Nuit bleue"], "aman": ["Amanite", "Lactaire bleu", "Bolet"]}
const PRIX_HABILLAGE := [0, 250, 600]
const PRIX_NIVEAU := [0, 0, 30, 60, 100, 160, 240, 340, 460, 600]
const NIVEAU_MAX := 9

const ARENES := {
	"clairiere": {"nom": "La Clairière", "sous": "Un matin d'été"},
	"automne": {"nom": "Le Bois Roux", "sous": "Fin d'après-midi"},
	"marais": {"nom": "Le Marais", "sous": "Là où ça brille"},
	"givre": {"nom": "Le Névé", "sous": "Première neige"},
	"chene": {"nom": "Le Vieux Chêne", "sous": "Nuit blanche"}}
const ROTATION: Array[String] = ["clairiere", "automne", "marais", "givre"]

## Chemin des saisons : paliers en pétales totaux
const CHEMIN: Array = [
	[10, "graines", 60], [25, "heros", "glouk"], [45, "graines", 80], [70, "habillage", "pic:1"], [100, "heros", "motte"],
	[135, "graines", 120], [175, "habillage", "braise:1"], [220, "heros", "hulotte"], [270, "graines", 160], [330, "habillage", "mousse:1"],
	[400, "heros", "luce"], [480, "graines", 220], [560, "habillage", "glouk:1"], [650, "heros", "aman"], [750, "graines", 280],
	[860, "habillage", "motte:1"], [980, "graines", 340], [1100, "habillage", "hulotte:1"], [1250, "graines", 420], [1400, "habillage", "luce:1"],
	[1600, "graines", 500], [1800, "habillage", "aman:1"], [2050, "graines", 700], [2350, "habillage", "braise:2"], [2700, "graines", 1000],
	[3200, "habillage", "aman:2"]]

const QUETES := [
	{"id": "depot", "txt": "Verse %d gouttes à ton arbre", "n": [25, 40], "gain": 60},
	{"id": "ko", "txt": "Mets %d adversaires KO", "n": [8, 14], "gain": 60},
	{"id": "victoire", "txt": "Gagne %d parties de Floraison", "n": [2, 3], "gain": 80},
	{"id": "super", "txt": "Déclenche %d supers", "n": [6, 10], "gain": 50},
	{"id": "vol", "txt": "Vole %d gouttes à l'arbre adverse", "n": [3, 6], "gain": 70},
	{"id": "vague", "txt": "Tiens %d vagues en Nuit blanche", "n": [4, 7], "gain": 70},
	{"id": "soin", "txt": "Fais grandir ton arbre de %d stades", "n": [5, 8], "gain": 60},
	{"id": "cosse", "txt": "Casse %d cosses", "n": [8, 15], "gain": 50}]

## Héros qui rejoignent l'équipe en fin de chapitre
const RALLIEMENTS := {1: "glouk", 3: "motte", 4: "hulotte", 6: "luce", 7: "aman"}

const NOMS_BOTS: Array[String] = ["Fougère", "Tilleul", "Ronce", "Lierre", "Bruyère", "Sureau", "Aubépine", "Chardon", "Osier", "Genêt", "Houx", "Myrtille", "Prunelle", "Sauge", "Cresson", "Pissenlit", "Orme", "Bouleau", "Noisette", "Ortie", "Mélisse", "Charme", "Cornouille", "Trèfle", "Nielle", "Bardane"]

const ASTUCES: Array[String] = [
	"Un arbre adverse frappé rend ses gouttes. Le vol compte double : tu gagnes, l'autre perd.",
	"À partir de cinq gouttes tu brilles trop pour te cacher dans les hautes herbes.",
	"Un appui bref sur le bouton de tir vise tout seul. Maintiens pour viser toi-même.",
	"Ton arbre soigne dès qu'il devient une pousse. Reviens respirer.",
	"Dans la dernière minute la source déborde. Garde des munitions pour ce moment.",
	"Un stade atteint ne se perd jamais, même si on te vole.",
	"Les cosses rouges se cassent au tir : deux gouttes, sans passer par le centre.",
	"Livrer deux gouttes vaut mieux qu'en perdre dix.",
	"Les tirs en cloche passent au-dessus des murs. Le reste, non."]

## Aventure. avant/apres : [qui, réplique]. regle : modifie le combat.
const CHAPITRES: Array = [
	{"titre": "La source toussote", "arene": "clairiere", "mode": "floraison", "allies": ["mousse", "pic"], "adverses": ["glouk", "motte", "pic"], "regle": {"objectif": 25, "duree": 150.0, "difficulte": 0.1},
		"avant": [["braise", "Elle a toussé. La source. Une toux sèche."], ["pic", "Une source sèche, ça s'appelle un trou."], ["mousse", "Il en reste assez pour un arbre. Un seul."], ["braise", "Alors ce sera le nôtre. Désolée pour ceux d'en face."]],
		"apres": [["mousse", "Il pousse. Regardez, il pousse."], ["glouk", "Hé ! Et nous, on boit quoi ?"], ["braise", "... On verra ça plus tard."]]},
	{"titre": "Le seau de la discorde", "arene": "clairiere", "mode": "floraison", "allies": ["mousse", "pic"], "adverses": ["glouk", "glouk", "motte"], "regle": {"objectif": 35, "duree": 165.0, "difficulte": 0.2},
		"avant": [["glouk", "Vous avez volé notre eau !"], ["pic", "On n'a rien volé. On est arrivés avant."], ["glouk", "C'est exactement ce que dit un voleur bien organisé."], ["glouk", "Rends-moi mon seau, au moins."], ["mousse", "Il est sur ta tête."]],
		"apres": [["glouk", "D'accord. Vous n'avez pas volé l'eau."], ["glouk", "Mais alors, qui ?"]]},
	{"titre": "Quelque chose gratte", "arene": "chene", "mode": "nuit", "allies": ["mousse", "glouk"], "regle": {"vagues": 3, "difficulte": 0.35},
		"avant": [["mousse", "Le vieux chêne tremble. Il n'y a pas de vent."], ["glouk", "Il y a du bois mort qui marche, par contre."], ["pic", "Quoi ?"], ["glouk", "Du bois mort. Qui marche. Vers nous."]],
		"apres": [["braise", "Ils ne voulaient pas nous manger. Ils voulaient l'arbre."], ["mousse", "Ils avaient soif."]]},
	{"titre": "La myope a tout vu", "arene": "automne", "mode": "floraison", "allies": ["glouk", "mousse"], "adverses": ["motte", "pic", "motte"], "regle": {"objectif": 45, "duree": 180.0, "difficulte": 0.3},
		"avant": [["motte", "Stop. Vous plantez au mauvais endroit."], ["braise", "Et toi tu parles à un buisson."], ["motte", "Je sais. Il écoute mieux que toi."], ["motte", "Il y a quelqu'un sous les racines. Quelqu'un qui boit tout."]],
		"apres": [["motte", "Bon. Vous tapez fort. Je viens avec vous."], ["pic", "On ne t'a pas invitée."], ["motte", "J'ai déjà creusé dans ton sac."]]},
	{"titre": "Avance d'une tête", "arene": "automne", "mode": "floraison", "allies": ["motte", "pic"], "adverses": ["hulotte", "hulotte", "mousse"], "regle": {"objectif": 45, "duree": 180.0, "avance": [0, 12], "difficulte": 0.3},
		"avant": [["hulotte", "Vous êtes en retard de cent ans et de douze gouttes."], ["braise", "On rattrape vite."], ["hulotte", "C'est ce qu'ont dit les dinosaures."]],
		"apres": [["hulotte", "Statistiquement, je ne pouvais pas perdre."], ["pic", "Statistiquement, tu es par terre."], ["hulotte", "Je note. Je vous suis, pour la science."]]},
	{"titre": "Colosse aux pieds de bûche", "arene": "chene", "mode": "nuit", "allies": ["motte", "hulotte"], "regle": {"vagues": 5, "difficulte": 0.6},
		"avant": [["hulotte", "Ils reviennent plus nombreux. Et plus gros."], ["motte", "Ceux-là, je les ai entendus grandir. En bas. Ils craquent en dormant."]],
		"apres": [["hulotte", "Regardez l'écorce. Même grain, mêmes nervures."], ["hulotte", "Ce ne sont pas des monstres. Ce sont des branches."], ["braise", "Les branches de quoi ?"]]},
	{"titre": "La dernière lampe", "arene": "marais", "mode": "floraison", "allies": ["hulotte", "glouk"], "adverses": ["luce", "aman", "luce"], "regle": {"objectif": 50, "duree": 180.0, "difficulte": 0.45},
		"avant": [["luce", "Éteignez-vous. S'il vous plaît."], ["braise", "Pardon ?"], ["luce", "Votre feu. Il attire ceux qui ont soif."], ["aman", "Laisse, petite. Les renards n'écoutent qu'une fois par terre."]],
		"apres": [["luce", "Vous avez arrosé un arbre dans le noir. Personne ne fait ça."], ["luce", "Je peux tenir la lampe, si vous voulez."]]},
	{"titre": "Onze ans de conversation", "arene": "marais", "mode": "floraison", "allies": ["luce", "motte"], "adverses": ["aman", "aman", "aman"], "regle": {"objectif": 50, "duree": 180.0, "source": 1.5, "difficulte": 0.5},
		"avant": [["aman", "Les racines m'ont dit un mot. Il leur a fallu onze ans."], ["hulotte", "Lequel ?"], ["aman", "Vous le saurez si vous restez debout. Je suis vieux, j'ai peu de distractions."]],
		"apres": [["aman", "Le mot, c'est « moi »."], ["braise", "Moi quoi ?"], ["aman", "« Moi aussi. » Il manque la fin. Elles sont lentes, je vous dis."]]},
	{"titre": "Les pas dans la neige", "arene": "givre", "mode": "floraison", "allies": ["luce", "mousse"], "adverses": ["hulotte", "motte", "braise"], "regle": {"objectif": 55, "duree": 180.0, "avance": [0, 3], "difficulte": 0.4},
		"avant": [["mousse", "Il neige en juillet."], ["pic", "Au moins je vais enfin dormir."], ["luce", "Ceux d'en face ont des têtes connues."], ["aman", "Le froid copie ce qu'il a perdu. Ne les écoutez pas."]],
		"apres": [["braise", "Celle-là avait mon foulard."], ["luce", "Elle avait surtout soif. Comme les autres."]]},
	{"titre": "Sous le névé", "arene": "givre", "mode": "floraison", "allies": ["aman", "pic"], "adverses": ["mousse", "luce", "glouk"], "regle": {"objectif": 55, "duree": 180.0, "source": 0.8, "difficulte": 0.5},
		"avant": [["motte", "C'est ici. Juste en dessous. Je l'entends respirer."], ["hulotte", "Une chose de cette taille ne respire pas, elle déménage."], ["aman", "Il nous faut un arbre fort avant qu'elle sorte."]],
		"apres": [["aman", "La phrase est complète."], ["aman", "« Moi aussi, j'étais un arbre. »"]]},
	{"titre": "Celui qui a bu la forêt", "arene": "chene", "mode": "nuit", "allies": ["mousse", "luce"], "regle": {"vagues": 5, "boss": true, "difficulte": 1.0},
		"avant": [["mousse", "Le sol se lève."], ["pic", "Le sol a une couronne."], ["hulotte", "Le premier arbre du monde. On l'a planté, on l'a admiré, et on est partis."], ["luce", "Combien de temps ?"], ["hulotte", "Assez pour qu'il apprenne à marcher."]],
		"apres": [["braise", "Il recule. On a gagné ?"], ["luce", "Non. Il a mal. Ce n'est pas pareil."], ["mousse", "On s'y prend à l'envers depuis le début."]]},
	{"titre": "À boire", "arene": "chene", "mode": "final", "allies": ["mousse", "luce"], "regle": {"objectif": 60, "duree": 270.0, "source": 0.7, "difficulte": 0.9},
		"avant": [["braise", "On ne le frappe plus. On lui donne tout."], ["pic", "Tout ? On s'est battus un an pour cette sève."], ["braise", "Et on n'a jamais demandé pour qui elle coulait."], ["mousse", "Ramasse. Approche. Verse. Et surtout, ne reste pas dessous."]],
		"apres": [["", "Il a bu longtemps. Puis il a cessé de craquer."], ["", "Au matin, il y avait des feuilles. Petites, un peu de travers."], ["pic", "Bon. Le printemps."], ["pic", "Je vais me coucher."], ["braise", "Et demain ?"], ["mousse", "Demain on l'arrose."]]}]

static func couleur(id: String) -> Color:
	if HEROS.has(id): return Color(HEROS[id].couleur)
	return Color("ff9a3c")

static func nom(id: String) -> String:
	if HEROS.has(id): return HEROS[id].nom
	if SECS.has(id): return SECS[id].nom
	return ""
