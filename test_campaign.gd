extends SceneTree
# Requires an empty, isolated XDG_DATA_HOME
var failed=0
func expect(ok:bool,message:String):
	if not ok:
		failed+=1
		push_error(message)
func _initialize():call_deferred("run")
func run():
	if FileAccess.file_exists("user://deversoir0") or FileAccess.file_exists("user://deversoir1"):
		push_error("Refusing to overwrite existing user saves. Run with temporary XDG_DATA_HOME.")
		quit(2)
		return
	var g=preload("res://game.gd").new()
	root.add_child(g)
	expect(g.ready_to_save,"init")
	g.action("power")
	expect(g.people[0].fear==0,"human cannot cast")
	g.player.position=g.ALTAR
	g.action("interact")
	expect(g.endings==0,"ritual locked")
	for i in 4:
		g.player.position=g.people[i].model.position
		if g.player.monster:g.action("transform")
		g.action("interact")
		expect((g.heard & (1<<i))!=0,"dialogue "+str(i))
		g.action("transform")
		for j in 3:
			g.cooldown=0
			g.action("power")
			var fear=g.people[i].fear
			g.action("power")
			expect(g.people[i].fear==fear,"cooldown")
		expect((g.claimed&(1<<i))!=0,"echo "+str(i))
	expect(g.selected==2,"clameur unlocked")
	for pos in g.HOMES:
		g.player.position=pos
		g.action("interact")
	expect(g.secret==7,"archives")
	g.player.position=g.ALTAR
	g.action("interact")
	expect(g.endings==2,"creature ending")
	g.action("transform")
	g.action("interact")
	expect(g.endings==3,"both endings")
	g.generation=0
	g.claimed=0
	g.secret=0
	g.endings=0
	g.restore()
	expect(g.claimed==15 and g.secret==7 and g.endings==3,"roundtrip")
	var f=FileAccess.open(g.FILE+str(g.generation%2),FileAccess.WRITE)
	f.store_string("truncated")
	f.close()
	g.generation=0
	g.restore()
	expect(g.claimed==15 and g.endings==2,"backup slot recovery")
	g.action("reset")
	expect(g.heard==0 and g.claimed==0 and g.endings==0 and g.secret==0,"reset")
	print("Campaign checks, failures ",failed)
	quit(1 if failed else 0)
