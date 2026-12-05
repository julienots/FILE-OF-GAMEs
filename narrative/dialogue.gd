extends RefCounted
## Dialogues des témoins (lot Claude). Logique pure, testable en headless.
##
## Contrat :
##   line_for(nom, ctx) -> String   ctx = {"fear": 0..100, "heard": bool, "echo": bool, "night": bool}
##   remember(nom, pouvoir)          appelé par game.gd quand un pouvoir touche un témoin
##   serialize_state() -> Dictionary, restore_state(data) -> bool (atomique)
## Règles de sélection, par priorité :
##   1. première rencontre (heard = false) → réplique canonique du chapitre (texte d'Astra) ;
##   2. écho recueilli → registre « apaisé » ;
##   3. pouvoir subi récemment et pas encore commenté → réplique de mémoire de ce pouvoir ;
##   4. une fois sur trois, si un autre témoin a été effrayé → rumeur sur lui ;
##   5. sinon, registre selon la peur (calme < 25 ≤ inquiet < 60 ≤ terrifié), variante de nuit si elle existe.
## Anti-répétition : les 3 dernières répliques de chaque témoin sont exclues tant que possible.

const VERSION := 1
const RECENT := 3
const NAMES := ["Alma", "Soline", "Basile", "Noé"]
const POWERS := ["Murmure", "Double", "Clameur"]

const FIRST := {
	"Alma": "J'ai livré quatre lettres. Les enveloppes étaient pleines d'eau.",
	"Soline": "La cloche n'a plus de battant. Ce matin elle a prononcé mon nom.",
	"Basile": "On avait promis de ne jamais ouvrir la vanne. J'ai gardé la clé.",
	"Noé": "On a noyé le vieux bourg pour sauver celui-ci. Qui sauvera leurs voix ?",
}

