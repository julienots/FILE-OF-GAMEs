class_name Saison
## Tout ce qui se gagne : cosses surprises, passe, boutique, cadeaux, succès, titres. Rien ne se paie en argent.

const COSSES := [
	{"nom": "Cosse", "graines": 120, "ambre": 0, "points": 1, "couleur": "6ecb3c", "tirages": 1, "grain": [25, 60], "txt": "Des graines et une surprise."},
	{"nom": "Grosse cosse", "graines": 380, "ambre": 30, "points": 3, "couleur": "4fb0ff", "tirages": 2, "grain": [80, 160], "txt": "Des graines et deux surprises."},
	{"nom": "Cosse royale", "graines": 0, "ambre": 100, "points": 10, "couleur": "ffb21f", "tirages": 3, "grain": [200, 350], "txt": "Des graines et trois belles surprises."}]
## Chances de chaque surprise, en pour cent. Le reste donne de l'ambre. L'écran des chances lit ce tableau.
const CHANCES := [
	{"mythique": 0.0, "legendaire": 0.5, "epique": 2.0, "rare": 6.0, "habillage": 12.0, "emote": 12.0},
	{"mythique": 0.2, "legendaire": 1.0, "epique": 4.0, "rare": 9.0, "habillage": 18.0, "emote": 14.0},
	{"mythique": 1.0, "legendaire": 3.0, "epique": 10.0, "rare": 14.0, "habillage": 25.0, "emote": 12.0}]
const AMBRE_TIRAGE := [[3, 8], [6, 14], [12, 25]]
const VERS_COSSE := 6 ## une victoire vaut 2, une partie 1
const GARANTIE := 100 ## points de cosse avant un légendaire assuré
const GARANTIE_M := 200 ## et avant un mythique

const EMOTES := {
	"pouce": "Bien joué", "rire": "Hahaha", "colere": "Grrr", "coeur": "Merci", "pleure": "Ouin", "aide": "À l'aide",
	"feu": "Ça chauffe", "surpris": "Oh !", "dodo": "Trop lent", "question": "Hein ?", "chut": "Chut", "danse": "Danse"}
const EMOTES_BASE := ["pouce", "rire", "colere", "coeur", "aide", "danse"]
const BULLES := 6

const CADEAUX := [["graines", 80], ["cosse", 0], ["ambre", 10], ["graines", 160], ["cosse", 1], ["ambre", 25], ["cosse", 2]]

const NOMS := ["Le Grand Froid", "Les Premiers Bourgeons", "Le Dégel", "Les Pluies d'or", "La Montée de sève", "Les Longues Soirées", "Le Plein Soleil", "Les Orages d'août", "La Récolte", "Les Feuilles rousses", "Les Brumes", "La Nuit la plus longue"]
const VEDETTES := ["sylve", "orage", "brasero", "selene"]
const NEUVES := ["kabuto", "argus", "rocaille", "sylve", "orage", "brasero", "selene"] ## à partir de janvier 2027
const TOURNANT := 2027 * 12
const PALIERS := 30
const COUT_PALIER := 60
const PRIX_OR := 150 ## en ambre

const TITRES := {
	"graine": "Graine de champion", "jardinier": "Jardinier", "terreur": "Terreur des sous-bois", "buteur": "Pied agile", "roi": "Tête couronnée", "bave": "Ami des escargots", "lune": "Gardien de la lune",
	"brume": "Dernier debout", "veilleur": "Veilleur de nuit", "bavard": "Moulin à paroles", "collection": "Collectionneur", "conteur": "Celui qui a versé", "or": "Écorce d'or", "gourmand": "Gourmand", "vieux": "Vieille branche"}

## compteur, texte, trois seuils, titre offert au dernier
const SUCCES := [
	{"id": "parties", "txt": "Joue %d parties", "n": [10, 60, 250], "titre": "vieux", "ico": "jouer"},
	{"id": "victoires", "txt": "Gagne %d parties", "n": [5, 40, 150], "titre": "graine", "ico": "trophee"},
	{"id": "depot", "txt": "Verse %d gouttes", "n": [100, 800, 3000], "titre": "jardinier", "ico": "goutte"},
	{"id": "ko", "txt": "Mets %d adversaires KO", "n": [50, 400, 1500], "titre": "terreur", "ico": "crane"},
	{"id": "but", "txt": "Marque %d buts à la Noix d'or", "n": [3, 20, 80], "titre": "buteur", "ico": "noix"},
	{"id": "couronne", "txt": "Prends %d couronnes", "n": [30, 250, 1000], "titre": "roi", "ico": "couronne"},
	{"id": "v_escargot", "txt": "Gagne %d fois avec l'escargot", "n": [2, 12, 50], "titre": "bave", "ico": "escargot"},
	{"id": "v_cercle", "txt": "Gagne %d fois le Cercle de lune", "n": [2, 12, 50], "titre": "lune", "ico": "cercle"},
	{"id": "v_brume", "txt": "Finis dernier debout %d fois", "n": [1, 8, 30], "titre": "brume", "ico": "brume"},
	{"id": "nuit", "txt": "Atteins la vague %d en Nuit blanche", "n": [5, 10, 15], "titre": "veilleur", "ico": "lune"},
	{"id": "fruit", "txt": "Mange %d fruits", "n": [20, 150, 600], "titre": "gourmand", "ico": "force"},
	{"id": "emote", "txt": "Envoie %d bulles", "n": [20, 120, 500], "titre": "bavard", "ico": "bulle"},
	{"id": "heros", "txt": "Réunis %d héros", "n": [6, 14, 29], "titre": "collection", "ico": "heros"},
	{"id": "cosses", "txt": "Ouvre %d cosses surprises", "n": [5, 40, 150], "titre": "or", "ico": "cosse"},
	{"id": "chapitre", "txt": "Termine %d chapitres", "n": [3, 8, 12], "titre": "conteur", "ico": "livre"}]
