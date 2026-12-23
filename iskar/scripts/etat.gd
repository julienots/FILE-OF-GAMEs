extends Node
## Progression, réglages et sauvegarde.
signal change
signal niveau_gagne(n: int)
const F := "user://iskar.json"
## Puissance : seuil d'expérience et masse maximale soulevable (tonnes) par niveau.
const XP := [0, 150, 400, 800, 1400, 2200, 3300, 4700, 6500, 8800, 11800, 15500]
const MASSE := [1.5, 9.0, 13.0, 18.0, 28.0, 55.0, 110.0, 400.0, 2000.0, 9000.0, 60000.0, 1.0e9]
const TITRES := ["L'évadé", "Le clou", "Main de fer", "Ferrailleur", "Briseur de chars", "L'aimant", "Tempête d'acier", "Fléau des Forges", "Maître du fer", "Titan", "Souverain", "Le plus puissant de l'univers"]
const POUVOIRS := {"eclats": 1, "emprise": 1, "bouclier": 1, "onde": 2, "fil": 2, "vol": 3, "pieux": 4, "broyer": 5, "tempete": 7, "arrache": 9, "meteore": 11}
var niveau := 1
var xp := 0
var points := 0
var force := 0       # dégâts
var flux := 0        # énergie
var peau := 0        # vie
var poigne := 0      # masse et rapidité de prise (points)
var maitrise := 0.0  # progresse à chaque objet soulevé
signal rang_gagne(n: int)
const RANGS := [6, 16, 30, 48, 70, 96, 126, 160, 200, 250]
var etape := 0       # 0 film, 1 évasion, 2 monde ouvert, 3 final, 4 règne
var regions := []
var heros := []
var clous := []
var bilan := {"soldats": 0, "blindes": 0, "immeubles": 0, "temps": 0.0}
var opt := {"musique": 0.7, "sons": 0.9, "voix": 1.0, "sensib": 1.0, "qualite": 1, "soustitres": true, "vibre": true, "lumiere": 1.0, "cinema": false}
var sauver_actif := true

func _ready() -> void: charger()
func a(p: String) -> bool: return niveau >= POUVOIRS[p]
func masse() -> float: return MASSE[niveau - 1] * (1.0 + 0.04 * clous.size()) * (1.0 + 0.2 * poigne) * (1.0 + 0.06 * rang())
func rang() -> int: return RANGS.filter(func(s): return maitrise >= s).size()
## Chaque objet soulevé exerce la poigne ; forcer sur du lourd la fait progresser bien plus vite.
func exercer(effort: float) -> void: var a_ := rang(); maitrise += 1.0 + 5.0 * effort; if rang() > a_: rang_gagne.emit(rang()); change.emit()
func degats() -> float: return (1.0 + 0.22 * (niveau - 1)) * (1.0 + 0.15 * force)
func vie_max() -> float: return 120.0 + 22.0 * (niveau - 1) + 40.0 * peau
func flux_max() -> float: return 100.0 + 9.0 * (niveau - 1) + 20.0 * flux
## Les petits combats rapportent moins quand on est en avance sur l'histoire : la puissance vient des régions et des héros.
func gagner(n: int) -> void:
	if etape == 2 and n < 200 and niveau > 3 + regions.size() + heros.size() * 0.6: n = ceili(n * 0.3)
	xp += n
	while niveau < XP.size() and xp >= XP[niveau]: niveau += 1; points += 1; niveau_gagne.emit(niveau)
	change.emit()
## Bond de puissance imposé par l'histoire.
func atteindre(n: int) -> void: if niveau < n: gagner(XP[n - 1] - xp)
func texte_masse() -> String:
	if niveau >= 12: return "SANS LIMITE"
	var m := masse()
	if m < 1.0: return "%d kg" % int(m * 1000)
	if m < 100: return "%.1f t" % m
	var s := str(int(m)); var o := ""
	for i in s.length(): o += s[i]; if (s.length() - 1 - i) % 3 == 0 and i < s.length() - 1: o += " "
	return o + " t"
func sauver() -> void:
	if not sauver_actif: return
	var d := {}; for k in ["niveau", "xp", "points", "force", "flux", "peau", "poigne", "maitrise", "etape", "regions", "heros", "clous", "bilan", "opt"]: d[k] = get(k)
	var f := FileAccess.open(F + ".tmp", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(d)); f.close(); DirAccess.rename_absolute(F + ".tmp", F)
func charger() -> void:
	if not FileAccess.file_exists(F): return
	var d = JSON.parse_string(FileAccess.get_file_as_string(F))
	if not d is Dictionary: return
	for k in ["niveau", "xp", "points", "force", "flux", "peau", "etape"]: if d.get(k) is float: set(k, int(d[k]))
	if d.get("poigne") is float: poigne = int(d["poigne"])
	if d.get("maitrise") is float: maitrise = d["maitrise"]
	niveau = clampi(niveau, 1, 12)
	for k in ["regions", "heros"]: if d.get(k) is Array: set(k, d[k])
	if d.get("clous") is Array: clous = d["clous"].map(func(x): return int(x))
	for k in ["bilan", "opt"]: if d.get(k) is Dictionary: get(k).merge(d[k], true)
	opt["qualite"] = int(opt["qualite"])
func nouveau() -> void:
	niveau = 1; xp = 0; points = 0; force = 0; flux = 0; peau = 0; poigne = 0; maitrise = 0.0; etape = 0; regions = []; heros = []; clous = []; bilan = {"soldats": 0, "blindes": 0, "immeubles": 0, "temps": 0.0}; sauver(); change.emit()
func vibrer(ms: int) -> void: if opt["vibre"]: Input.vibrate_handheld(ms)
