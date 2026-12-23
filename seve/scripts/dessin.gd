class_name Dessin extends Control
## Zone dessinée par une fonction. anime : redessinée à chaque image.
var f: Callable
var anime := false
var t := 0.0
func _ready() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
func _process(dt: float) -> void:
	if anime:
		t += dt
		queue_redraw()
func _draw() -> void:
	if f.is_valid(): f.call(self)
