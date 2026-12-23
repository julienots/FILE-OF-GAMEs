extends Acteur
## Le fermier : corps animé du kit, lanterne et fusil, regard qui éclaire. Jamais au courant de rien.
const Human = preload("res://kit/human/human.gd")
var h: Node3D
var lampe: SpotLight3D
var halo: OmniLight3D
var lanterne: MeshInstance3D
var fusil: MeshInstance3D
var proie: Node3D
var _pas := 0.0
var _sif := 6.0
var dirige := true

func _ready() -> void:
	h = Human.new(); h.role = "fermier"; h.body = "fermier"; h.variant = 0; add_child(h); _corps(.28, 1.6); tour = 4.0; rayon = .4
	lanterne = Human.prop("lantern"); h.hold(lanterne, "lantern"); fusil = Human.prop("rifle"); h.hold(fusil, "rifle"); lanterne.visible = false; fusil.visible = false
	halo = OmniLight3D.new(); halo.light_color = Color(1, .66, .32); halo.omni_range = 6.5; halo.light_energy = 0.0; halo.position = Vector3(.32, .85, -.25); halo.omni_attenuation = 1.3; add_child(halo)
	lampe = SpotLight3D.new(); lampe.light_color = Color(1, .74, .42); lampe.spot_range = 13.0; lampe.spot_angle = 30.0; lampe.light_energy = 0.0; lampe.position = Vector3(.1, 1.25, -.35); lampe.rotation.x = -.30; add_child(lampe)

func porte(l: bool, f := false) -> void:
	lanterne.visible = l and not f; fusil.visible = f; h.aiming = false; halo.light_energy = 1.5 if l else 0.0; lampe.light_energy = 3.2 if l else 0.0
func prend(c: Node3D) -> void: proie = c; c.libre = false; c.stop(); c.corps.etat = "porte"; c.corps.en_air = 1.0
func voit(p: Vector3, portee := 7.5) -> bool:
	var o := lampe.global_position; var d := p - o
	if d.length() > portee: return false
	if (-global_basis.z).dot(Vector3(d.x, 0, d.z).normalized()) < .80: return false
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, p, 1))
	return r.is_empty() or r.position.distance_to(p) < .2

func _process(dt: float) -> void:
	h.speed = _v
	if halo.light_energy > 0.0: halo.light_energy = 1.45 + .12 * sin(Time.get_ticks_msec() * .013) + .08 * sin(Time.get_ticks_msec() * .031)
	if _v > .2:
		_pas += _v * dt
		if _pas > .72: _pas = 0.0; Son.joue("pas_homme", global_position, -4.0)
	if proie and is_instance_valid(proie): proie.global_transform = Transform3D(Basis(Vector3.UP, cap - PI * .5), global_transform * Vector3(-.26, .82, -.22))
