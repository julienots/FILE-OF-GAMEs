extends Node
## Réglages, sauvegardes, progression. Rien d'autre que des données et leur lecture.
const QUAL := ["Faible", "Moyenne", "Élevée", "Ultra", "Extrême"]
const DIFF := ["Récit", "Guerrier", "Ragnarök", "Dernier jour"]
const R0 := {"v": 1, "qualite": -1, "fps": 60, "dyn": true, "lumi": 1.0, "vol_g": 0.9, "vol_m": 0.55, "vol_s": 0.9, "vol_v": 1.0, "sens": 1.0, "inv_y": false, "visee": 0.6, "vib": 1.0, "st": true, "st_t": 1.0, "secousse": 1.0, "flash": 1.0, "btn": 1.0, "opac": 0.6, "pos": {}, "combos": ["onde", "eclair", "projection", "tornade"], "verrou": true, "contraste": false, "fpsv": false, "ralenti": true}
const S0 := {"v": 1, "chap": 1, "etape": "reveil", "carte": "monde", "forme": 1, "formes": 1, "vie": 100.0, "xp": 0, "niv": 1, "points": 0, "comp": {}, "armure": "voyageur", "armures": ["voyageur"], "arte": [], "equip": [], "uru": 0, "marteau": {"poids": 0, "foudre": 0, "retour": 0}, "faits": [], "camps": [], "pos": [], "autel": "", "autels": [], "diff": 1, "temps": 0.0, "libre": false, "morts": 0, "tues": 0, "vus": 0, "fini": false}
var r: Dictionary = {}
var s: Dictionary = {}
var place := 0
signal change
## Compétences : id → [branche, colonne, rang, nom, description, rangs max, prérequis, clé de bonus, valeur par rang]
const COMP := {
	"os": [0, 0, 0, "Os de montagne", "Vie maximale +15 par rang.", 3, "", "vie", 15.0], "poing": [0, 0, 1, "Poing lourd", "Dégâts au corps à corps +8 % par rang.", 3, "os", "force", 0.08], "sang": [0, 1, 1, "Sang chaud", "Les exécutions rendent 12 vie de plus par rang.", 2, "os", "soin_exec", 12.0], "garde": [0, 0, 2, "Garde du Veilleur", "La parade parfaite reste ouverte 40 % plus longtemps.", 1, "poing", "parade", 0.4], "colosse": [0, 1, 2, "Pas de colosse", "Tu encaisses 7 % de moins par rang.", 3, "sang", "armure", 0.07], "bond": [0, 0, 3, "Chute du ciel", "Les atterrissages en éclair frappent 25 % plus large et plus fort.", 2, "garde", "chute", 0.25],
	"nuage": [1, 0, 0, "Nuage captif", "Foudre maximale +15 par rang.", 3, "", "foudre", 15.0], "chaine": [1, 0, 1, "Foudre en chaîne", "Les éclairs sautent vers un ennemi de plus par rang.", 3, "nuage", "chaine", 1.0], "charge": [1, 1, 1, "Charge statique", "La foudre revient 15 % plus vite par rang.", 3, "nuage", "regen", 0.15], "aller": [1, 0, 2, "Deux fois mort", "Le retour de Mjöllnir frappe 30 % plus fort par rang.", 2, "chaine", "retour", 0.3], "eau": [1, 1, 2, "Eau et fer", "La foudre portée par l'eau ou le métal frappe 35 % plus fort.", 2, "charge", "conduit", 0.35], "orage": [1, 0, 3, "Orage fidèle", "Les pouvoirs de foudre frappent 12 % plus fort par rang.", 3, "aller", "sort", 0.12],
	"oeil": [2, 0, 0, "Œil de corbeau", "Tu perçois les invisibles et les secrets de plus loin.", 2, "", "vue", 1.0], "sablier": [2, 0, 1, "Sable compté", "Les pouvoirs se rechargent 8 % plus vite par rang.", 3, "oeil", "recharge", 0.08], "echo": [2, 1, 1, "Écho", "Les pouvoirs durent 15 % plus longtemps par rang.", 2, "oeil", "duree", 0.15], "faim": [2, 0, 2, "Faim du vide", "Chaque mort rend 4 foudre de plus par rang.", 2, "sablier", "vol", 4.0], "dernier": [2, 1, 2, "Avant le silence", "La jauge ultime monte 15 % plus vite par rang.", 3, "echo", "ultime", 0.15], "retour_": [2, 0, 3, "Refuser la mort", "Une fois par combat, tu te relèves avec un tiers de ta vie.", 1, "faim", "refus", 1.0]}
