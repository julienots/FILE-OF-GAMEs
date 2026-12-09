extends CharacterBody3D
## Player owns locomotion and the orbit rig. Narrative owns the form.
const Avatar = preload("res://models.gd")
const Trace = preload("res://common/trace.gd")
const PAD_RADIUS := 47.0
var monster := false
## Créature choisie (Claude Inter) : indice dans Avatar.SPECIES, change silhouette et vitesse.
var species := 0
var sensitivity := 1.0
var first_person := false
var enabled := true:
	set(value):
		enabled = value
		if not value:
			reset_input()
		if is_instance_valid(pad):
			pad.visible = value
var yaw := 0.0
var pitch := -0.145
var model = Avatar.new()
## CREA-001 : la créature quadrupède (pattes écartées de 1,4 m) occupe plus de place que l'humain.
const HUMAN_RADIUS := .32
const BEAST_RADIUS := .55
var capsule := CapsuleShape3D.new()
var camera := Camera3D.new()
var _look_yaw := 0.0
var _look_pitch := -0.145
var _height := 1.56
var _reach := 3.65
var _move_id := -1
var _look_id := -1
var _mouse_button := 0
var _anchor := Vector2.ZERO
var _axis := Vector2.ZERO
var pad := Control.new()
var _query := PhysicsShapeQueryParameters3D.new()
var _probe := SphereShape3D.new()
var _focused := true
## Caméra (Claude) : secousse et à-coup de champ de vision à la mue, champ plus large en course.
const BASE_FOV := 63.0
var shake := 0.0
var _kick := 0.0
var _form_seen := false
var _age := 0.0
## Saut (Claude Inter, demande de Julien) : tampon d'appui et petite tolérance après le bord.
const GRAVITY := 19.0
const COYOTE := .12
const JUMP_BUFFER := .16
var _air := 0.0
var _want_jump := 0.0
var _fall := 0.0
## Charge (Claude Inter) : < 1 quand la créature traîne un corps.
var burden := 1.0
## Émis à l'atterrissage, avec la vitesse verticale au moment du choc (m/s, positive).
signal landed(impact: float)

func jump_speed() -> float:
	## La créature bondit selon son espèce (l'Écorché saute le plus haut), l'humain saute peu.
	if not monster:
		return 5.2
	return 6.9 * sqrt(float(Avatar.SPECIES[species]["speed"]))

func jump() -> void:
	_want_jump = JUMP_BUFFER

func set_species(k: int) -> void:
	species = posmod(k, Avatar.SPECIES.size())
	model.set_species(species)

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4  # sol, murs et vitres (couche 4, HUNT-002)
	capsule.radius = .32
	capsule.height = 1.78
	var shape := CollisionShape3D.new()
	shape.position.y = .89
	shape.shape = capsule
	add_child(shape)
	floor_snap_length = .24
	add_child(model)
	model.monster = monster
	model.dust = true
	_form_seen = monster
	add_child(camera)
	camera.current = true
	camera.fov = BASE_FOV
	camera.near = .055
	camera.far = 155.0
	_probe.radius = .19
	_query.shape = _probe
	_query.collision_mask = 1
	_query.margin = .015
	_look_yaw = yaw
	_look_pitch = pitch
	camera.rotation = Vector3(pitch,yaw,0)
	camera.position = Vector3.UP * _height + camera.basis * Vector3(.64,0,_reach)
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(pad)
	pad.draw.connect(_draw_pad)
	pad.visible = enabled and not get_tree().paused
	get_viewport().size_changed.connect(reset_input)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		_focused = false
		reset_input()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:
		_focused = true
	elif what == NOTIFICATION_PAUSED:
		reset_input()
		if is_instance_valid(pad): pad.hide()
	elif what == NOTIFICATION_UNPAUSED and is_instance_valid(pad):
		pad.visible = enabled

