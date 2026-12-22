class_name Donnees extends RefCounted
## Le bourg de Sombreval : maisons, habitants, ce qu'ils aiment, ce qu'ils deviennent.

## style : torchis (colombages), pierre, brique. toit : couche de texture. plan : largeur, profondeur, cloisons.
const MAISONS := [
	{"id": "boulanger", "nom": "La boulangerie", "x": -30.0, "cote": 1, "yaw": 5.0, "miroir": false, "l": 10.4, "p": 7.0, "style": "torchis", "toit": 4, "enduit": "b9a184", "papier": "6a5136", "metier": "fournil",
		"gens": [
			{"id": "honore", "nom": "Honoré Vasseur", "corps": "fermier", "metier": "boulanger", "aime": "horloge", "aime_nom": "l'horloge de son père", "reve": "pain",
				"brise": "Il ne pétrit plus. Il dit que la pâte respire quand il a le dos tourné."},
			{"id": "berthe", "nom": "Berthe Vasseur", "corps": "domestique", "metier": "boulangère", "aime": "vitrine", "aime_nom": "la vaisselle de son mariage", "reve": "noces",
				"brise": "Elle a quitté Honoré avant l'aube, une assiette fêlée sous le bras."}],
		"souvenir": "Honoré a coupé la première mèche avec son couteau à pain. Il pleurait. Je me souviens de sa main sur mon épaule : « Tu es sûr, petit ? »"},
	{"id": "forge", "nom": "La forge", "x": -12.5, "cote": 1, "yaw": -4.0, "miroir": true, "l": 10.0, "p": 6.8, "style": "pierre", "toit": 5, "enduit": "8d8577", "papier": "54504a", "metier": "forge",
		"gens": [
			{"id": "gaspard", "nom": "Gaspard Roux", "corps": "forgeron", "metier": "forgeron", "aime": "portrait", "aime_nom": "le portrait de sa femme", "reve": "braise",
				"brise": "Il a éteint la forge et muré la porte de la chambre. Il parle au mur."},
			{"id": "adele", "nom": "Adèle Roux", "corps": "fille", "metier": "sa fille", "aime": "malle", "aime_nom": "la malle de sa mère", "reve": "eau",
				"brise": "Elle a pris la route de la ville à pied, sans se retourner. Elle ne dort plus que dans les gares."}],
		"souvenir": "Gaspard a forgé l'anneau où l'on a noué les mèches. Il l'a fait large, « pour que tu puisses en sortir un jour »."},
	{"id": "fileuse", "nom": "La maison de la fileuse", "x": 6.5, "cote": 1, "yaw": 3.0, "miroir": false, "l": 9.8, "p": 6.8, "style": "torchis", "toit": 27, "enduit": "a8977c", "papier": "4b5548", "metier": "filage",
		"gens": [
			{"id": "odile", "nom": "Odile Carnac", "corps": "grandmere", "metier": "fileuse", "aime": "rouet", "aime_nom": "son rouet", "reve": "fil",
				"brise": "Elle file dans le vide, toute la journée, un fil qu'elle est la seule à voir."},
			{"id": "jeanne", "nom": "Jeanne Carnac", "corps": "paysanne", "metier": "sa petite-fille", "aime": "miroir", "aime_nom": "son miroir", "reve": "noces",
				"brise": "Elle a retourné tous les miroirs. Elle jure que son reflet cligne des yeux après elle."}],
		"souvenir": "C'est Odile qui a fait les nœuds. Sept tours chacun. Elle m'a chanté une berceuse pendant tout le temps, pour que je n'aie pas peur."},
	{"id": "notaire", "nom": "L'étude du notaire", "x": 25.5, "cote": 1, "yaw": -6.0, "miroir": true, "l": 11.0, "p": 7.4, "style": "brique", "toit": 5, "enduit": "8a4a38", "papier": "3f4f4b", "metier": "etude",
		"gens": [
			{"id": "armand", "nom": "Armand Delorme", "corps": "bourgeois", "metier": "notaire", "aime": "livres", "aime_nom": "ses registres", "reve": "encre",
				"brise": "Il a brûlé les actes de tout le canton. Plus personne ne sait à qui appartient quoi."},
			{"id": "hortense", "nom": "Hortense Delorme", "corps": "bourgeoise", "metier": "sa femme", "aime": "vase", "aime_nom": "le vase de Vienne", "reve": "noces",
				"brise": "Elle reçoit encore, chaque jeudi. Les chaises sont vides et elle leur sert le thé."}],
		"souvenir": "Armand a écrit le serment du bourg : « Nous garderons son nom, et nous veillerons sur lui. » Puis il a arraché la page."},
	{"id": "ferme", "nom": "La ferme Morin", "x": -21.5, "cote": -1, "yaw": 6.0, "miroir": true, "l": 10.8, "p": 7.2, "style": "pierre", "toit": 27, "enduit": "93866f", "papier": "6d5b40", "metier": "ferme",
		"gens": [
			{"id": "firmin", "nom": "Firmin Morin", "corps": "paysan", "metier": "fermier", "aime": "tonneau_vin", "aime_nom": "sa dernière barrique", "reve": "champ",
				"brise": "Il a laissé pourrir la récolte. Il dit que quelque chose marche dans les rangs, à sa vitesse."},
			{"id": "lucas", "nom": "Lucas Morin", "corps": "jeune", "metier": "son fils", "aime": "valise_a", "aime_nom": "la valise de son départ", "reve": "eau",
				"brise": "Il devait partir pour Paris. Il n'ose plus franchir la porte."}],
		"souvenir": "Firmin me devait trois hivers de bois. Il est venu quand même. Lucas tenait la lampe, elle tremblait tellement que j'ai ri."},
	{"id": "garde", "nom": "La maison du garde", "x": -2.5, "cote": -1, "yaw": -5.0, "miroir": false, "l": 10.0, "p": 6.8, "style": "torchis", "toit": 4, "enduit": "9aa08e", "papier": "5a4a3f", "metier": "chasse",
		"gens": [
			{"id": "baptiste", "nom": "Baptiste Lorne", "corps": "garde", "metier": "garde champêtre", "aime": "fusil", "aime_nom": "son fusil", "reve": "champ",
				"brise": "Il a rendu sa plaque. Il monte la garde devant son propre lit."},
			{"id": "solene", "nom": "Solène Lorne", "corps": "chasseuse", "metier": "chasseuse", "aime": "tete_taureau", "aime_nom": "son premier trophée", "reve": "braise",
				"brise": "Elle est entrée dans le bois sans lanterne. Elle a dit que là-bas, au moins, c'est elle qui choisit le noir."}],
		"souvenir": "Baptiste devait monter la garde devant ma porte, toutes les nuits. Il a tenu onze jours."},
	{"id": "presbytere", "nom": "Le presbytère", "x": 17.0, "cote": -1, "yaw": 4.0, "miroir": true, "l": 10.6, "p": 7.2, "style": "pierre", "toit": 5, "enduit": "a09a8c", "papier": "4a3a2d", "metier": "chapelle",
		"gens": [
			{"id": "anselme", "nom": "L'abbé Anselme", "corps": "anselme", "metier": "curé de Sombreval", "aime": "chandelier", "aime_nom": "le chandelier de l'autel", "reve": "encre", "abbe": true,
				"brise": "Il a posé sa lanterne sur le puits et ne l'a jamais reprise. La cloche ne sonne plus."},
			{"id": "rose", "nom": "Rose Aubin", "corps": "heritiere", "metier": "recueillie au presbytère", "aime": "boite", "aime_nom": "la pendule d'Élie", "reve": "rose", "rose": true,
				"brise": "Elle ne dort plus. Elle est la seule à ne pas crier quand tu approches."}],
		"souvenir": "Rose. Elle mourait de ne plus dormir. J'ai demandé qu'on me donne tous les cauchemars, les siens d'abord. C'était mon idée. C'était moi."},
]
const REPAIRE := {"id": "elie", "nom": "La maison d'Élie", "x": 34.5, "cote": -1, "yaw": -8.0, "miroir": false, "l": 9.8, "p": 6.8, "style": "torchis", "toit": 5, "enduit": "77705f", "papier": "4a4238", "metier": "vide", "gens": [], "souvenir": ""}

