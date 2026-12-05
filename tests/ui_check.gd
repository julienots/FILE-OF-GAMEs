extends SceneTree
const UI=preload("res://ui.gd")
var ui
var events=[]
func _initialize(): run.call_deferred()
func touch(pos,down):
	var e=InputEventScreenTouch.new()
	e.position=pos
	e.index=2
	e.pressed=down
	ui._input(e)
func run():
	ui=UI.new()
	root.add_child(ui)
	ui.action.connect(func(id): events.append(id))
	var ok=paused and ui.page=="title"
	ui.status("Voix", "1/4", "Marie")
	ui.track(Vector3.ZERO,[Vector3(5,0,0)])
	for p in ["options","back","play","pause","journal","back","map","back","reset","back","play"]:
		ui.dispatch(p)
		await process_frame
	ok=ok and not paused and events.is_empty()
	var c=ui.buttons.back().get_global_rect().get_center()
	touch(c,true)
	touch(c,false)
	ok=ok and events==["power"]
	ui.ending("Titre","Coda")
	ok=ok and paused and ui.page=="ending"
	ui.dispatch("play")
	ok=ok and not paused
	print("ui_check ",ok)
	quit(0 if ok else 1)
