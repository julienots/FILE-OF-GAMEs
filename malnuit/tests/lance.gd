extends SceneTree
## godot -s tests/lance.gd -- <script de tests/> [args] : charge le test une fois les singletons prêts.
func _init(): _go.call_deferred()
func _go():
	await process_frame
	var n: Node = load("res://tests/%s.gd" % OS.get_cmdline_user_args()[0]).new()
	root.add_child(n)