const REVES := {
	"pain": {"nom": "Le four sans fin", "ciel": "2a0f06", "brume": "5a230c", "sol": 18, "objets": ["table_longue", "tonneau_a", "caisse"]},
	"noces": {"nom": "Le bal des absents", "ciel": "140d1c", "brume": "4a3350", "sol": 12, "objets": ["chaise", "table_ronde", "lustre", "chaise_haute"]},
	"braise": {"nom": "La montagne de fer", "ciel": "1c0604", "brume": "551505", "sol": 29, "objets": ["poele", "tonneau_brise", "canon"]},
	"eau": {"nom": "La maison noyée", "ciel": "041014", "brume": "0d3a40", "sol": 31, "objets": ["lit_gothique", "armoire_gothique", "chaise"]},
	"fil": {"nom": "Le fil et les doigts", "ciel": "15120c", "brume": "4c4530", "sol": 15, "objets": ["rouet", "tabouret", "panier"]},
	"encre": {"nom": "La bibliothèque aveugle", "ciel": "06070c", "brume": "232a3c", "sol": 30, "objets": ["bibliotheque", "horloge", "buste"]},
	"champ": {"nom": "Le champ qui marche", "ciel": "120f05", "brume": "4d4215", "sol": 26, "objets": ["epouvantail", "tonneau_b", "echelle"]},
	"rose": {"nom": "La dernière nuit de Rose", "ciel": "0b0a14", "brume": "3a3450", "sol": 13, "objets": ["lit_gothique", "horloge", "miroir"]},
}