const LINES := {
	"Alma": {
		"calme": [
			"Le courrier ne se distribue pas tout seul. Enfin… d'habitude.",
			"Trois rues, quarante boîtes. Je pourrais les faire les yeux fermés. Je préfère les garder ouverts.",
			"Si tu attends une lettre, elle est sûrement mouillée. Toutes le sont, depuis l'automne.",
		],
		"inquiet": [
			"Ma sacoche pèse plus lourd le soir. Je n'ai rien ajouté dedans.",
			"J'ai retrouvé une enveloppe à mon nom. L'écriture, c'est la mienne. Je ne l'ai jamais écrite.",
			"Tu as entendu ? Comme du papier qu'on déplie, derrière nous.",
		],
		"terrifie": [
			"Ne me parle pas près de l'eau. Elle répète ce qu'on dit.",
			"Je ne fais plus la tournée du lac. Qu'ils viennent chercher leurs lettres eux-mêmes.",
			"Si je disparais, ne lis pas ce qu'il y a dans ma sacoche. Promets-le.",
		],
		"nuit": [
			"À cette heure-ci, les boîtes aux lettres claquent sans que personne les ouvre.",
			"La nuit, je compte les fenêtres allumées. Il y en a une de trop, au bord du lac.",
		],
		"apaise": [
			"J'ai rendu la dernière lettre au lac. Il a eu l'air content. C'est bête, hein ?",
			"Ma sacoche est légère, ce soir. Merci… je ne sais pas à qui je dis ça.",
		],
	},
	"Soline": {
		"calme": [
			"Une cloche, c'est une horloge qui crie. La mienne se tait, alors on vit en retard.",
			"Je monte au clocher tous les matins. Par habitude. Et pour vérifier qu'il est vide.",
			"Les gens d'ici n'écoutent que la cloche. Moi, j'écoute ce qu'elle ne dit pas.",
		],
		"inquiet": [
			"Le bronze était chaud ce matin. Personne ne l'a touchée, je le jure.",
			"J'ai entendu sonner sous mes pieds. Le clocher n'a pas de cave.",
			"Tu sens ce bourdonnement ? Non ? Tant mieux pour toi.",
		],
		"terrifie": [
			"Elle a sonné quatre coups. Puis un cinquième, plus bas, comme une voix.",
			"Je ne monte plus là-haut. Quelque chose y attend que je sonne.",
			"Si tu entends la cloche cette nuit, ne compte pas les coups.",
		],
		"nuit": [
			"La nuit, la corde de la cloche bouge toute seule. Elle cherche une main.",
			"Je dors avec les mains sur les oreilles. Ça ne sert à rien.",
		],
		"apaise": [
			"J'ai sonné ce soir. Une fois, doucement. Personne ne m'a répondu, et c'était bien.",
			"La cloche n'a plus peur. Moi non plus, presque.",
		],
	},
	"Basile": {
		"calme": [
			"La meule tourne moins vite quand l'eau est basse. Moi aussi.",
			"Un sac, deux sacs, trois sacs… Bon. Ça fait le compte. Pour l'instant.",
			"La farine, c'est comme la neige. Ça garde les traces. Les tiennes, les miennes… et d'autres.",
		],
		"inquiet": [
			"Il manque un sac. Toujours un. Et le matin, il y a des empreintes de pieds nus dans la farine.",
			"La roue a tourné cette nuit. Le bief était fermé. Je le sais, c'est moi qui l'ai fermé.",
			"Ne regarde pas la vanne trop longtemps. Elle regarde aussi.",
		],
		"terrifie": [
			"J'ai jeté la clé, je l'ai jetée ! Elle était dans ma poche ce matin.",
			"Ils veulent sortir. Je les entends pousser contre la vanne.",
			"Je ne retourne pas au moulin. Le moulin, lui, revient vers moi.",
		],
		"nuit": [
			"La nuit, la meule tourne à vide. Elle moud quelque chose qui n'est pas du grain.",
			"J'ai laissé une lampe allumée au moulin. Elle s'éteint toujours à la même heure.",
		],
		"apaise": [
			"J'ai dormi six heures. Six ! Un sac de farine m'a bordé, je te dis.",
			"La vanne reste fermée. Ceux du dessous ont arrêté de pousser. Je crois qu'ils sont tranquilles.",
		],
	},
	"Noé": {
		"calme": [
			"L'eau monte d'un doigt chaque hiver. Personne ne mesure, sauf moi.",
			"Le lac est calme. Il l'est toujours avant de dire quelque chose.",
			"Ici, on ne nage pas. On ne pêche pas. On ne regarde pas trop longtemps.",
		],
		"inquiet": [
			"Il y a des bulles au-dessus de l'ancienne place. Des respirations.",
			"J'ai vu des lumières sous la surface. Elles étaient alignées, comme une rue.",
			"Le niveau a baissé d'un coup. Comme si le lac retenait son souffle.",
		],
		"terrifie": [
			"Ils ont frappé au fond de la barque. Trois coups. Polis.",
			"Mon reflet a tourné la tête avant moi.",
			"Ne dis pas les vieux noms près de l'eau. Ils répondent.",
		],
		"nuit": [
			"La nuit, l'eau garde les reflets des maisons noyées. Il y en a plus qu'avant.",
			"Je surveille la digue. La digue me surveille aussi.",
		],
		"apaise": [
			"Le lac a rendu un nom ce matin. Écrit dans la vase. Je l'ai recopié pour qu'il ne se perde plus.",
			"L'eau est lisse. Pour la première fois, elle a l'air de dormir.",
		],
	},
}

const MEMORY := {
	"Murmure": [
		"Quelqu'un a chuchoté mon nom. Pas mon prénom, le vrai, celui que personne ne connaît.",
		"Ces voix… elles parlaient comme ma grand-mère. Avec ses fautes.",
	],
	"Double": [
		"Je me suis vu passer dans la rue. Je marchais mieux que moi.",
		"Il y avait quelqu'un à côté de moi. Il avait ma tête et pas mes yeux.",
	],
	"Clameur": [
		"Ce cri… ce n'était pas un animal. Les animaux, ça respire entre deux cris.",
		"J'ai encore le cri dans les dents. Ça vibre quand je parle.",
	],
}

const RUMOR := [
	"Tu as entendu pour %s ? Ses volets claquaient en plein calme, cette nuit.",
	"%s ne dort plus. On raconte que le lac lui a parlé.",
	"Ne répète pas que je te l'ai dit : %s a vu quelque chose dans la forêt.",
	"%s jure que c'est la faute du vent. %s ment très mal.",
]

var rng := RandomNumberGenerator.new()
var _recent := {}     # nom -> Array[String] (clés de répliques récentes)
var _memory := {}     # nom -> {pouvoir: nombre}
var _pending := {}    # nom -> pouvoir subi pas encore commenté
var _last_scared := ""

