extends SceneTree
## godot --headless --fixed-fps 60 --script tests/rig.gd
var failures := 0
var p=preload("res://player.gd").new()

func check(ok:bool,msg:String):
	if not ok:
		failures+=1
		push_error(msg)

func wall(pos:Vector3,dimensions:Vector3):
	var body=StaticBody3D.new()
	var collider=CollisionShape3D.new()
	var shape=BoxShape3D.new()
	shape.size=dimensions
	collider.shape=shape
	body.position=pos
	body.add_child(collider)
	root.add_child(body)
	return body

func touch(id:int,pos:Vector2,press:bool):
	var e=InputEventScreenTouch.new()
	e.index=id
	e.position=pos
	e.pressed=press
	root.push_input(e,true)

func drag(id:int,pos:Vector2,d:Vector2):
	var e=InputEventScreenDrag.new()
	e.index=id
	e.position=pos
	e.relative=d
	root.push_input(e,true)

func frames(n:int):
	for i in n: await physics_frame

func _initialize():
	run.call_deferred()

func run():
	wall(Vector3(0,-.5,0),Vector3(40,1,40))
	var back=wall(Vector3(0,2,1.5),Vector3(10,5,.2))
	wall(Vector3(0,2,-3),Vector3(10,5,.2))
	root.add_child(p)
	await frames(10)
	check(p.is_on_floor(),"ground contact")
	check(p.camera.position.z < 1.30,"camera behind wall")
	back.queue_free()
	await frames(42)
	check(p.camera.position.z > 3.2,"camera recovery")
	var sz=root.get_visible_rect().size
	var left=sz*Vector2(.12,.82)
	var right=sz*Vector2(.83,.71)
	touch(3,left,true)
	drag(3,left+Vector2.UP*80,Vector2.UP*80)
	touch(4,right,true)
	await frames(90)
	check(p.position.z < -2.3 and p.position.z > -2.62,"player wall collision or touch movement")
	drag(4,right,Vector2(50,300))
	check(p.yaw < -.25 and p.pitch >= -.98,"simultaneous orbit, pitch limit")
	touch(4,right,false)
	check(p._move_id==3 and p._look_id==-1,"finger ownership")
	paused=true
	check(p._move_id==-1 and p._axis==Vector2.ZERO,"pause reset")
	paused=false
	p.first_person=true
	await frames(80)
	check(p._reach < .02 and not p.model.visible,"first person")
	p.monster=true
	p.first_person=false
	await frames(80)
	check(p.model.visible and p.model.monster,"monster third person")
	print("rig failures ", failures)
	quit(0 if failures == 0 else 1)