const AMELIORATIONS := [
	{"id": "courant", "nom": "Courant d'air", "texte": "Tu glisses bien plus vite, et sans bruit.", "prix": 60},
	{"id": "main", "nom": "Main froide", "texte": "Tu saisis les objets et les flammes de plus loin.", "prix": 70},
	{"id": "visage", "nom": "Le visage", "texte": "Ton Apparition frappe deux fois plus fort.", "prix": 110},
	{"id": "ampleur", "nom": "Ampleur", "texte": "Ton essence passe de 100 à 150.", "prix": 130},
	{"id": "voile", "nom": "Voile épais", "texte": "Le soleil et la lanterne de l'abbé te brûlent moitié moins.", "prix": 150},
	{"id": "faim", "nom": "Faim", "texte": "Chaque cri te rend de l'essence.", "prix": 160},
	{"id": "discorde", "nom": "Discorde", "texte": "Murmurer à quelqu'un près d'un proche les fait se déchirer.", "prix": 180},
	{"id": "poids", "nom": "Le poids", "texte": "Dans les rêves, tu vois les lueurs à travers tout et tu frappes plus loin.", "prix": 200},
	{"id": "fracas", "nom": "Fracas", "texte": "Nouveau pouvoir. Toute la pièce se jette contre les murs.", "prix": 240},
]

const PAROLES := {
	"doute": ["C'était quoi, ça ?", "Il y a quelqu'un ?", "Le vent… c'est le vent.", "Qui est là ?", "Encore ce bruit.", "Montre-toi."],
	"lumiere": ["La flamme s'est éteinte toute seule.", "Pas de courant d'air, pourtant.", "Je vais rallumer. Calme-toi.", "Il fait si froid, d'un coup."],
	"peur": ["Non. Non, non, non.", "Il y a quelque chose dans la pièce.", "Ne me touche pas !", "Seigneur, protégez-nous.", "Je l'ai vu. Je l'ai vu !", "Ses yeux… vous avez vu ses yeux ?"],
	"terreur": ["AU SECOURS !", "ELLE EST LÀ !", "LAISSE-MOI !", "SORTEZ ! SORTEZ TOUS !"],
	"casse": ["Qui a fait ça ?", "Ça ne tombe pas tout seul !", "Ma pauvre vaisselle…", "Ce n'est pas possible."],
	"aime": ["Pas ça ! Pas ça…", "C'était tout ce qui me restait.", "Pourquoi ? Pourquoi ça ?"],
	"murmure": ["Quelqu'un m'appelle ?", "Je connais cette voix.", "J'arrive… qui est-ce ?", "Élie ?"],
	"discorde": ["C'est toi qui as fait ça !", "Tu mens. Tu mens depuis toujours.", "Ne m'approche plus.", "Je sais ce que tu as dit de moi !"],
	"dispute": ["Tu deviens fou !", "Je n'ai rien dit !", "Écoute-toi parler !"],
	"reveil": ["Je n'arrivais plus à me réveiller…", "Il était dans mon rêve.", "Je ne veux plus dormir."],
	"abbe": ["Je te sens, démon.", "Par cette flamme, recule !", "Retourne d'où tu viens.", "Tu ne prendras personne ce soir."],
	"rose": ["Élie… c'est toi ?", "Je n'ai pas peur de toi.", "Tu as froid, n'est-ce pas ?"],
	"calme": ["Allons. Au lit.", "Ce n'était rien.", "Il faut dormir."],
	"jour": ["Mal dormi, encore.", "Le pain est cher, cette année.", "Vous avez entendu, cette nuit ?", "La Malnuit… des histoires d'enfants."],
}

static func toutes() -> Array:
	var l := MAISONS.duplicate()
	l.append(REPAIRE)
	return l

static func personne(id: String) -> Dictionary:
	for m in MAISONS:
		for g in m["gens"]:
			if g["id"] == id: return g
	return {}