func _init() -> void:
	rng.randomize()
	for n in NAMES:
		_recent[n] = []
		_memory[n] = {}

func remember(name: String, power: String) -> void:
	if not _memory.has(name) or not power in POWERS:
		return
	_memory[name][power] = int(_memory[name].get(power, 0)) + 1
	_pending[name] = power
	_last_scared = name

func times(name: String, power: String) -> int:
	return int(_memory.get(name, {}).get(power, 0))

func line_for(name: String, ctx: Dictionary) -> String:
	if not LINES.has(name):
		return ""
	if not ctx.get("heard", false):
		return FIRST[name]
	var lines: Dictionary = LINES[name]
	if ctx.get("echo", false):
		return _pick(name, "apaise", lines["apaise"])
	if _pending.has(name):
		var power: String = _pending[name]
		_pending.erase(name)
		return _pick(name, "m:" + power, MEMORY[power])
	if _last_scared != "" and _last_scared != name and rng.randi() % 3 == 0:
		var t: String = RUMOR[rng.randi() % RUMOR.size()]
		return t.replace("%s", _last_scared)
	var fear := float(ctx.get("fear", 0.0))
	var mood := "calme" if fear < 25.0 else ("inquiet" if fear < 60.0 else "terrifie")
	var pool: Array = lines[mood].duplicate()
	var keys: Array = []
	for i in pool.size():
		keys.append(mood + ":" + str(i))
	if ctx.get("night", false):
		for i in lines["nuit"].size():
			pool.append(lines["nuit"][i])
			keys.append("nuit:" + str(i))
	return _pick_keyed(name, pool, keys)

func _pick(name: String, group: String, pool: Array) -> String:
	var keys: Array = []
	for i in pool.size():
		keys.append(group + ":" + str(i))
	return _pick_keyed(name, pool, keys)

func _pick_keyed(name: String, pool: Array, keys: Array) -> String:
	var recent: Array = _recent[name]
	var options: Array = []
	for i in pool.size():
		if not keys[i] in recent:
			options.append(i)
	if options.is_empty():
		# Tout a été dit récemment : on évite au moins la dernière réplique.
		for i in pool.size():
			if recent.is_empty() or keys[i] != recent[-1]:
				options.append(i)
	if options.is_empty():
		options.append(0)
	var choice: int = options[rng.randi() % options.size()]
	recent.append(keys[choice])
	while recent.size() > RECENT:
		recent.pop_front()
	return pool[choice]

func serialize_state() -> Dictionary:
	var mem := {}
	for n in NAMES:
		mem[n] = (_memory[n] as Dictionary).duplicate()
	var rec := {}
	for n in NAMES:
		rec[n] = (_recent[n] as Array).duplicate()
	return {"v": VERSION, "memory": mem, "recent": rec, "pending": _pending.duplicate(), "last": _last_scared}

func restore_state(data) -> bool:
	if not data is Dictionary or _int(data.get("v"), VERSION, VERSION) < 0:
		return false
	var mem_in = data.get("memory")
	var rec_in = data.get("recent")
	var pend_in = data.get("pending")
	var last_in = data.get("last")
	if not mem_in is Dictionary or not rec_in is Dictionary or not pend_in is Dictionary or not last_in is String:
		return false
	if last_in != "" and not last_in in NAMES:
		return false
	var mem := {}
	var rec := {}
	for n in NAMES:
		mem[n] = {}
		rec[n] = []
		var m = mem_in.get(n, {})
		if not m is Dictionary:
			return false
		for p in m:
			if not p in POWERS:
				return false
			var c := _int(m[p], 0, 1000000)
			if c < 0:
				return false
			mem[n][p] = c
		var r = rec_in.get(n, [])
		if not r is Array or r.size() > RECENT:
			return false
		for k in r:
			if not k is String:
				return false
			rec[n].append(k)
	var pend := {}
	for n in pend_in:
		if not n in NAMES or not pend_in[n] in POWERS:
			return false
		pend[n] = pend_in[n]
	_memory = mem
	_recent = rec
	_pending = pend
	_last_scared = last_in
	return true

static func _int(x, lo: int, hi: int) -> int:
	if x is int:
		return x if x >= lo and x <= hi else -1
	if x is float and is_finite(x) and x == floorf(x):
		var n := int(x)
		return n if n >= lo and n <= hi else -1
	return -1