const ARMURES := {
	"voyageur": ["Cuir du voyageur", "Ce qui restait au réveil.", {}, Color(1, 1, 1)], "veilleur": ["Mailles du Veilleur", "Heimdall ne les avait jamais quittées. Encaisse 10 % de moins.", {"armure": 0.10}, Color(1.12, 1.0, 0.78)], "pendus": ["Peau des pendus", "Elle bruisse. La foudre revient 25 % plus vite.", {"regen": 0.25}, Color(0.82, 0.92, 0.76)], "geant": ["Os de Hrungnir", "Trop lourde pour un homme. Force +15 %.", {"force": 0.15}, Color(0.88, 0.95, 1.12)], "hel": ["Linceul de Hel", "Froid contre la peau. Les morts rendent 6 foudre.", {"vol": 6.0}, Color(0.72, 0.86, 0.95)], "racine": ["Écorce d'Yggdrasil", "Elle pousse encore. Pouvoirs +12 %, recharge +10 %.", {"sort": 0.12, "recharge": 0.10}, Color(0.92, 0.85, 0.66)], "origine": ["Ce qui précède", "Personne ne l'a forgée. Tout est renforcé.", {"force": 0.12, "sort": 0.12, "armure": 0.08, "recharge": 0.08}, Color(1.15, 1.08, 0.95)]}
const ARTE := {
	"plume": ["Plume de Muninn", "Recharge +8 %.", {"recharge": 0.08}], "dent": ["Dent de Fenrir", "Dégâts au corps à corps +10 %.", {"force": 0.10}], "corde": ["Corde de la neuvième nuit", "Vie maximale +25.", {"vie": 25.0}], "larme": ["Larme de Frigg", "Soigne un peu hors combat.", {"soin": 1.6}], "clou": ["Clou de Naglfar", "Eau et métal conduisent 30 % mieux.", {"conduit": 0.3}], "braise": ["Braise de Muspell", "Pouvoirs +10 %.", {"sort": 0.10}], "anneau": ["Draupnir", "Un double de plus. Un guerrier de plus.", {"doubles": 1.0}], "caillou": ["Éclat de Hrungnir", "Encaisse 8 % de moins.", {"armure": 0.08}], "sable": ["Sable du vide", "Pouvoirs 15 % plus longs.", {"duree": 0.15}], "corne": ["Corne de Gjallar", "Jauge ultime +25 %.", {"ultime": 0.25}]}
const NOMS_F := ["", "Dieu du tonnerre", "Fureur", "Force d'Odin", "Maître des runes", "Souverain du vide", "Origine infinie"]
const COUL_F := [Color(1, 1, 1), Color(0.35, 0.66, 1.0), Color(0.62, 0.86, 1.0), Color(1.0, 0.72, 0.28), Color(0.22, 1.0, 0.66), Color(0.74, 0.22, 1.0), Color(1.0, 0.93, 0.74)]

func _ready() -> void:
	r = R0.duplicate(true); s = S0.duplicate(true); var d = _lire("user://reglages.json")
	if d is Dictionary: for k in d: if r.has(k): r[k] = d[k]
	if int(r.qualite) < 0: r.qualite = _auto()
	process_mode = Node.PROCESS_MODE_ALWAYS
func _auto() -> int: # premier réglage prudent, d'après la puce graphique
	var g := RenderingServer.get_video_adapter_name().to_lower(); var n := g.to_int() % 1000 if g.contains("adreno") else 0
	if g.contains("immortalis") or g.contains("xclipse") or n >= 730: return 3
	if g.contains("mali-g7") or g.contains("mali-g6") or n >= 640: return 2
	return 1
