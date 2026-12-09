extends SceneTree
var failures := 0
func verify(ok:bool,label:String):
	if not ok:
		push_error(label)
		failures += 1
func _initialize():
	call_deferred("run")
func run():
	var a=preload("res://atmosphere.gd").new()
	root.add_child(a)
	var camera=Camera3D.new()
	root.add_child(camera)
	for q in 4:
		a.set_quality(q)
		verify(a.key.shadow_enabled==(q>=2),"shadow budget")
		verify(a.field.multimesh.visible_instance_count>0,"particle budget")
	verify(a.hour()=="18:00","start")
	a.clock=60
	a._illuminate()
	verify(a.hour()=="00:00" and a.night==1.0,"midnight")
	a.clock=180
	a._illuminate()
	verify(a.hour()=="12:00" and a.night==0.0,"midday")
	a.clock=120
	a._illuminate()
	verify(a.weather=="Orage" and a.rainfall==1.0,"storm")
	var roof=StaticBody3D.new()
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	roof.add_child(shape)
	roof.position=Vector3.UP*3
	root.add_child(roof)
	await create_timer(.36).timeout
	verify(a.sheltered and not a.field.visible,"roof")
	camera.position=Vector3.RIGHT*5
	await create_timer(.36).timeout
	verify(not a.sheltered and a.field.visible,"exposed")
	var timeout=Time.get_ticks_msec()+10000
	while a.bank.size()==0 and Time.get_ticks_msec()<timeout:
		await create_timer(.1).timeout
	verify(a.bank.size()==16,"bank")   # 14 + cri et frappe de la chasse libre
	for k in a.bank:
		verify(a.bank[k].get_length()>0.1,k)
	a.effect("ritual",Vector3.ZERO)
	await create_timer(.1).timeout
	verify(a.pipes[0].playing,"spatial playback was started")
	a.queue_free()
	await create_timer(.3).timeout
	print("Weather failures: ", failures)
	quit(int(failures>0))