const GAIN_SUCCES := [10, 25, 60] ## ambre

static func numero() -> int:
	var d := Time.get_date_dict_from_system()
	return int(d.year) * 12 + int(d.month) - 1
static func nom(n: int) -> String: return NOMS[n % 12]
static func vedette(n: int) -> String: return VEDETTES[n % 4] if n < TOURNANT else NEUVES[(n - TOURNANT) % NEUVES.size()]
static func jours_restants() -> int:
	var d := Time.get_date_dict_from_system()
	var fin := {"year": d.year + (1 if d.month == 12 else 0), "month": d.month % 12 + 1, "day": 1, "hour": 0, "minute": 0, "second": 0}
	return maxi(1, ceili((Time.get_unix_time_from_datetime_dict(fin) - Time.get_unix_time_from_datetime_dict(Time.get_datetime_dict_from_system())) / 86400.0))
static func jour() -> int:
	var d := Time.get_date_dict_from_system()
	return int(Time.get_unix_time_from_datetime_dict({"year": d.year, "month": d.month, "day": d.day, "hour": 0, "minute": 0, "second": 0}) / 86400)

## Récompense d'un palier (0..29). or : voie d'or. Vide si rien.
static func palier(n: int, i: int, or_: bool) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash([n, i, or_])
	if or_:
		if i == PALIERS - 1: return ["heros", vedette(n)]
		if i == 14: return ["habillage", "%s:%d" % [["braise", "pic", "mousse"][n % 3], 2]]
		if i == 21: return ["emote", ["surpris", "feu", "chut", "dodo"][n % 4]]
		match i % 5:
			0: return ["cosse", 0]
			1: return ["graines", 120 + 10 * (i / 5) * 2]
			2: return ["ambre", 12]
			3: return ["cosse", 1]
		return ["cosse", 2] if i in [9, 19] else ["ambre", 20]
	if i == PALIERS - 1: return ["cosse", 2]
	if i == 11: return ["emote", ["question", "dodo", "surpris", "feu"][n % 4]]
	match i % 4:
		0: return ["graines", 60 + 10 * (i / 4)]
		1: return ["cosse", 0]
		2: return ["ambre", 6]
	return ["graines", 100] if r.randf() < 0.5 else (["cosse", 1] if i > 14 else ["cosse", 0])

## Offres du jour : [genre, valeur, monnaie, prix]
## Une offre lisible, ou vide si la sauvegarde est abîmée.
static func offre(o) -> Array:
	if typeof(o) != TYPE_ARRAY or o.size() != 4 or not o[2] in ["graines", "ambre"] or not typeof(o[3]) in [TYPE_INT, TYPE_FLOAT] or o[3] <= 0: return []
	match o[0]:
		"heros": if not Donnees.HEROS.has(o[1]): return []
		"emote": if not EMOTES.has(o[1]): return []
		"habillage":
			var a := str(o[1]).split(":")
			if a.size() != 2 or not Donnees.HEROS.has(a[0]) or not a[1] in ["1", "2"]: return []
		"cosse", "ambre", "graines":
			if not typeof(o[1]) in [TYPE_INT, TYPE_FLOAT] or o[1] < 0 or (o[0] == "cosse" and o[1] > 2): return []
			return [o[0], int(o[1]), o[2], int(o[3])]
		_: return []
	return [o[0], o[1], o[2], int(o[3])]

static func boutique(j: int) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(j) + 11
	var l: Array = []
	var h: Array = []
	for id: String in Sauve.p.heros:
		for k in [1, 2]:
			if not Sauve.p.habillages[id].has(k): h.append("%s:%d" % [id, k])
	h.sort()
	if h.size():
		var v: String = h[r.randi() % h.size()]
		l.append(["habillage", v, "graines", int(Donnees.PRIX_HABILLAGE[int(v.split(":")[1])] * 0.7)])
	else: l.append(["cosse", 1, "graines", 300])
	var m: Array = Donnees.ORDRE.filter(func(x): return not Sauve.possede(x))
	if m.size():
		var v: String = m[r.randi() % m.size()]
		l.append(["heros", v, "ambre", int(Donnees.RARETES[Donnees.HEROS[v].rarete].prix * 0.8)])
	else: l.append(["cosse", 2, "ambre", 80])
	var e: Array = EMOTES.keys().filter(func(x): return not Sauve.p.emotes.has(x))
	if e.size() and r.randf() < 0.6: l.append(["emote", e[r.randi() % e.size()], "ambre", 20])
	else: l.append(["ambre", 15, "graines", 220])
	l.append(["cosse", 1, "graines", 300] if r.randf() < 0.5 else ["graines", 300, "ambre", 20])
	return l