func _lire(f: String) -> Variant:
	if not FileAccess.file_exists(f): return null
	return JSON.parse_string(FileAccess.get_file_as_string(f))
func _ecrire(f: String, d: Dictionary) -> bool: # par fichier provisoire : une coupure ne détruit jamais la sauvegarde
	var x := FileAccess.open(f + ".tmp", FileAccess.WRITE)
	if x == null: return false
	x.store_string(JSON.stringify(d)); x.close(); return DirAccess.rename_absolute(f + ".tmp", f) == OK
func regler() -> void: _ecrire("user://reglages.json", r); change.emit()
func fichier(n: int) -> String: return "user://partie_%d.json" % n
func voir(n: int) -> Dictionary: var d = _lire(fichier(n)); return d if d is Dictionary else {}
func nouvelle(n: int, diff: int, libre := false) -> void:
	place = n; s = S0.duplicate(true); s.diff = diff; s.libre = libre
	if libre: s.formes = 6; s.etape = "libre"; s.chap = 0; s.points = 99; s.uru = 99; s.niv = 20; s.armures = ARMURES.keys(); s.arte = ARTE.keys()
	sauver()
func charger(n: int) -> bool:
	var d := voir(n)
	if d.is_empty(): return false
	place = n; s = S0.duplicate(true); for k in d: s[k] = d[k]
	for k in ["chap", "forme", "formes", "xp", "niv", "points", "uru", "diff", "morts", "tues", "vus"]: s[k] = int(s[k])
	return true
func sauver() -> bool:
	if place < 0: return false
	s["date"] = Time.get_datetime_string_from_system(false, true); return _ecrire(fichier(place), s)
func effacer(n: int) -> void: if FileAccess.file_exists(fichier(n)): DirAccess.remove_absolute(fichier(n))
func derniere() -> int:
	var b := -1; var t := ""
	for n in 4: var d := voir(n); if not d.is_empty() and str(d.get("date", "")) >= t: t = str(d.get("date", "")); b = n
	return b
## Somme des bonus : compétences, armure, artefacts portés.
var _bc := {}
func bonus(k: String) -> float:
	if _bc.has(k): return _bc[k]
	var v := 0.0
	for c in s.comp: if COMP.has(c) and COMP[c][7] == k: v += COMP[c][8] * float(s.comp[c])
	v += float(ARMURES[s.armure][2].get(k, 0.0)); for a in s.equip: v += float(ARTE[a][2].get(k, 0.0))
	_bc[k] = v; return v
func recalc() -> void: _bc.clear(); change.emit()
func vie_max() -> float: return 100.0 + bonus("vie") + 4.0 * (s.niv - 1)
func foudre_max() -> float: return 100.0 + bonus("foudre")
func xp_pour(n: int) -> int: return 60 + n * 45
func gagner(x: int) -> bool:
	s.xp += x; var m := false
	while s.xp >= xp_pour(s.niv): s.xp -= xp_pour(s.niv); s.niv += 1; s.points += 1; m = true
	if m: recalc()
	return m
func apprendre(c: String) -> bool:
	var d: Array = COMP[c]; var n := int(s.comp.get(c, 0))
	if s.points < 1 or n >= d[5] or (d[6] != "" and int(s.comp.get(d[6], 0)) < 1): return false
	s.comp[c] = n + 1; s.points -= 1; recalc(); return true
func forger(b: String) -> bool:
	var n := int(s.marteau[b]); var c := 2 + n * 2
	if n >= 5 or s.uru < c: return false
	s.uru -= c; s.marteau[b] = n + 1; recalc(); return true
func fait(id: String) -> bool: return s.faits.has(id)
func noter(id: String) -> void: if not s.faits.has(id): s.faits.append(id)
func vib(ms: int, f := 1.0) -> void: if r.vib > 0.02: Input.vibrate_handheld(int(ms * clampf(r.vib, 0.3, 1.0)), clampf(f * r.vib, 0.05, 1.0))
func diff_degats() -> float: return [0.45, 1.0, 1.55, 2.3][int(s.diff)]
func diff_vie() -> float: return [0.75, 1.0, 1.25, 1.5][int(s.diff)]