func reset_input() -> void:
	_move_id = -1
	_look_id = -1
	_mouse_button = 0
	_axis = Vector2.ZERO
	velocity = Vector3.ZERO
	if is_instance_valid(pad): pad.queue_redraw()

# GUI has priority on press. After capture, drag/release follow the
# original finger even when it crosses a button or the screen midpoint.
func _unhandled_input(event: InputEvent) -> void:
	if not enabled or not _focused: return
	if event is InputEventScreenTouch and event.pressed and not event.canceled:
		var sz := get_viewport().get_visible_rect().size
		if event.position.x < sz.x * .40 and event.position.y > sz.y * .39:
			if _move_id == -1:
				_move_id = event.index
				_anchor = event.position
				pad.queue_redraw()
		elif _look_id == -1:
			_look_id = event.index
	elif event is InputEventMouseButton and event.device != -1 and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		_mouse_button = event.button_index

func _input(event: InputEvent) -> void:
	if not enabled or not _focused: return
	if event is InputEventScreenTouch and (not event.pressed or event.canceled):
		if event.index == _move_id:
			_move_id = -1
			_axis = Vector2.ZERO
			pad.queue_redraw()
		if event.index == _look_id: _look_id = -1
	elif event is InputEventScreenDrag:
		if event.index == _move_id:
			_axis = ((event.position - _anchor) / PAD_RADIUS).limit_length()
			pad.queue_redraw()
		elif event.index == _look_id:
			_turn(event.relative * .006)
	elif event is InputEventMouseMotion and event.device != -1 and _mouse_button != 0:
		_turn(event.relative * .005)
	elif event is InputEventMouseButton and not event.pressed and event.button_index == _mouse_button:
		_mouse_button = 0

func _turn(delta_angles: Vector2) -> void:
	yaw = wrapf(yaw - delta_angles.x * sensitivity,-PI,PI)
	pitch = clampf(pitch - delta_angles.y * sensitivity,-.98,.76)

func _deadzone(v:Vector2, radius:float) -> Vector2:
	return v.normalized() * clampf((v.length() - radius)/(1.0-radius),0.0,1.0)

func _key(physical:int,arrow:int) -> float:
	return float(Input.is_physical_key_pressed(physical) or Input.is_key_pressed(arrow))

func _physics_process(dt:float) -> void:
	Trace.once("physique (joueur)")
	model.monster = monster
	capsule.radius = move_toward(capsule.radius,BEAST_RADIUS if monster else HUMAN_RADIUS,dt*.9)
	var move := Vector2.ZERO
	if enabled and _focused:
		move = _deadzone(_axis,.075) + Vector2(_key(KEY_D,KEY_RIGHT)-_key(KEY_A,KEY_LEFT),_key(KEY_S,KEY_DOWN)-_key(KEY_W,KEY_UP))
		var devices := Input.get_connected_joypads()
		if not devices.is_empty():
			var id := devices[0]
			move += _deadzone(Vector2(Input.get_joy_axis(id,JOY_AXIS_LEFT_X),Input.get_joy_axis(id,JOY_AXIS_LEFT_Y)),.17)
			_turn(_deadzone(Vector2(Input.get_joy_axis(id,JOY_AXIS_RIGHT_X),Input.get_joy_axis(id,JOY_AXIS_RIGHT_Y)),.18)*dt*2.45)
	_look_yaw = lerp_angle(_look_yaw,yaw,1.0-exp(-24.0*dt))
	_look_pitch = lerpf(_look_pitch,pitch,1.0-exp(-24.0*dt))
	var wish := Vector3(move.x,0,move.y).limit_length().rotated(Vector3.UP,_look_yaw)
	var speed: float = (6.25 * float(Avatar.SPECIES[species]["speed"]) if monster else 4.55) * burden
	var horizontal := Vector3(velocity.x,0,velocity.z).move_toward(wish * speed,dt * (32.0 if wish.is_zero_approx() else 22.0))
	var vy := maxf(-20,velocity.y - GRAVITY*dt)
	_want_jump = maxf(0.0,_want_jump-dt)
	if _want_jump > 0.0 and _air < COYOTE and enabled:
		vy = jump_speed()
		_want_jump = 0.0
		_air = COYOTE
	velocity = horizontal + Vector3.UP * vy
	move_and_slide()
	if is_on_floor():
		if _air > .25 and _fall > 2.0:
			landed.emit(_fall)
		_air = 0.0
		_fall = 0.0
	else:
		_air += dt
		_fall = maxf(_fall,-velocity.y)
	if position.y < -4:
		position = Vector3(0,1,0)
		reset_input()
	if horizontal.length_squared() > .02:
		model.rotation.y = lerp_angle(model.rotation.y,atan2(-horizontal.x,-horizontal.z),1.0-exp(-14.0*dt))
	_rig(dt)

