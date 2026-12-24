extends SceneTree
## godot -s cosmos/tests/lance.gd -- <test du dossier> [args] : charge le test une fois les singletons prêts.
func _init(): _go.call_deferred()
func _go():
	await process_frame
	var sc = load("res://cosmos/tests/%s.gd" % OS.get_cmdline_user_args()[0])
	if sc == null or not sc.can_instantiate(): quit(1); return
	root.add_child(sc.new())
