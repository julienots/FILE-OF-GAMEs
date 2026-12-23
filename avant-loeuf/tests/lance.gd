extends SceneTree
## godot -s tests/lance.gd -- <script de tests/> [args] : charge le test une fois les singletons prêts.
func _init(): _go.call_deferred()
func _go():
	await process_frame
	var sc = load("res://tests/%s.gd" % OS.get_cmdline_user_args()[0])
	if sc == null or not sc.can_instantiate(): quit(1); return
	var n: Node = sc.new()
	root.add_child(n)