func _rig(dt:float) -> void:
	_age += dt
	if monster != _form_seen:
		_form_seen = monster
		if _age > .5:
			shake = .55
			_kick = 1.0
	shake = move_toward(shake,0.0,dt*.9)
	_kick = move_toward(_kick,0.0,dt*1.6)
	var run := clampf(Vector2(velocity.x,velocity.z).length()/6.25,0.0,1.0)
	# À-coup : le champ se resserre pendant l'anticipation puis s'ouvre au moment de l'éclat.
	var punch := -5.0*sin(PI*clampf((1.0-_kick)/.25,0.0,1.0)) if _kick > .75 else 9.0*sin(PI*clampf((.75-_kick)/.75,0.0,1.0))
	camera.fov = lerpf(camera.fov,BASE_FOV+4.0*run+(punch if _kick > 0.0 else 0.0),1.0-exp(-12.0*dt))
	_height = lerpf(_height,1.76 if monster else 1.56,1.0-exp(-5.0*dt))
	camera.rotation = Vector3(_look_pitch,_look_yaw,0)
	var origin := Vector3.UP * _height
	var offset := camera.basis * (Vector3(.84,0,4.5) if monster else Vector3(.64,0,3.65))
	var target := 0.0 if first_person else offset.length()
	# Smooth return from occlusion but clamp inward immediately before
	# the camera can enter a wall. Sweep includes the shoulder offset.
	_reach = lerpf(_reach,target,1.0-exp(-7.0*dt))
	if _reach > .01:
		_query.transform = Transform3D(Basis.IDENTITY,to_global(origin))
		_query.motion = global_transform.basis * offset.normalized() * _reach
		var safe := get_world_3d().direct_space_state.cast_motion(_query)
		if safe.size() > 0 and safe[0] < 1: _reach = maxf(0,_reach * safe[0] - .02)
	else: _reach = 0.0
	camera.position = origin + offset.normalized()*_reach
	if shake > 0.0:
		var a := shake*shake*.12
		camera.position += camera.basis * Vector3(sin(Time.get_ticks_msec()*.061)*a,cos(Time.get_ticks_msec()*.047)*a,0.0)
	model.visible = _reach > (.88 if monster else .53)

func _draw_pad() -> void:
	var sz := get_viewport().get_visible_rect().size
	var c := Vector2(93,sz.y-79) if _move_id == -1 else _anchor
	var ink := Color(.92,.87,.71,.43)
	pad.draw_circle(c,48,Color(.04,.071,.072,.35))
	pad.draw_arc(c,41,0,TAU,56,Color(.92,.87,.71,.16),1,true)
	for i in 4:
		pad.draw_arc(c,48,i*PI*.5+.09,(i+1)*PI*.5-.09,15,ink,1.4,true)
	var knob := c+_axis*PAD_RADIUS
	pad.draw_circle(knob,17,Color(.95,.88,.71,.23))
	pad.draw_arc(knob,17,0,TAU,30,ink,1.2,true)
	pad.draw_circle(knob,3,Color(.98,.91,.73,.85))
