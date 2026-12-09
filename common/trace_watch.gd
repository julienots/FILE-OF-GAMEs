extends Node
## Posé au moment de « Toucher pour jouer » (Claude, CRASH-001) : note les premières images
## du jeu dans le journal de démarrage, puis « stable » après 10 s, et se retire.
const Trace = preload("res://common/trace.gd")
const FRAMES := [1, 2, 3, 5, 10, 30, 60, 120]
var _n := 0
var _t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "TraceWatch"

func _process(dt: float) -> void:
	_n += 1
	_t += dt
	if FRAMES.has(_n):
		Trace.mark("jeu, image %d (%.2f s)" % [_n, _t])
	if _t >= Trace.STABLE_AFTER:
		Trace.mark(Trace.STABLE)
		queue_free()
