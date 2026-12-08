extends RefCounted
## L'horloge du monde : convertit le temps réel écoulé (même application fermée) en mois du monde.
## Le reliquat (secondes pas encore converties) est conservé pour ne rien perdre entre deux visites.
## Si l'horloge du téléphone recule, on ne simule rien et on se recale (pas de voyage dans le temps).

const T = preload("res://demeure/narrative/textes.gd")

var rhythm := "vif"
var last_real := 0.0      # horodatage Unix de la dernière conversion
var residual := 0.0       # secondes réelles accumulées non encore converties

static func seconds_per_month(key: String) -> float:
	for r in T.RHYTHMS:
		if r[0] == key:
			return r[2]
	return T.RHYTHMS[0][2]

## Renvoie le nombre de mois dus depuis la dernière fois et avance l'horloge.
## `clock_back` passe à true quand l'heure du téléphone a reculé.
var clock_back := false

func due(now: float) -> int:
	clock_back = false
	if last_real <= 0.0:
		last_real = now
		return 0
	var dt := now - last_real
	last_real = now
	if dt < 0.0:
		clock_back = true
		return 0
	residual += dt
	var spm := seconds_per_month(rhythm)
	var n := int(floor(residual / spm))
	residual -= n * spm
	return n

## Part du mois en cours déjà écoulée (0..1), pour animer le jour et la nuit du monde.
func month_fraction(now: float) -> float:
	var spm := seconds_per_month(rhythm)
	return clampf((residual + maxf(0.0, now - last_real)) / spm, 0.0, 1.0)

func set_rhythm(key: String) -> void:
	# garder la même fraction de mois entamée en changeant d'allure
	var f := residual / seconds_per_month(rhythm)
	rhythm = key
	residual = f * seconds_per_month(key)

func to_dict() -> Dictionary:
	return {"rhythm": rhythm, "last_real": last_real, "residual": residual}

func from_dict(d: Dictionary) -> void:
	rhythm = String(d.get("rhythm", "vif"))
	if seconds_per_month(rhythm) == T.RHYTHMS[0][2] and rhythm != "vif":
		rhythm = "vif"
	last_real = float(d.get("last_real", 0.0))
	residual = maxf(0.0, float(d.get("residual", 0.0)))
