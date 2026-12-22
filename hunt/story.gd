extends RefCounted
## Campagne de la chasse (Claude Inter, demande de Julien du 2026-12-07 : « je veux avoir un but, une histoire »).
## Six chapitres qui suivent le lore (hunt/lore.gd) : la créature se réveille affamée, apprend le goût de l'homme,
## découvre ce qui s'est passé en 1887, porte la terreur jusqu'à la ville de l'évêché, brise l'Ordre qui la
## traque, puis rejoint la fosse du Grand Noyé pour prendre sa place. Après la fin, la chasse reste libre.

const WORLD = preload("res://world.gd")
const PIT_RADIUS := 9.0
const CHAPTERS := [
	["I · La faim", "Tu t'éveilles affamée. Chasse une bête et dévore-la : Attaquer pour tuer, Attaquer encore sur la carcasse. Les cerfs paissent dans les prairies du nord."],
	["II · Le goût de l'homme", "La viande des bêtes ne suffit plus. Tue un habitant de Val-des-Cendres et dévore-le."],
	["III · Le registre", "Qui t'a faite ? Retrouve quatre pages qui racontent 1887 (%d / 4)."],
	["IV · Saint-Gral", "Suis la grand-route vers l'est jusqu'à la ville de l'évêché et tue trois de ses habitants (%d / 3)."],
	["V · L'Ordre", "L'évêque a lâché ses chasseurs. Tue les trois chasseurs de l'Ordre (%d / 3)."],
	["VI · Le Grand Noyé", "Lis les dix pages (%d / 10), puis rejoins de nuit la fosse du Noyé, au sud-ouest."],
	["VII · Les échos", "Le géant s'est couché, mais ton nom est toujours gratté. Aux confins du Val, ceux que tu as sauvés ont laissé une trace. Trouve les huit échos (%d / 8) : la carte montre les lieux."],
	["VIII · Le passeur", "Tu sais tout. Rentre chez toi, au bord de la Vive, à l'ouest. Assieds-toi à ta table, de nuit."],
]
## Objectif court affiché en jeu (le texte complet est dans le journal).
const SHORT := ["Dévore une bête (cerfs : prairies au nord)", "Tue et dévore un habitant du bourg",
	"Retrouve 4 pages (%d / 4)", "Saint-Gral, à l'est : tue 3 citadins (%d / 3)", "Tue les 3 chasseurs de l'Ordre (%d / 3)",
	"Lis les 10 pages (%d / 10), puis la fosse, de nuit", "Trouve les 8 échos aux confins (%d / 8)", "Rentre à la Maison du Passeur, de nuit"]
const DONE := ["Épilogue · Le Val est à toi", "Chasse comme tu l'entends. La forêt, le bourg et la ville t'appartiennent."]
const ENDING_TITLE := "Le Noyé se couche"
const ENDING := "Au fond de la fosse, le géant s'agenouille et ferme son œil vert. L'eau noire monte, puis se retire : il n'y a plus que toi. Les cloches de Saint-Gral sonnent jusqu'à l'aube. Personne, ni l'Ordre ni l'évêque, ne reviendra dans le Val. Tu es ce qui vit dans les bois, désormais."

const LAST_TITLE := "Élie Vasseur, passeur"
const LAST := "Tu t'assois sur la cinquième chaise. Quatre ombres se lèvent, posent chacune deux sous sur la table, et sortent sans se retourner.\n\nDans le registre de Sainte-Cendre, l'encre remonte sous les coups de couteau : Élie Vasseur, passeur. Tu relis ton nom jusqu'à ce qu'il soit à toi.\n\nLa barque est là. Tu peux traverser. Ou rester : la forêt a pris ta forme, et ceux qui t'ont effacé ne dorment toujours pas."

var hunt: Node
var chapter := 0
var eaten_beasts := 0
var eaten_men := 0
var finished := false

func progress() -> int:
	match chapter:
		2:
			return hunt.lore.found.size()
		3:
			return _town_dead()
		4:
			return 3 - hunt.hunters.alive()
		5:
			return hunt.lore.found.size()
		6:
			return hunt.lore.echoes.size()
	return 0

func _town_dead() -> int:
	return hunt.town.list.size() - hunt.town.alive()

func title() -> String:
	return DONE[0] if chapter >= CHAPTERS.size() else CHAPTERS[chapter][0]

func goal() -> String:
	if chapter >= CHAPTERS.size():
		return DONE[1]
	var text: String = CHAPTERS[chapter][1]
	return text % progress() if text.contains("%d") else text

func line() -> String:
	if chapter >= CHAPTERS.size():
		return DONE[0]
	var short: String = SHORT[chapter]
	return "%s · %s" % [title(), short % progress() if short.contains("%d") else short]

func complete() -> bool:
	match chapter:
		0:
			return eaten_beasts >= 1
		1:
			return eaten_men >= 1
		2:
			return hunt.lore.found.size() >= 4
		3:
			return _town_dead() >= 3
		4:
			return hunt.hunters.alive() == 0
		5:
			var pit: Vector3 = WORLD.ZONES["Fosse du Noyé"][0]
			var p: Vector3 = hunt.player.global_position
			return hunt.lore.found.size() >= hunt.lore.PAGES.size() and hunt.village.phase() == "night" and Vector2(p.x - pit.x, p.z - pit.z).length() < PIT_RADIUS
		6:
			return hunt.lore.echoes.size() >= hunt.lore.ECHOES.size()
		7:
			var home: Vector3 = WORLD.ZONES["Maison du Passeur"][0]
			var q: Vector3 = hunt.player.global_position
			return hunt.village.phase() == "night" and Vector2(q.x - home.x, q.z - home.z).length() < 2.6
	return false

func update() -> bool:
	## Fait avancer la campagne ; renvoie vrai si un chapitre vient de s'achever.
	var moved := false
	while chapter < CHAPTERS.size() and complete():
		chapter += 1
		moved = true
		if chapter == 6:
			finished = true
			hunt.ui.ending(ENDING_TITLE, ENDING)
		elif chapter < CHAPTERS.size():
			hunt.ui.note("Chapitre achevé. %s : %s" % [title(), goal()])
		else:
			hunt.ui.ending(LAST_TITLE, LAST)
	return moved

func journal() -> String:
	var out := "\n\nHistoire · %s\n%s" % [title(), goal()]
	for i in mini(chapter, CHAPTERS.size()):
		out += "\n✓ " + CHAPTERS[i][0]
	return out

func serialize() -> Array:
	return [chapter, eaten_beasts, eaten_men, 1 if finished else 0]

func restore(data) -> void:
	if not data is Array or data.size() != 4:
		return
	for x in data:
		if not (x is int or x is float):
			return
	chapter = clampi(int(data[0]), 0, CHAPTERS.size())
	eaten_beasts = clampi(int(data[1]), 0, 100000)
	eaten_men = clampi(int(data[2]), 0, 100000)
	finished = int(data[3]) == 1
