extends RefCounted
## Journal de démarrage (Claude, CRASH-001).
##
## Chaque étape du lancement est écrite tout de suite dans user://trace.log (fichier refermé à
## chaque ligne : elle survit à un plantage du processus). Après 10 s de jeu sans incident,
## l'étape « stable » est écrite et le journal s'arrête (aucun coût ensuite).
## Au lancement suivant, si le journal ne finit pas par « stable », le jeu s'est arrêté avant :
## begin() rend alors un rapport (dernières étapes + lignes utiles du journal système Android,
## que l'appli peut lire pour son propre compte) à afficher pour que le joueur le photographie.

const PATH := "user://trace.log"
const REPORT_PATH := "user://dernier_plantage.txt"
const JNI_GUARD := "user://trace_jni.lock"
const STABLE := "stable"
const STABLE_AFTER := 10.0
## Lignes du journal système gardées dans le rapport.
const KEYS := ["Fatal signal", "SIGSEGV", "SIGABRT", "SIGBUS", "SIGILL", "Abort message", "backtrace", " pc 0",
		"ERROR:", "SCRIPT ERROR", "AndroidRuntime", "Exception", "OutOfMemory", "lowmemory", "GL_OUT_OF_MEMORY",
		"OpenSL", "AAudio", "AudioTrack", "mali", "Mali", "libGLES", "Shader", "shader"]

static var _on := false
static var _seen := {}


## Ouvre un nouveau journal ; rend le rapport du lancement précédent s'il s'est mal terminé, sinon "".
static func begin() -> String:
	var prev := ""
	if FileAccess.file_exists(PATH):
		prev = FileAccess.get_file_as_string(PATH)
	var report := ""
	if crashed(prev):
		var extra := PackedStringArray()
		extra.append_array(_exit_reasons())
		extra.append_array(_logcat())
		report = build_report(prev, extra)
		var f := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
		if f:
			f.store_string(report)
			f.close()
	var w := FileAccess.open(PATH, FileAccess.WRITE)
	if w:
		w.close()
	_on = true
	_seen.clear()
	mark("démarrage %s, %s" % [OS.get_model_name(), RenderingServer.get_video_adapter_name()])
	return report


## Vrai si le journal précédent existe, contient au moins une étape et ne finit pas par « stable ».
static func crashed(text: String) -> bool:
	var lines := text.strip_edges().split("\n", false)
	if lines.is_empty():
		return false
	return not lines[lines.size() - 1].strip_edges().ends_with(STABLE)


static func build_report(prev: String, extra: PackedStringArray) -> String:
	var lines := prev.strip_edges().split("\n", false)
	var out := PackedStringArray()
	out.append("Dernières étapes :")
	for i in range(maxi(0, lines.size() - 6), lines.size()):
		out.append("  " + lines[i].strip_edges())
	if not extra.is_empty():
		out.append("Système :")
		for l in extra:
			out.append("  " + l.strip_edges().left(140))
	return "\n".join(out)


static func mark(stage: String) -> void:
	if not _on:
		return
	var f := FileAccess.open(PATH, FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line("%d ms · image %d · %s" % [Time.get_ticks_msec(), Engine.get_process_frames(), stage])
	f.close()
	print("trace: ", stage)
	if stage == STABLE:
		_on = false


## Une seule fois par clé et par lancement (premier son, première image de physique…).
static func once(key: String) -> void:
	if _on and not _seen.has(key):
		_seen[key] = true
		mark(key)


static func active() -> bool:
	return _on


## Lignes utiles du journal système de l'appli (Android seulement ; l'appli ne lit que les siennes).
static func _logcat() -> PackedStringArray:
	var keep := PackedStringArray()
	if OS.get_name() != "Android":
		return keep
	var out := []
	if OS.execute("logcat", ["-d", "-v", "brief"], out, true) != 0 or out.is_empty():
		keep.append("journal système illisible")
		return keep
	var lines: PackedStringArray = String(out[0]).split("\n", false)
	keep = filter_logcat(lines, OS.get_process_id())
	if keep.size() > 22:
		keep = keep.slice(keep.size() - 22)
	return keep


const REASONS := {1: "sortie volontaire", 2: "tué par un signal", 3: "mémoire insuffisante", 4: "plantage Java",
		5: "PLANTAGE NATIF", 6: "NE RÉPOND PAS (ANR)", 7: "échec d'initialisation", 9: "ressources excessives",
		10: "arrêt demandé", 11: "arrêté par l'utilisateur", 13: "autre", 14: "gelé"}


static func exit_line(reason, status, description) -> String:
	var r: int = reason if reason is int else -1
	return "Sortie Android : %s (raison %d), statut %s, %s" % [REASONS.get(r, "inconnue"), r, str(status), str(description)]


## Format « brief » : « E/tag ( pid): message ». Garde avertissements, erreurs et plantages des
## lancements précédents (le PID actuel est écarté), plus toute ligne de signal fatal.
static func filter_logcat(lines: PackedStringArray, current_pid: int) -> PackedStringArray:
	var keep := PackedStringArray()
	var mine := "(%5d)" % current_pid
	for l in lines:
		if l.contains(mine) or l.contains("( %d)" % current_pid):
			continue
		var level := l.substr(0, 2)
		if not (level in ["W/", "E/", "F/"] or l.contains("Fatal signal")):
			continue
		for k in KEYS:
			if l.contains(k):
				keep.append(l)
				break
	return keep


## Raisons de sortie que garde Android 11+ (plantage natif, gel, mémoire). Protégé : si l'appel
## JNI devait lui-même planter, le verrou laissé en place empêche de le refaire au lancement suivant.
static func _exit_reasons() -> PackedStringArray:
	var res := PackedStringArray()
	if OS.get_name() != "Android" or FileAccess.file_exists(JNI_GUARD) or not Engine.has_singleton("AndroidRuntime"):
		return res
	var lock := FileAccess.open(JNI_GUARD, FileAccess.WRITE)
	if lock:
		lock.close()
	var rt = Engine.get_singleton("AndroidRuntime")
	var ctx = rt.call("getApplicationContext")
	if ctx != null:
		var am = ctx.call("getSystemService", "activity")
		if am != null:
			var list = am.call("getHistoricalProcessExitReasons", ctx.call("getPackageName"), 0, 1)
			var info = null
			if list is Array:
				info = list[0] if list.size() > 0 else null
			elif list != null:
				var n = list.call("size")
				if n is int and n > 0:
					info = list.call("get", 0)
			if info != null:
				res.append(exit_line(info.call("getReason"), info.call("getStatus"), info.call("getDescription")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(JNI_GUARD))
	return res

