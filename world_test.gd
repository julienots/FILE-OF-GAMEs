extends SceneTree
## Run with godot --headless --path . --script world_test.gd
var errors:=0
var checks:=0
var space:PhysicsDirectSpaceState3D
func _initialize():
	call_deferred("check_world")
func verify(ok:bool,label:String):
	checks+=1
	if not ok:
		errors+=1
		printerr(label)
func hit(a:Vector3,b:Vector3)->bool:
	return not space.intersect_ray(PhysicsRayQueryParameters3D.create(a,b)).is_empty()
func clear_lane(a:Vector3,b:Vector3)->bool:
	var q:=PhysicsShapeQueryParameters3D.new()
	var shape:=CapsuleShape3D.new()
	shape.radius=.32
	shape.height=2.55
	q.shape=shape
	q.transform=Transform3D(Basis.IDENTITY,a+Vector3.UP*1.3)
	if not space.intersect_shape(q).is_empty():return false
	q.motion=b-a
	return space.cast_motion(q)[0] >= 1.
func check_world():
	var w=preload("world.gd").new()
	root.add_child(w)
	await physics_frame
	await physics_frame
	space=w.get_world_3d().direct_space_state
	for z in [-24,-10,10,24]:
		for side in [-1,1]:
			var c:=Vector3(side*10,0,z)
			verify(clear_lane(Vector3(0,0,z),c),"blocked door "+str(c))
			verify(hit(Vector3(0,1,z+2),Vector3(side*10,1,z+2)),"missing wall "+str(c))
			verify(hit(c+Vector3.UP,c+Vector3.UP*14),"missing roof "+str(c))
			verify(hit(c+Vector3.UP,c-Vector3.UP),"missing floor "+str(c))
	verify(clear_lane(Vector3(0,0,-35),Vector3(0,0,-45)),"blocked chapel")
	for d in [-1.2,0,1.2]:
		verify(clear_lane(Vector3(d,0,-36),Vector3(d,0,35)),"north lane")
		verify(clear_lane(Vector3(-35,0,d),Vector3(35,0,d)),"east lane")
	print("World: %s checks, %s failures" % [checks,errors])
	quit(0 if errors==0 else 1)
