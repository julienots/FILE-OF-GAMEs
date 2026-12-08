extends RefCounted
## Tous les textes de « Ce qui demeure » (français). Les gabarits utilisent {cle}.

const TITLE := "CE QUI DEMEURE"
const SUBTITLE := "Un monde qui continue sans toi"

## Lore du projet (écran de chargement et « À propos »).
const LORE := [
	"Une goutte d'Essence est tombée de la mèche. Elle cherche une terre où germer.",
	"Tu ne gouvernes pas ce monde. Tu le plantes, puis tu le regardes grandir.",
	"Chaque année laisse un cerne dans le bois du monde. Cent cernes, et il ne t'appartient plus.",
	"Quatre agents veillent quand tu dors : le Scribe, la Maçonne, le Conteur et le Ravaudeur.",
	"Le Ravaudeur recoud ce qui se déchire, même dans la mémoire du téléphone.",
	"Une bouture partie d'un autre téléphone peut accoster sur tes rivages.",
	"Les peuples se souviennent de leur Fondateur tant qu'il agit. Ensuite, ils inventent.",
]

const MONTHS := ["Givre", "Brume", "Semailles", "Bourgeons", "Fleurs", "Fenaison",
	"Moisson", "Fruits", "Vendange", "Feuilles", "Veillées", "Neige"]

## Rythmes : secondes réelles par mois du monde.
const RHYTHMS := [
	["vif", "Vif", 900.0, "Un mois toutes les 15 minutes. Le siècle dure environ 12 jours."],
	["paisible", "Paisible", 7200.0, "Un mois toutes les 2 heures. Le siècle dure environ 100 jours."],
	["seculaire", "Séculaire", 2629746.0, "Le temps réel. Le monde vivra cent vraies années."],
]

## Biomes : nom, rendement (nourriture par case).
const BIOMES := [
	["Abysses", 0.0], ["Mer", 0.0], ["Grève", 1.0], ["Prairie", 3.0], ["Forêt", 2.0],
	["Marais", 1.2], ["Collines", 1.6], ["Montagne", 0.4], ["Neiges", 0.1], ["Steppe", 1.1],
]

## Savoirs, dans l'ordre où un peuple les découvre.
const TECHS := [
	["feu", "le feu gardé"], ["poterie", "la poterie"], ["semailles", "les semailles"],
	["tissage", "le tissage"], ["peche", "la pêche au large"], ["roue", "la roue"],
	["ecriture", "l'écriture"], ["bronze", "le bronze"], ["navigation", "la navigation"],
	["moulin", "le moulin"], ["astronomie", "l'astronomie"], ["imprimerie", "l'imprimerie"],
	["horlogerie", "l'horlogerie"], ["vapeur", "la vapeur"], ["telegraphe", "le télégraphe"],
]

const VALUES := {
	"partage": ["Partage", "On s'entraide, on commerce, on pardonne vite."],
	"memoire": ["Mémoire", "On écrit, on garde les noms, on se souvient du Fondateur."],
	"audace": ["Audace", "On part, on invente, on risque."],
	"paix": ["Paix", "On négocie avant de prendre les armes."],
}

## Œuvres de la Maçonne : [clé, nom, savoir requis ("" = aucun), condition].
const WORKS := [
	["halle", "la Halle", "", ""],
	["pont", "le Pont", "roue", "river"],
	["phare", "le Phare", "navigation", "coast"],
	["bibliotheque", "la Bibliothèque", "ecriture", ""],
	["tour", "la Tour de guet", "bronze", "war"],
	["jardin", "les Jardins", "semailles", ""],
	["moulin", "le Grand Moulin", "moulin", "river"],
	["observatoire", "l'Observatoire", "astronomie", ""],
	["atelier", "l'Atelier d'imprimerie", "imprimerie", ""],
	["horloge", "l'Horloge publique", "horlogerie", ""],
]

const FEAST_NOUNS := ["Lanternes", "Premières Pluies", "Cernes", "Filets", "Graines", "Brumes",
	"Ponts", "Fours", "Cendres", "Hirondelles", "Longues Nuits", "Racines"]

const AGENTS := {
	"scribe": ["Le Scribe", "Tient la chronique. Chaque année, il choisit ce qui mérite de devenir légende."],
	"maconne": ["La Maçonne", "Bâtit des œuvres dans les villes prospères, selon ce que leur peuple sait faire."],
	"conteur": ["Le Conteur", "Invente fêtes, mythes et proverbes. Il raconte le Fondateur, ou son oubli."],
	"cartographe": ["Le Cartographe", "Donne des noms aux montagnes, aux forêts et aux mers que les peuples découvrent."],
	"ravaudeur": ["Le Ravaudeur", "Recoud le monde : il vérifie chaque année que rien n'est déchiré, et répare la sauvegarde si elle s'abîme."],
}

const ACTIONS := [
	["benir", "Bénir une terre", 1, "Les champs autour du point touché donnent moitié plus pendant dix ans."],
	["songe", "Envoyer un songe", 1, "Le peuple de la ville choisie découvre aussitôt son prochain savoir."],
	["loi", "Graver une valeur", 1, "Tous les peuples penchent un peu vers la valeur choisie."],
	["pierre", "Dresser une pierre", 2, "Une pierre de fondation : les villes voisines s'apaisent et se souviennent de toi."],
	["apaiser", "Apaiser une guerre", 1, "La guerre la plus ancienne cesse aussitôt."],
]

const DISASTERS := {
	"crue": "La rivière est sortie de son lit à {ville}. {pertes} habitants ont péri.",
	"incendie": "Un incendie a dévoré un quartier de {ville}. {pertes} morts.",
	"hiver": "Un hiver sans fin a frappé {ville}. {pertes} habitants ne l'ont pas vu finir.",
	"epidemie": "Une fièvre a couru les rues de {ville}. {pertes} morts.",
	"seisme": "La terre a tremblé sous {ville}. {pertes} habitants ensevelis.",
}

const FOUNDER_MYTHS_HIGH := [
	"Les {peuple} disent que le Fondateur marche encore entre les champs, la nuit des {fete}.",
	"À {ville}, on laisse une place vide à table pour le Fondateur.",
	"Les enfants des {peuple} apprennent que le monde est une goutte tombée d'une flamme qui se souvient.",
]
const FOUNDER_MYTHS_LOW := [
	"Les {peuple} ne prononcent plus le nom du Fondateur. Certains doutent qu'il ait existé.",
	"À {ville}, un sage enseigne que le monde s'est planté tout seul.",
	"On raconte chez les {peuple} que le Fondateur est parti, et que c'est bien ainsi.",
]
const PROVERBS := [
	"« Un pont vaut dix murs », disent les {peuple}.",
	"« Ce qui est écrit ne meurt qu'une fois », disent les {peuple}.",
	"« La mer prend, la mer rend », disent les {peuple}.",
	"« Qui plante pour soi plante pour personne », disent les {peuple}.",
	"« Le premier cerne est le plus fin », disent les {peuple}.",
]

static func fmt(t: String, d: Dictionary) -> String:
	return t.format(d)

static func date(month: int) -> String:
	var y := month / 12 + 1
	return "An %d · %s" % [y, MONTHS[month % 12]]

static func tech_name(key: String) -> String:
	for t in TECHS:
		if t[0] == key:
			return t[1]
	return key
