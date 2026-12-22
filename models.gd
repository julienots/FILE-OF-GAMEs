extends Node3D
## L'Écho du déversoir (forme créature ; nom « la Veilleuse » réservé au lore du studio) : quadrupède décharné
## en bois noyé, genoux d'araignée plus hauts que le dos, crâne pâle à six yeux au bout d'un long cou, bois et queue-fouet.
## One surface per form. UV.x encodes an anatomical segment for vertex animation.
var variant := 0
## Espèce de la créature (Claude Inter) : 0 à 5, voir SPECIES.
var species := 0
## Habitant assis (0..1), voir l'uniforme sit du shader.
var sitting := 0.0
var monster := false
var fright := 0.0
## Sang sur le corps (0..1), voir l'uniforme gore. bloody() l'applique aussi aux corps immobiles.
var gore := 0.0
var blend := 0.0
var speed := 0.0
var phase := 0.0
var clock := 0.0
var accent := 0.0
var prev := Vector3.ZERO
var forms: Array[MeshInstance3D] = []
static var cache: Dictionary = {}
static var shader: Shader
var st: SurfaceTool
var bone := 0
## --- Animation (Claude) : mue en séquence, inclinaison, poussière de pas.
const TransformFX = preload("res://fx/transform_fx.gd")
## Durée de la mue : anticipation (0–0,22), échange par dissolution (0,18–0,70), retour avec dépassement.
const MORPH_TIME := 1.15
## -1 hors mue, sinon secondes écoulées depuis le changement de forme.
var morph := -1.0
## Effets visuels de mue (éclat, onde, flash) : désactivable pour un double ou une scène de test.
var morph_fx := true
## Poussière aux pas (le joueur seulement, pour limiter le coût).
var dust := false
var lean := 0.0
var bank := 0.0
var _was := false
var _prev_speed := 0.0
var _prev_yaw := 0.0
var _feet: Array[CPUParticles3D] = []
var _last_step := 0
## Âge du modèle : une forme fixée dans la première demi-seconde (relecture de sauvegarde) s'applique sans mue.
var _age := 0.0
var xf := Transform3D.IDENTITY   # repère local d'un groupe (ex. crâne agrandi), appliqué par rod()
const BARK = "43383f"
const RIDGE = "886657"
const DARK = "282632"
const BONE = "e5cda4"
const LITE = "*ffd297"
const GOLD = "c29358"
const COATS = ["39616a","ad5847","737648","615786","a07937","487f78","6b5361","315078"]
const SKINS = ["c99373","976044","d3a386","76514b"]
const HAIRS = ["362634","372b28","c0a994","804434"]
const SHADER_CODE = """
shader_type spatial;
render_mode cull_disabled;
uniform float other;
uniform vec4 motion;
uniform vec3 state;
// Mue (Claude) : 0 = forme pleine, 1 = forme disparue ; rise = 1 pour la forme qui apparaît (du sol vers le haut).
uniform float dissolve = 0.0;
uniform float rise = 0.0;
uniform vec3 edge_color = vec3(.44,.84,.76);
varying vec3 rest;
float cell(vec3 q){return fract(sin(dot(floor(q),vec3(12.9898,78.233,37.719)))*43758.5453);}
// Bruit doux (interpolé) pour la peau et le sang : pas de damier.
float vnoise(vec3 q){
	vec3 i=floor(q);vec3 f=fract(q);f=f*f*(3.-2.*f);
	float a=mix(cell(i),cell(i+vec3(1,0,0)),f.x),b=mix(cell(i+vec3(0,1,0)),cell(i+vec3(1,1,0)),f.x);
	float c=mix(cell(i+vec3(0,0,1)),cell(i+vec3(1,0,1)),f.x),d=mix(cell(i+vec3(0,1,1)),cell(i+vec3(1,1,1)),f.x);
	return mix(mix(a,b,f.y),mix(c,d,f.y),f.z);
}
void bend(inout vec3 p,inout vec3 n,vec2 origin,float a){
	mat2 r=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
	p.yz=r*(p.yz-origin)+origin;n.yz=r*n.yz;
}
// Gabarit de la créature (Claude Inter, 6 espèces) : rig = (hanche y, genou y, hanche z, genou z),
// head = (pivot y, pivot z, départ de la queue z, ampleur du pas).
uniform vec4 rig = vec4(1.28,1.82,.55,.72);
uniform vec4 head = vec4(1.36,-.62,.75,1.);
// Habitants assis (manoir) : 1 = cuisses à l'horizontale, tibias verticaux.
uniform float sit = 0.0;
// Sang (Claude Inter) : 0 = propre, 1 = couvert. La créature se tache surtout à l'avant (gueule, pattes avant).
uniform float gore = 0.0;
void beast(inout vec3 p,inout vec3 n,float id,float f,float stride,float t,float pose,float panic){
	// Quadrupède : 6-9 cuisses (avant G, avant D, arrière G, arrière D), 10-13 bas des pattes,
	// 1 cou et crâne, 5 queue. Allure en diagonale : avant gauche avec arrière droite.
	float breath=sin(t*1.7);
	stride*=head.w;
	// Gestes anormaux (Claude Inter) : spasme de tout le corps une fois de temps en temps,
	// souffle qui soulève les flancs, nuque qui se tord d'un coup sur le côté puis revient.
	float spasm=step(.94,fract(sin(floor(t*1.6)*91.7)*437.58))*(1.-stride*.6);
	p.x+=spasm*(.018+.03*float(id>=6.))*sin(t*61.+p.y*9.+id);
	if(id==0.) p.x*=1.+.05*max(breath,0.)*(1.-stride*.5);
	if(id>=6. && id<=13.){
		float leg=id>=10.?id-10.:id-6.;
		bool front=leg<2.;
		float ph=(leg==0.||leg==3.)?0.:3.14159;
		float hz=front?-rig.z:rig.z;
		float kz=front?-rig.w:rig.w;
		float fidget=.05*sin(t*(1.3+leg*.37)+leg*2.1)*(1.-stride);
		if(id>=10.) bend(p,n,vec2(rig.y,kz),.55*stride*max(cos(f+ph),0.)+fidget);
		bend(p,n,vec2(rig.x,hz),.42*stride*sin(f+ph)+fidget*.6);
	}else if(id==1.){
		// Tête : tressautements irréguliers, se relève quand un pouvoir est lancé.
		float jerk=step(.86,sin(t*1.13)*sin(t*.71))*sin(t*31.);
		float reach=max(head.y-p.z,0.);
		p.x+=reach*(.10*jerk+.05*sin(t*.9));
		bend(p,n,head.xy,.035*breath+.55*pose+.30*panic-.12*stride+.08*jerk);
		float snap=smoothstep(.90,.975,sin(t*.61)*sin(t*.23+1.7));
		float roll=snap*.95*sign(sin(t*.07+.4))+spasm*.25*sin(t*47.);
		float c=cos(roll),sn=sin(roll);
		vec2 q=vec2(p.x,p.y-head.x);
		p.xy=vec2(c*q.x-sn*q.y,sn*q.x+c*q.y+head.x);
		n.xy=vec2(c*n.x-sn*n.y,sn*n.x+c*n.y);
	}else if(id==5.){
		float tail=max(p.z-head.z,0.);
		p.x+=sin(t*2.6-tail*3.)*.22*tail;
		p.y+=sin(t*1.9-tail*2.)*.06*tail;
	}
	if(id<6.) p.y+=.012*breath+.03*stride*cos(f*2.);
}
void vertex(){
	rest=VERTEX;
	float id=floor(UV.x+.1);
	float k=other;
	float f=motion.x;
	float stride=motion.y;
	float breath=sin(motion.z*2.3);
	float panic=motion.w;
	float pose=state.x;
	float g=state.y;
	float side=mod(id,2.)<.5?-1.:1.;
	float w=side*sin(f)*stride;
	if(k>.5){
		beast(VERTEX,NORMAL,id,f,stride,motion.z,pose,panic);
	}else if(id>=6. && id<=9.){
		if(id>=8.) bend(VERTEX,NORMAL,vec2(.47+.09*k,-.025),-.58*stride*max(side*cos(f),0.)-1.5708*sit);
		bend(VERTEX,NORMAL,vec2(.87+.17*k,0.),.53*w+1.5708*sit);
	}else{
		if(id>=2. && id<=5.){
			if(id>=4.) bend(VERTEX,NORMAL,vec2(1.09,0.),.18+.22*stride+1.02*panic+.15*pose);
			bend(VERTEX,NORMAL,vec2(1.38+.22*k,0.),-.31*w+.56*panic+.87*pose+.035*breath);
			VERTEX.x+=side*pose*k*.37*max(1.58-VERTEX.y,0.);
		}
		if(id==1.) bend(VERTEX,NORMAL,vec2(1.48+.17*k,0.),.032*breath+.30*pose+.18*panic);
		bend(VERTEX,NORMAL,vec2(.90+.16*k,0.),-.09*stride+.13*panic);
		VERTEX.y+=.009*breath+.019*stride*cos(f*2.);
	}
	VERTEX.xz*=g;
	VERTEX.y*=mix(.68,1.,g);
}
void fragment(){
	ALBEDO=COLOR.rgb;
	ROUGHNESS=.87;
	EMISSION=COLOR.rgb*(UV.y*(1.45+1.8*other)+state.z*.55+.055);
	if(other>.5){
		if(UV.y<.5){
			float n1=vnoise(rest*11.)*.45+vnoise(rest*3.3)*.55;
			float vein=smoothstep(.93,.99,1.-abs(vnoise(rest*5.5+7.)*2.-1.));
			ALBEDO*=mix(.58,1.1,n1);
			ALBEDO=mix(ALBEDO,vec3(.17,.03,.05),vein*.6);
			ROUGHNESS=mix(.5,.9,n1);
			SPECULAR=.45;
			float rim=pow(1.-abs(dot(NORMAL,VIEW)),3.);
			EMISSION+=vec3(.07,.12,.11)*rim;
		}else{
			// Les yeux : braises qui vacillent, s'éteignent presque, se rallument.
			float fl=.55+.6*cell(vec3(floor(TIME*7.),rest.y*40.,3.));
			EMISSION*=fl;
		}
	}
	if(gore>.001){
		float zone=other>.5?clamp(.35-rest.z*.55,0.,1.):clamp(.25+rest.y*.35,0.,1.);
		float m=vnoise(rest*8.)*.6+vnoise(rest*2.4+3.)*.4;
		float t=1.-gore*zone*.95;
		float wet=smoothstep(t,t+.07,m);
		ALBEDO=mix(ALBEDO,vec3(.26,.008,.018),wet);
		ROUGHNESS=mix(ROUGHNESS,.22,wet);
		EMISSION*=1.-.85*wet;
	}
	if(dissolve>.001){
		// Cellules de 11 cm mêlées à la hauteur : la forme part en écailles, du bas (ou du haut) vers l'autre bout.
		float h=clamp(rest.y/2.4,0.,1.);
		float m=cell(rest*9.)*.45+mix(h,1.-h,rise)*.55;
		float d=dissolve*1.16-.08;
		if(m<d) discard;
		float edge=1.-smoothstep(0.,.13,m-d);
		ALBEDO=mix(ALBEDO,edge_color,edge*.85);
		EMISSION=mix(EMISSION,edge_color*2.2,edge);
	}
}
"""

func _ready():
	if shader == null:
		shader = Shader.new()
		shader.code = SHADER_CODE
	clock = variant * 3.91
	prev = global_position
	blend = float(monster)
	_was = monster
	_prev_yaw = rotation.y
	_add(false)
	if variant == 0 or monster:
		_add(true)
	_draw_pose()

## Les six créatures (choix de Julien du 2026-12-06) : silhouette, gabarit d'animation et caractère de chasse.
## speed : vitesse ; noise : portée du bruit des pas ; scare : rayon d'Effrayer ; reach : portée d'attaque.
const SPECIES = [
	{"name": "L'Écho du déversoir", "rig": Vector4(1.28, 1.82, .55, .72), "head": Vector4(1.36, -.62, .75, 1.),
		"mouth": Vector3(0, .88, -1.61), "speed": 1.0, "noise": 1.0, "scare": 7.0, "reach": 1.9,
		"text": "Crâne de cerf noyé, six yeux, côtes ouvertes. Équilibrée en tout."},
	{"name": "La Tisseuse", "rig": Vector4(1.45, 2.55, .30, .50), "head": Vector4(1.55, -.35, .35, .8),
		"mouth": Vector3(0, 2.56, -.85), "speed": 0.9, "noise": 0.5, "scare": 6.0, "reach": 2.5,
		"text": "Un buste de femme cousu sur quatre pattes d'araignée. Presque muette, longue allonge."},
	{"name": "Le Pendu", "rig": Vector4(1.0, 1.45, .70, .90), "head": Vector4(1.05, -.80, .80, .9),
		"mouth": Vector3(0, .56, -1.12), "speed": 0.8, "noise": 0.6, "scare": 10.0, "reach": 1.9,
		"text": "Il rampe sur ses bras, la nuque brisée, la tête qui pend sous lui. Sa terreur porte loin."},
	{"name": "La Gorge", "rig": Vector4(.85, .50, .75, .85), "head": Vector4(1.85, -.75, .90, .6),
		"mouth": Vector3(0, 1.1, -1.08), "speed": 0.75, "noise": 1.4, "scare": 8.0, "reach": 2.3,
		"text": "Un ventre gonflé fendu d'une bouche verticale. Lente et bruyante, mais rien ne lui échappe."},
	{"name": "L'Écorché", "rig": Vector4(1.5, 1.0, .75, .60), "head": Vector4(1.6, -.85, .80, 1.2),
		"mouth": Vector3(0, 1.45, -1.62), "speed": 1.35, "noise": 1.2, "scare": 5.0, "reach": 1.9,
		"text": "Un loup sans peau, muscles à vif, mâchoire décrochée. Le plus rapide, et on l'entend venir."},
	{"name": "La Mère-Corbeau", "rig": Vector4(1.15, 1.75, .45, .75), "head": Vector4(2.0, -.50, .55, .9),
		"mouth": Vector3(0, 1.92, -1.2), "speed": 1.1, "noise": 0.8, "scare": 9.0, "reach": 2.0,
		"text": "Plumes en lambeaux, ailes en béquilles, bec d'os et grappe d'yeux. Furtive et effrayante."},
	{"name": "La Mariée", "rig": Vector4(1.1, 1.65, .55, .75), "head": Vector4(1.0, -.70, .70, .95),
		"mouth": Vector3(0, .56, -1.06), "speed": 1.05, "noise": 0.35, "scare": 9.0, "reach": 2.0,
		"text": "Noyée le soir de ses noces. Elle marche à l'envers, cambrée, la tête pendue, et sourit jusqu'aux oreilles. Presque silencieuse."},
	{"name": "Le Sans-Visage", "rig": Vector4(1.35, 2.25, .50, .70), "head": Vector4(1.45, -.72, .70, 1.1),
		"mouth": Vector3(0, 1.54, -1.36), "speed": 1.2, "noise": 0.9, "scare": 11.0, "reach": 2.6,
		"text": "Trop grand, trop maigre, des bras plus longs que lui. Sa tête lisse s'ouvre en quatre lèvres de dents. La pire des terreurs."},
]

## Corps sculptés (kit/beasts/<nom>.gd), un par espèce. Fichier absent : l'ancien rendu reste en place.
const BEASTS = ["echo", "tisseuse", "pendu", "gorge", "ecorche", "corbeau_mere", "mariee", "sans_visage"]
var creature: Node3D

func _sculpted(node: MeshInstance3D) -> bool:
	## Fabrique : le corps sculpté vit sous forms[1], qui ne garde que l'échelle, la visibilité et les réglages de mue.
	var path = "res://kit/beasts/%s" % BEASTS[species]
	if not (ResourceLoader.exists(path + ".gd") and ResourceLoader.exists(path + ".glb")): return false
	creature = load(path + ".gd").new()
	node.add_child(creature)
	node.layers = 0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return true

## Gueule ouverte (Effrayer).
func cry():
	accent = maxf(accent, .6)
	if creature: creature.cry()

func set_species(k: int) -> void:
	## Change de créature : la forme bestiale est reconstruite (maillage mis en cache par espèce).
	k = posmod(k, SPECIES.size())
	if k == species and forms.size() > 1:
		return
	species = k
	if forms.size() > 1:
		var old = forms[1]
		forms.remove_at(1)
		creature = null
		old.queue_free()
		_add(true)
		_draw_pose()

func _add(beast:bool):
	var key = -1 - species if beast else variant % 8
	var node = MeshInstance3D.new()
	var sculpted = beast and _sculpted(node)
	if not sculpted and not cache.has(key):
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_build(beast)
		cache[key] = st.commit()
		st = null
	if not sculpted: node.mesh = cache[key]
	node.extra_cull_margin = 1.4
	var mat = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("other",float(beast))
	if beast:
		mat.set_shader_parameter("rig",SPECIES[species]["rig"])
		mat.set_shader_parameter("head",SPECIES[species]["head"])
	node.material_override = mat
	forms.append(node)
	add_child(node)
	if sculpted: node.mesh = creature.find_children("*", "MeshInstance3D", true, false)[0].mesh
	if beast:
		_miasma(node)
		if sculpted:   # brume rasante et légère : elle ne doit pas masquer le corps
			_mist.position.y = .2
			_mist.color = Color(1, 1, 1, .35)

## Brume noire qui suinte de la créature et traîne derrière elle ; sang qui goutte de sa gueule
## quand elle a tué (Claude Inter, demande de Julien : « des monstres plus effrayants »).
var _mist: CPUParticles3D
var _drip: CPUParticles3D
static var _mist_mat: StandardMaterial3D
static var _drip_mat: StandardMaterial3D

func _miasma(node: Node3D) -> void:
	if _mist_mat == null:
		_mist_mat = StandardMaterial3D.new()
		_mist_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mist_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_mist_mat.vertex_color_use_as_albedo = true
		_mist_mat.disable_receive_shadows = true
		var soft := GradientTexture2D.new()
		soft.fill = GradientTexture2D.FILL_RADIAL
		soft.fill_from = Vector2(.5, .5)
		soft.fill_to = Vector2(1., .5)
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 1))
		fade.set_color(1, Color(1, 1, 1, 0))
		soft.gradient = fade
		soft.width = 64
		soft.height = 64
		_mist_mat.albedo_texture = soft
		_drip_mat = StandardMaterial3D.new()
		_drip_mat.albedo_color = Color("5a0509")
		_drip_mat.roughness = 0.15
	var hip: float = SPECIES[species]["rig"].x
	_mist = CPUParticles3D.new()
	_mist.amount = 14
	_mist.lifetime = 2.6
	_mist.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(.7, .7)
	q.material = _mist_mat
	_mist.mesh = q
	_mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_mist.emission_box_extents = Vector3(.35, .25, .7)
	_mist.position = Vector3(0, hip * .85, 0)
	_mist.direction = Vector3.UP
	_mist.spread = 40.0
	_mist.initial_velocity_min = .05
	_mist.initial_velocity_max = .25
	_mist.gravity = Vector3(0, .12, 0)
	_mist.scale_amount_min = .6
	_mist.scale_amount_max = 1.5
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0, 0, 0, 0))
	ramp.set_color(1, Color(0, 0, 0, 0))
	ramp.add_point(.3, Color(.02, .015, .02, .5))
	ramp.add_point(.7, Color(.03, .02, .03, .28))
	_mist.color_ramp = ramp
	_mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(_mist)
	_drip = CPUParticles3D.new()
	_drip.amount = 10
	_drip.lifetime = .8
	_drip.local_coords = false
	var b := BoxMesh.new()
	b.size = Vector3(.025, .05, .025)
	b.material = _drip_mat
	_drip.mesh = b
	_drip.position = SPECIES[species]["mouth"]
	_drip.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_drip.emission_sphere_radius = .08
	_drip.direction = Vector3.DOWN
	_drip.initial_velocity_min = 0.0
	_drip.initial_velocity_max = .4
	_drip.gravity = Vector3(0, -9.8, 0)
	_drip.emitting = false
	_drip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(_drip)

func pulse():
	accent = 1.0
	if creature: creature.strike()

func bloody(amount: float) -> void:
	gore = clampf(amount, 0.0, 1.0)
	for f in forms:
		(f.material_override as ShaderMaterial).set_shader_parameter("gore", gore)
	if creature: creature.set_fx(gore, 0.0 if monster else 1.0, .2, .6)

func _process(dt):
	var diff = global_position - prev
	prev = global_position
	diff.y = 0
	speed = lerpf(speed, minf(8., diff.length()/maxf(dt,0.001)),1.-exp(-13.*dt))
	var before = phase
	phase = fmod(phase + dt * (3.+speed*1.9),TAU)
	clock += dt
	accent = move_toward(accent,0.,dt*1.55)
	if monster and forms.size()==1: _add(true)
	_age += dt
	if monster != _was:
		_was = monster
		if _age > .5: _start_morph()
	if morph >= 0.:
		morph += dt
		blend = smoothstep(.18,.70,morph/MORPH_TIME)
		if not monster: blend = 1.-blend
		if morph >= MORPH_TIME: morph = -1.
	else:
		blend = float(monster)
	_body_motion(dt)
	if dust: _steps(before)
	_draw_pose()
	if creature and forms[1].visible: creature.animate(dt,speed,phase,clock,fright,lean,bank)

func _start_morph():
	morph = 0.
	if not morph_fx or not is_inside_tree(): return
	var fx = TransformFX.new()
	fx.color = TransformFX.TO_BEAST if monster else TransformFX.TO_HUMAN
	add_child(fx)
	fx.global_position = global_position

## Penché vers l'avant à l'accélération et en course, couché dans les virages.
func _body_motion(dt):
	var accel = (speed-_prev_speed)/maxf(dt,.001)
	_prev_speed = speed
	var turn = wrapf(rotation.y-_prev_yaw,-PI,PI)/maxf(dt,.001)
	_prev_yaw = rotation.y
	var k = .55 if monster else 1.
	var want_lean = clampf(-(speed*.022+clampf(accel,-12.,12.)*.012)*k,-.26,.12)
	var want_bank = clampf(turn*speed*.011*k,-.24,.24)
	lean = lerpf(lean,want_lean,1.-exp(-8.*dt))
	bank = lerpf(bank,want_bank,1.-exp(-6.*dt))

## Une bouffée de poussière à chaque pose de pied (deux par cycle).
func _steps(before):
	if speed < 1.3: return
	var step = int(floor(phase/PI))
	var was = int(floor(before/PI))
	if step == was: return
	if _feet.is_empty():
		for i in 2: _feet.append(_dust_emitter())
	var e = _feet[step%2]
	var side = -1. if step%2==0 else 1.
	e.global_position = to_global(Vector3(side*(.45 if monster else .12),.04,-.15 if monster else 0.))
	e.amount = 10 if speed > 4. else 6
	e.restart()
	_last_step += 1

func _dust_emitter() -> CPUParticles3D:
	var e = CPUParticles3D.new()
	var m = SphereMesh.new()
	m.radius = .06
	m.height = .09
	m.radial_segments = 5
	m.rings = 2
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	m.material = mat
	e.mesh = m
	e.one_shot = true
	e.emitting = false
	e.explosiveness = .9
	e.lifetime = .55
	e.local_coords = false
	e.top_level = true
	e.direction = Vector3.UP
	e.spread = 70.
	e.initial_velocity_min = .4
	e.initial_velocity_max = 1.1
	e.gravity = Vector3(0,-.6,0)
	e.damping_min = 1.
	e.damping_max = 2.
	e.scale_amount_min = .6
	e.scale_amount_max = 1.5
	var g = Gradient.new()
	g.set_color(0,Color(.62,.55,.45,.55))
	g.set_color(1,Color(.62,.55,.45,0.))
	e.color_ramp = g
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(e)
	return e

func _draw_pose():
	var t = morph/MORPH_TIME if morph >= 0. else 1.
	# Anticipation : le corps se ramasse et tremble ; après l'échange, la nouvelle forme se déploie en dépassant.
	var squash = 1.-.16*sin(PI*clampf(t/.24,0.,1.)) if t < .24 else 1.
	var settle = 1.+.10*sin(PI*clampf((t-.55)/.45,0.,1.))*(1.-clampf((t-.55)/.45,0.,1.)) if t > .55 and t < 1. else 1.
	var shiver = .025*sin(clock*71.)*clampf(1.-absf(t-.3)/.3,0.,1.) if morph >= 0. else 0.
	var edge = Color("6fd6c2") if monster else Color("ffc06a")
	# Le corps se charge de lumière pendant l'anticipation, juste avant l'éclat.
	var charge = 1.6*sin(PI*clampf(t/.36,0.,1.)) if morph >= 0. and t < .36 else 0.
	for i in forms.size():
		var mine = (i==1) == monster
		var d
		if morph < 0.:
			d = 0. if mine else 1.
		else:
			var swap = smoothstep(.18,.70,t)
			d = 1.-swap if mine else swap
		forms[i].visible = d < .995
		if not forms[i].visible: continue
		var sc = squash*(settle if mine else 1.)
		forms[i].scale = Vector3(sc*(2.-squash),sc,sc*(2.-squash)) if squash < 1. else Vector3.ONE*sc
		forms[i].rotation = Vector3(lean,0.,bank)
		forms[i].position = Vector3(shiver,0.,0.)
		if i == 1 and creature:
			forms[i].rotation = Vector3.ZERO   # l'être se penche lui-même, appuis plantés
			creature.set_fx(gore,d,.2,.6+charge)
			if morph >= 0. and creature.has_method("set_edge"): creature.set_edge(edge)
		var mat = forms[i].material_override as ShaderMaterial
		mat.set_shader_parameter("motion",Vector4(phase,clampf(speed/3.4,0,1.2),clock,clampf(fright,0,1)))
		mat.set_shader_parameter("state",Vector3(sin(PI*accent),1.,maxf(sin(PI*blend),charge)))
		mat.set_shader_parameter("dissolve",d)
		mat.set_shader_parameter("sit",sitting)
		mat.set_shader_parameter("gore",gore)
		mat.set_shader_parameter("rise",1. if mine else 0.)
		mat.set_shader_parameter("edge_color",Vector3(edge.r,edge.g,edge.b))
	if _mist and is_instance_valid(_mist):
		var shown: bool = forms.size() > 1 and forms[1].visible and monster
		_mist.emitting = shown
		_drip.emitting = shown and gore > .15

func p(x:float,y:float,z:float=0.) -> Vector3:
	return Vector3(x,y,z)

# Capped tapered segments with flat facets, optional flattened profile.
func rod(a:Vector3,b:Vector3,r:float,t:float,c:String,n:int=7,flat:float=1.):
	if xf != Transform3D.IDENTITY:
		var k=xf.basis.get_scale().x
		a=xf*a; b=xf*b; r*=k; t*=k
	var arm = (b-a).normalized()
	var u = arm.cross(Vector3.FORWARD if abs(arm.z)<.92 else Vector3.UP).normalized()
	var v = arm.cross(u)*flat
	var glow = c.begins_with("*")
	var tint = Color(c.trim_prefix("*"))
	st.set_uv(Vector2(bone, float(glow)))
	for j in n:
		var h = TAU*j/n
		var l = TAU*(j+1)/n
		var d = u*cos(h)+v*sin(h)
		var e = u*cos(l)+v*sin(l)
		var a0=a+r*d
		var a1=a+r*e
		var b0=b+t*d
		var b1=b+t*e
		st.set_color(tint.darkened(.048*(j%3)))
		tri(a0,a1,b1)
		tri(a0,b1,b0)
		tri(a,a1,a0)
		tri(b,b0,b1)

func tri(a:Vector3,b:Vector3,c:Vector3):
	var norm=(b-a).cross(c-a)
	if norm.length_squared()<1.e-14: return
	st.set_normal(norm.normalized())
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)

func band(y:float,top:float,r:float,t:float,c:String,z:float=0.,flat:float=.78):
	rod(p(0,y,z),p(0,top,z),r,t,c,10,flat)

func _build(k:bool):
	if k:
		_build_beast()
		return
	var coat = COATS[variant%8]
	var skin = SKINS[variant%4]
	var hair = HAIRS[variant%4]
	var hip = 1.04 if k else .87
	var sh = 1.60 if k else 1.38
	bone=0
	band(hip-.15,hip+.18,.19,.125,BARK if k else coat)
	band(hip+.16,sh,.125,.245,BARK if k else coat)
	band(sh,sh+.09,.245,.09,RIDGE if k else coat)
	band(sh+.06,sh+.22,.065,.067,BARK if k else skin)
	if not k:
		band(.74,.755,.19,.185,GOLD)
		band(.96,1.01,.16,.15,DARK)
		band(1.39,1.50,.185,.131,"b75038")
		band(1.48,1.51,.14,.128,"ed985a")
		rod(p(-.09,1.41,.115),p(-.16,.96,.13),.048,.035,"c76144",5,.35)
		# Leather map case and diagonal strap on the player's back.
		rod(p(.16,1.40,.13),p(-.11,.96,.13),.019,.022,"775041")
		rod(p(.09,1.02,.14),p(.09,1.22,.17),.094,.102,"684236",6,.58)
		rod(p(.09,1.16,.22),p(.09,1.20,.22),.019,.020,GOLD)
	else:
		for j in 14:
			var h=TAU*j/14
			rod(p(.22*sin(h),1.62,.14*cos(h)),p(.33*sin(h),1.19+.15*sin(7.1*j),.17*cos(h)),.076,.002,RIDGE if j%3==0 else BARK,5,.58)
		for j in 13:
			var h=TAU*j/13
			var l=TAU*(j+1)/13
			rod(p(.081*sin(h),1.53+.10*cos(h),.207),p(.081*sin(l),1.53+.10*cos(l),.207),.008,.008,LITE,4)
	for i in 2:
		var s=i*2.-1.
		var x=.10*s
		var knee=p(x,.56 if k else .47,-.025)
		var heel=p(x,.083,.025)
		bone=6+i
		rod(p(x,hip),knee,.085,.059,BARK if k else DARK)
		bone=8+i
		rod(knee,heel,.062,.035,DARK)
		rod(heel,p(x,.045,-.164),.057,.044,DARK)
		if not k: rod(p(x,.29),p(x,.32),.057,.058,"8e6a51")
		var elbow=p(s*(.42 if k else .255),1.085,.015)
		var wrist=p(s*(.50 if k else .25),.565 if k else .835,-.045)
		bone=2+i
		rod(p(.19*s,sh),elbow,.088,.054,BARK if k else coat)
		bone=4+i
		rod(elbow,wrist,.064,.036,RIDGE if k else coat)
		rod(wrist,wrist+p(0,-.113),.047,.036,BARK if k else skin)
		if k:
			for j in 4:
				var a=wrist+p(.014*s*j,-.075,.025*j-.05)
				var b=a+p(.035*s,-.117-.018*j,-.013)
				rod(a,b,.014,.009,BONE,4)
				rod(b,b+p(-.025*s,-.068,-.041),.010,.001,RIDGE,4)
	bone=1
	if k:
		band(1.68,1.96,.054,.167,BARK,-.05)
		band(1.96,2.09,.167,.085,RIDGE,-.05)
		for s in [-1.,1.]:
			rod(p(.017*s,1.73,-.20),p(.086*s,1.988,-.145),.033,.097,BONE,8,.53)
			rod(p(.086*s,1.98,-.145),p(.175*s,2.12,-.074),.095,.001,BONE,8,.53)
			rod(p(.05*s,1.916,-.20),p(.119*s,1.968,-.20),.027,.026,DARK)
			rod(p(.078*s,1.928,-.232),p(.085*s,1.955,-.227),.010,.009,LITE)
			var fork=p(.26*s,2.22,.065)
			var tip=p(.365*s,2.39+.055*s,.10)
			rod(p(.083*s,2.00),fork,.053,.034,BARK)
			rod(fork,tip,.037,.019,RIDGE)
			rod(tip,tip+p(-.03*s,.165),.019,.001,BONE)
			rod(fork,p(.195*s,2.415,.032),.024,.001,BONE)
			rod(tip,p(.47*s,2.49,.17),.018,.001,RIDGE)
	else:
		band(1.50,1.60,.071,.106,skin,-.02,1.)
		band(1.60,1.725,.106,.099,skin,-.02,1.)
		band(1.68,1.78,.115,.070,hair,0.,1.)
		band(1.55,1.71,.084,.099,hair,.046,.78)
		for s in [-1.,1.]:
			rod(p(.033*s,1.625,-.123),p(.063*s,1.628,-.112),.006,.006,DARK)
			rod(p(.031*s,1.649,-.12),p(.071*s,1.649,-.10),.008,.005,hair)
		rod(p(0,1.632,-.116),p(0,1.595,-.145),.013,.017,skin)
		if variant%3==0:
			band(1.70,1.716,.181,.193,DARK,0.,1.)
			band(1.715,1.834,.117,.087,"574354",0.,1.)
			band(1.732,1.75,.117,.115,GOLD,0.,1.)
		elif variant%3==1:
			band(1.69,1.732,.120,.124,coat,0.,1.)
			band(1.732,1.825,.115,.035,coat,0.,1.)

const VOID = "120f14"
const EYE = "*ff3a1a"
## Lueur rouge au fond des gueules, visible dans le noir.
const THROAT = "*8a120c"

func _build_beast():
	match species:
		1: return _build_weaver()
		2: return _build_hanged()
		3: return _build_maw()
		4: return _build_flayed()
		5: return _build_crow()
		6: return _build_bride()
		7: return _build_faceless()
	_build_echo()

func _build_echo():
	## Silhouette lisible de loin : masse sombre basse, genoux pointus au-dessus du dos, crâne pâle en avant.
	bone=0
	rod(p(0,1.36,-.80),p(0,1.33,-.32),.22,.34,BARK,9,.85)
	rod(p(0,1.33,-.32),p(0,1.24,.30),.34,.14,BARK,9,.85)
	rod(p(0,1.24,.30),p(0,1.27,.62),.14,.24,BARK,9,.85)
	rod(p(0,1.27,.62),p(0,1.22,.86),.24,.08,BARK,9,.85)
	# Côtes saillantes, ouvertes sous le ventre.
	for j in 6:
		var z=-.62+.14*j
		for s in [-1.,1.]:
			var a=p(.05*s,1.47,z)
			var b=p(.37*s,1.26,z+.03)
			var c=p(.27*s,1.00,z+.07)
			rod(a,b,.024,.022,BONE,5)
			rod(b,c,.022,.014,BONE,5)
			rod(c,p(.07*s,.99,z+.10),.014,.004,BONE,4)
	# Échine en échardes de bois.
	for j in 10:
		var z=-.74+.17*j
		var y=1.42-.04*abs(j-4)
		rod(p(0,y,z),p(.03*sin(j*2.7),y+.16+.10*abs(sin(j*1.9)),z+.13),.05,.002,BONE if j%3==0 else RIDGE,5,.6)
	# Visages noyés qui poussent sous la peau des flancs ; entrailles sous les côtes ouvertes.
	for s in [-1.,1.]:
		_face(p(.30*s,1.28,.02),p(s,-.15,.1),1.15,"a89c8c")
	_guts(p(0,1.02,-.25),6,.55,1.)
	# Filaments d'algues qui pendent du ventre.
	for j in 8:
		var z=-.5+.15*j
		var s=1. if j%2 else -1.
		rod(p(.09*s,1.08,z),p(.11*s,.80-.12*abs(sin(j*3.1)),z+.06),.013,.001,DARK,4)
	for i in 4:
		var front=i<2
		var s=-1. if i%2==0 else 1.
		var hz=-.55 if front else .55
		var dz=-1. if front else 1.
		var hip=p(.20*s,1.28,hz)
		var knee=p(.62*s,1.82,hz+.17*dz)
		var ankle=p(.70*s,.42,hz+.30*dz)
		var foot=p(.64*s,.05,hz+.22*dz)
		bone=6+i
		rod(hip,knee,.11,.065,BARK,7)
		rod(knee,knee+p(.04*s,.13,.02*dz),.05,.001,BONE,5)
		bone=10+i
		rod(knee,ankle,.065,.036,DARK,6)
		rod(ankle,foot,.036,.026,DARK,6)
		# Trois doigts osseux trop longs posés à plat.
		for j in 3:
			var a=(j-1)*.55
			var tip=foot+p(.26*s*sin(a)+.05*s,-.03,-.24*cos(a)*dz*(-1. if front else .6))
			rod(foot,tip,.022,.004,BONE,4)
	bone=1
	# Long cou de vertèbres qui descend vers l'avant.
	var neck=[p(0,1.40,-.70),p(0,1.36,-.88),p(0,1.28,-1.04),p(0,1.18,-1.18)]
	for j in 3:
		rod(neck[j],neck[j+1],.10-.012*j,.085-.012*j,BARK,7)
		rod(neck[j]+p(0,.07,0),neck[j]+p(0,.17,.03),.035,.001,RIDGE,4)
	# Crâne pâle allongé, museau vers le bas, agrandi de 35 % autour de la base du cou.
	var base=p(0,1.18,-1.18)
	xf=Transform3D(Basis().scaled(Vector3.ONE*1.35),base-base*1.35)
	rod(p(0,1.20,-1.12),p(0,1.17,-1.24),.10,.15,BONE,9,.8)
	rod(p(0,1.17,-1.24),p(0,1.07,-1.58),.15,.06,BONE,9,.65)
	# Gueule ouverte : intérieur noir, mâchoire pendante, dents fines.
	rod(p(0,1.06,-1.24),p(0,.96,-1.50),.08,.03,VOID,7,.7)
	rod(p(0,1.03,-1.27),p(0,.98,-1.42),.045,.02,THROAT,6)
	rod(p(0,1.03,-1.22),p(0,.86,-1.47),.08,.03,BONE,7,.55)
	for j in 6:
		var z=-1.28-.045*j
		for s in [-1.,1.]:
			rod(p(.045*s,1.06-.012*j,z),p(.042*s,.98-.012*j,z-.01),.011,.001,BONE,4)
			rod(p(.040*s,.92-.01*j,z+.01),p(.038*s,.99-.01*j,z),.009,.001,BONE,4)
	# Six yeux en deux rangées, de taille inégale.
	for j in 3:
		for s in [-1.,1.]:
			var c=p((.148-.028*j)*s,1.19-.035*j,-1.27-.08*j)
			rod(c,c+p(.02*s,0,-.004),.036-.006*j,.028-.005*j,VOID,6)
			rod(c+p(.012*s,0,-.01),c+p(.03*s,0,-.014),.022-.004*j,.017-.003*j,EYE,6)
	xf=Transform3D.IDENTITY
	# Bois de cerf noyés, asymétriques.
	for s in [-1.,1.]:
		var fork=p(.24*s,1.52,-1.02)
		var tip=p(.40*s,1.78+.08*s,-.92)
		rod(p(.07*s,1.27,-1.14),fork,.045,.03,BARK)
		rod(fork,tip,.03,.012,RIDGE)
		rod(tip,tip+p(.06*s,.16,.05),.012,.001,BONE)
		rod(fork,p(.15*s,1.74,-1.10),.02,.001,BONE)
		rod(tip,p(.55*s,1.82,-.80),.014,.001,RIDGE)
	bone=5
	# Queue-fouet qui traîne presque au sol.
	var tail=[p(0,1.22,.80),p(0,1.08,1.18),p(0,.82,1.55),p(0,.55,1.92),p(0,.36,2.30)]
	for j in 4:
		rod(tail[j],tail[j+1],.07-.015*j,.055-.015*j,BARK,6)
		rod(tail[j]+p(0,.05,.1),tail[j]+p(0,.14,.2),.02,.001,BONE,4)

# --- Les cinq autres créatures (Claude Inter, 2026-12-06) ------------------------------------
# Mêmes os que l'Écho (0 corps, 1 tête, 5 queue, 6-9 cuisses, 10-13 bas des pattes) ; chaque
# espèce place hanches et genoux sur son gabarit SPECIES[k]["rig"] pour que le shader plie juste.

const FLESH = "b5917e"
const VEIN = "5a2f3a"
const RAW = "6e1a1c"
const SINEW = "c9b7a0"
const PALE = "d6d0c4"
const ASH = "7d8a93"
const RAG = "2b2d33"
const PITCH = "15151c"
const PLUME = "262632"
const HAIR_BLACK = "0d0c10"

func _leg(i:int,hip:Vector3,knee:Vector3,ankle:Vector3,foot:Vector3,r:Array,up:String,low:String,claws:=3,claw_len:=.22,claw_col:=BONE):
	bone=6+i
	rod(hip,knee,r[0],r[1],up,7)
	bone=10+i
	rod(knee,ankle,r[1],r[2],low,6)
	rod(ankle,foot,r[2],r[3],low,6)
	var s=signf(foot.x) if absf(foot.x)>.001 else 1.
	var dz=-1. if foot.z<0 else 1.
	for j in claws:
		var a=(j-(claws-1)*.5)*.5
		rod(foot,foot+p(claw_len*s*sin(a)*.8+.03*s,-.03,-claw_len*cos(a)*(1. if dz<0 else -.5)),r[3]*.8,.003,claw_col,4)

func _eyes(c:Vector3,n:int,spread:float,size:float,seed_k:float,glow:=EYE):
	## Grappe d'yeux pâles et lumineux, chacun dans une orbite noire.
	for j in n:
		var a=j*2.399+seed_k
		var rr=spread*sqrt(float(j)/maxf(n,1))
		var e=c+p(cos(a)*rr,sin(a)*rr*.7,-.01*j)
		var sz=size*(.6+.4*absf(sin(j*1.7+seed_k)))
		rod(e,e+p(0,0,-.02),sz*1.4,sz*1.2,VOID,6)
		rod(e+p(0,0,-.015),e+p(0,0,-.03),sz,sz*.8,glow,6)

func _face(c:Vector3,dir:Vector3,k:float,col:=PALE):
	## Visage humain qui pousse sous la chair : ovale pâle, orbites vides, bouche ouverte sur un cri.
	var d=dir.normalized()
	var right=d.cross(Vector3.UP)
	if right.length()<.1: right=Vector3.RIGHT
	right=right.normalized()
	var up=right.cross(d).normalized()
	rod(c+up*.05*k,c+up*.05*k+d*.05*k,.085*k,.075*k,col,9)
	rod(c-up*.06*k,c-up*.06*k+d*.045*k,.075*k,.055*k,col,8)
	rod(c+d*.05*k,c+d*.075*k-up*.02*k,.022*k,.012*k,col,5)
	for s in [-1.,1.]:
		var e=c+right*.035*s*k+up*.045*k+d*.045*k
		rod(e,e+d*.012*k,.024*k,.02*k,VOID,6)
	rod(c-up*.04*k+d*.05*k,c-up*.12*k+d*.045*k,.024*k,.016*k,VOID,6)

func _guts(top:Vector3,n:int,length:float,seed_k:float):
	## Entrailles qui pendent : boyaux luisants, lambeaux, qui oscillent avec le corps.
	for j in n:
		var a=j*2.399+seed_k
		var a0=top+p(.1*cos(a),0,.12*sin(a))
		var l=length*(.55+.45*absf(sin(j*1.9+seed_k)))
		var mid=a0+p(.06*cos(a*1.7),-l*.5,.05)
		var end=a0+p(.03*cos(a*2.3),-l,.08)
		var col=RAW if j%3 else VEIN
		rod(a0,mid,.035,.03,col,5)
		rod(mid,end,.03,.012,col,5)
		if j%2==0:
			rod(end,end+p(0,-.05,0),.04,.001,"3a0306",4)

func _build_weaver():
	## La Tisseuse : céphalothorax bas, abdomen énorme qui oscille, buste de femme pâle dressé à l'avant.
	bone=0
	rod(p(0,1.45,-.40),p(0,1.48,.30),.22,.27,PITCH,9,.8)
	for j in 6:
		var z=-.3+.11*j
		rod(p(0,1.70,z),p(.02*sin(j*2.),1.92,z+.05),.03,.001,BONE,4)
	for i in 4:
		var front=i<2
		var s=-1. if i%2==0 else 1.
		var dz=-1. if front else 1.
		_leg(i,p(.16*s,1.45,.30*dz),p(.95*s,2.55,.50*dz),p(1.45*s,.95,.78*dz),p(1.55*s,.02,.86*dz),[.07,.05,.032,.012],PITCH,RAG,1,.3)
		# Poils raides le long du tibia.
		bone=10+i
		for j in 4:
			var t=.2+.2*j
			var q=p(.95*s,2.55,.50*dz).lerp(p(1.45*s,.95,.78*dz),t)
			rod(q,q+p(.12*s,.05,.04*dz),.012,.001,BONE,3)
	bone=5
	rod(p(0,1.50,.30),p(0,1.62,.85),.26,.58,PITCH,10,.9)
	rod(p(0,1.62,.85),p(0,1.38,1.55),.58,.30,PITCH,10,.9)
	rod(p(0,1.38,1.55),p(0,1.10,1.80),.30,.05,RAG,8)
	# Marques pâles en forme de visage sur l'abdomen.
	for s in [-1.,1.]:
		_face(p(.22*s,2.10,.98),p(.35*s,.9,.25),1.5)
	_face(p(0,1.88,1.42),p(0,.55,1.),1.7)
	for j in 8:
		var a=j*.8
		rod(p(.3*cos(a),1.62+.5*abs(sin(a)),1.0+.25*sin(a*1.7)),p(.38*cos(a),1.75+.6*abs(sin(a)),1.05+.3*sin(a*1.7)),.03,.001,BONE,4)
	bone=1
	# Buste humain cousu : côtes, coutures noires, épaules osseuses.
	rod(p(0,1.50,-.38),p(0,1.95,-.48),.17,.15,PALE,8,.75)
	rod(p(0,1.95,-.48),p(0,2.32,-.55),.15,.19,PALE,8,.7)
	for j in 4:
		rod(p(-.16,1.8+.12*j,-.62),p(.16,1.8+.12*j,-.62),.012,.012,BONE,4)
	rod(p(0,1.55,-.60),p(0,2.30,-.70),.01,.01,VOID,4)
	rod(p(-.32,2.32,-.55),p(.32,2.32,-.55),.07,.07,PALE,6)
	rod(p(0,2.34,-.56),p(0,2.48,-.62),.06,.055,PALE,6)
	# Tête : pas d'yeux, deux coutures, bouche verticale ouverte jusqu'au menton (agrandie de 45 %).
	var nb=p(0,2.46,-.62)
	xf=Transform3D(Basis().scaled(Vector3.ONE*1.45),nb-nb*1.45)
	rod(p(0,2.46,-.62),p(0,2.80,-.70),.13,.11,PALE,9,.85)
	for s in [-1.,1.]:
		rod(p(.03*s,2.67,-.79),p(.08*s,2.66,-.785),.008,.008,VOID,4)
		for j in 3:
			rod(p((.035+.02*j)*s,2.69,-.79),p((.035+.02*j)*s,2.64,-.79),.005,.005,VOID,3)
	rod(p(0,2.62,-.80),p(0,2.44,-.76),.04,.03,VOID,6,.5)
	for j in 5:
		var y=2.6-.035*j
		for s in [-1.,1.]:
			rod(p(.035*s,y,-.81),p(.012*s,y-.01,-.81),.008,.001,BONE,3)
	xf=Transform3D.IDENTITY
	# Longs cheveux noirs qui pendent jusqu'aux genoux des pattes.
	for j in 14:
		var a=-1.4+j*.215
		var top=p(.12*sin(a),2.78,-.70+.10*cos(a))
		rod(top,top+p(.08*sin(a),-.75-.25*abs(sin(j*2.3)),-.12),.02,.004,HAIR_BLACK,3)
	# Quatre bras maigres : deux qui pendent jusqu'au sol, deux levés en crochets.
	for s in [-1.,1.]:
		var sh=p(.32*s,2.30,-.55)
		var el=p(.48*s,1.55,-.85)
		var wr=p(.42*s,.80,-1.05)
		rod(sh,el,.045,.035,PALE,5)
		rod(el,wr,.035,.025,PALE,5)
		for j in 4:
			rod(wr,wr+p((.04*j-.06)*s,-.28,-.05),.01,.002,PALE,3)
		var e2=p(.62*s,2.55,-.62)
		var w2=p(.52*s,2.95,-.95)
		rod(sh,e2,.035,.03,PALE,5)
		rod(e2,w2,.03,.02,PALE,5)
		for j in 3:
			rod(w2,w2+p((.03*j-.03)*s,.05,-.22),.008,.001,BONE,3)

func _build_hanged():
	## Le Pendu : homme décharné qui rampe à quatre pattes, nuque brisée, tête à l'envers sous la poitrine.
	bone=0
	rod(p(0,1.06,-.72),p(0,1.02,.05),.30,.21,ASH,9,.62)
	rod(p(0,1.02,.05),p(0,1.00,.70),.21,.26,RAG,9,.7)
	for s in [-1.,1.]:
		rod(p(.16*s,1.24,-.62),p(.12*s,1.30,-.30),.09,.02,ASH,5,.4)
	for j in 7:
		var z=-.65+.1*j
		for s in [-1.,1.]:
			rod(p(.04*s,1.24,z),p(.29*s,1.0,z+.02),.02,.018,"aab3b8",4)
			rod(p(.29*s,1.0,z+.02),p(.10*s,.80,z+.04),.018,.006,"aab3b8",4)
	for j in 9:
		rod(p(0,1.22,-.7+.17*j),p(0,1.27,-.68+.17*j),.035,.012,BONE,4)
	# Lambeaux de chemise qui pendent.
	for j in 7:
		var z=-.4+.17*j
		var s=1. if j%2 else -1.
		rod(p(.15*s,.95,z),p(.18*s,.55-.15*abs(sin(j*2.1)),z+.05),.04,.005,RAG,4,.4)
	_guts(p(0,.86,-.15),5,.5,2.)
	# Bras trop longs : épaule, coude levé au-dessus du dos, main aux doigts écartés.
	for i in 4:
		var front=i<2
		var s=-1. if i%2==0 else 1.
		var dz=-1. if front else 1.
		if front:
			_leg(i,p(.24*s,1.0,-.70),p(.62*s,1.45,-.90),p(.66*s,.28,-1.12),p(.62*s,.03,-1.22),[.10,.075,.05,.03],ASH,ASH,5,.26,ASH)
		else:
			_leg(i,p(.18*s,1.0,.70),p(.60*s,1.45,.90),p(.58*s,.32,1.18),p(.52*s,.03,1.05),[.13,.08,.05,.04],RAG,ASH,4,.18,ASH)
	bone=1
	# Nuque brisée : le cou plonge sous la poitrine ; tête à l'envers, bouche béante vers le haut.
	rod(p(0,1.05,-.80),p(0,.82,-.94),.07,.06,ASH,6)
	rod(p(0,.82,-.94),p(0,.58,-.96),.06,.06,ASH,6)
	rod(p(0,.62,-.97),p(0,.24,-1.0),.19,.15,ASH,9,.85)
	for s in [-1.,1.]:
		var e=p(.06*s,.36,-1.13)
		rod(e,e+p(0,0,-.02),.04,.035,VOID,6)
		rod(e+p(0,0,-.01),e+p(0,0,-.03),.022,.018,"*b8ffd8",6)
	rod(p(0,.50,-1.12),p(0,.62,-1.08),.06,.04,VOID,7,.6)
	for j in 4:
		for s in [-1.,1.]:
			rod(p((.015+.015*j)*s,.48,-1.13),p((.015+.015*j)*s,.53,-1.13),.006,.001,BONE,3)
	# Cheveux qui traînent par terre.
	for j in 12:
		var a=j*.52
		var top=p(.11*cos(a),.22,-1.0+.08*sin(a))
		rod(top,top+p(.06*cos(a),-.22,.08*sin(a)-.05),.016,.004,HAIR_BLACK,3)
	# Nœud coulant serré au cou.
	for j in 6:
		var a=TAU*j/6.
		var b=TAU*(j+1)/6.
		rod(p(.08*cos(a),.80+.08*sin(a),-.93),p(.08*cos(b),.80+.08*sin(b),-.93),.022,.022,"6b5a3e",4)
	bone=5
	# La corde coupée traîne derrière lui.
	var rope=[p(0,1.08,.62),p(0,1.0,.95),p(0,.7,1.3),p(0,.35,1.65),p(0,.06,2.05),p(0,.04,2.5)]
	for j in 5:
		rod(rope[j],rope[j+1],.025,.025,"6b5a3e",5)

func _build_maw():
	## La Gorge : sac de chair gonflé sur pattes courtes, bouche verticale qui fend tout le ventre.
	bone=0
	rod(p(0,1.25,-1.0),p(0,1.55,-.15),.72,1.0,FLESH,12,.9)
	rod(p(0,1.55,-.15),p(0,1.35,.85),1.0,.55,FLESH,12,.9)
	rod(p(0,1.35,.85),p(0,1.15,1.15),.55,.15,VEIN,10)
	# Veines sombres sur la peau tendue.
	for j in 10:
		var a=j*.62
		var a0=p(.85*cos(a),1.5+.75*sin(a),-.5+.12*j)
		rod(a0,a0+p(.1*cos(a+1.),.15*sin(a+1.),.35),.025,.01,VEIN,4)
	# Plis de graisse en anneaux.
	for j in 5:
		var z=-.7+.35*j
		var rr=[.86,1.0,1.02,.9,.66][j]
		rod(p(0,1.5,z),p(0,1.5,z+.06),rr,rr,VEIN,12,.9)
	# La bouche : fente noire de haut en bas, bordée de dents des deux côtés.
	rod(p(0,.70,-1.03),p(0,1.82,-1.03),.30,.30,VOID,10,.12)
	rod(p(0,.85,-.99),p(0,1.65,-.99),.13,.13,THROAT,8,.2)
	for j in 11:
		var y=.75+.1*j
		var wdt=.28*sin(PI*(j+.5)/11.)
		for s in [-1.,1.]:
			rod(p((wdt+.05)*s,y,-1.04),p(.03*s,y-.04,-1.08),.035,.002,BONE,4)
	rod(p(0,1.25,-1.02),p(0,1.0,-1.25),.09,.02,"5a1f2a",6,.4)
	# Visages de ceux qu'elle a avalés, qui tendent la peau du sac.
	for s in [-1.,1.]:
		_face(p(.93*s,1.42,-.30),p(s,0,-.25),1.8,"d8c0ae")
		_face(p(.70*s,2.02,.35),p(.75*s,.65,0),1.5,"d8c0ae")
	_face(p(0,1.38,1.22),p(0,0,1),1.4,"d8c0ae")
	_guts(p(0,.62,-.6),5,.45,3.)
	# Grappe d'yeux sur le dessus du sac.
	_eyes(p(0,2.30,-.55),14,.36,.026,0.,"*ffd23a")
	_eyes(p(.55,2.0,-.75),6,.16,.022,2.,"*ffd23a")
	_eyes(p(-.55,2.05,-.7),7,.18,.022,4.,"*ffd23a")
	for i in 4:
		var front=i<2
		var s=-1. if i%2==0 else 1.
		var dz=-1. if front else 1.
		_leg(i,p(.62*s,.85,.75*dz),p(.78*s,.50,.85*dz),p(.78*s,.16,.92*dz),p(.80*s,.03,.98*dz),[.2,.17,.13,.1],FLESH,VEIN,4,.14)
	bone=1
	# Petite tête aveugle au bout d'un cou mince, qui pend devant la bouche.
	var neck=[p(0,1.85,-.75),p(0,2.25,-1.0),p(0,2.35,-1.3),p(0,2.15,-1.5)]
	for j in 3:
		rod(neck[j],neck[j+1],.07,.06,FLESH,6)
	rod(p(0,2.15,-1.5),p(0,1.98,-1.62),.13,.09,PALE,8,.8)
	rod(p(0,2.0,-1.66),p(0,1.62,-1.72),.025,.01,"5a1f2a",5)
	for s in [-1.,1.]:
		rod(p(.05*s,2.06,-1.71),p(.06*s,2.04,-1.72),.025,.02,VOID,5)
	bone=5
	# Cordons qui traînent derrière.
	for s in [-1.,0.,1.]:
		var a0=p(.2*s,1.15,1.1)
		rod(a0,p(.3*s,.5,1.5),.05,.04,VEIN,5)
		rod(p(.3*s,.5,1.5),p(.35*s,.04,2.1),.04,.02,VEIN,5)

func _build_flayed():
	## L'Écorché : loup sans peau, muscle à vif, côtes nues, mâchoire décrochée pleine d'aiguilles.
	bone=0
	rod(p(0,1.55,-.85),p(0,1.50,-.10),.24,.27,RAW,9,.8)
	rod(p(0,1.50,-.10),p(0,1.48,.80),.27,.20,RAW,9,.8)
	for j in 7:
		var z=-.7+.13*j
		for s in [-1.,1.]:
			rod(p(.06*s,1.74,z),p(.30*s,1.45,z+.02),.022,.02,BONE,5)
			rod(p(.30*s,1.45,z+.02),p(.12*s,1.22,z+.06),.02,.008,BONE,5)
	for j in 12:
		rod(p(0,1.76,-.85+.15*j),p(0,1.86,-.82+.15*j),.04,.01,BONE,4)
	_guts(p(0,1.26,-.2),8,.7,4.)
	# Tendons pâles tendus le long du corps.
	for s in [-1.,1.]:
		rod(p(.22*s,1.62,-.8),p(.2*s,1.58,.75),.02,.02,SINEW,4)
		rod(p(.2*s,1.35,-.6),p(.18*s,1.32,.6),.015,.015,SINEW,4)
	for i in 4:
		var front=i<2
		var s=-1. if i%2==0 else 1.
		if front:
			_leg(i,p(.22*s,1.5,-.75),p(.30*s,1.0,-.60),p(.30*s,.35,-.82),p(.30*s,.03,-.95),[.12,.07,.045,.035],RAW,RAW,4,.16)
		else:
			_leg(i,p(.22*s,1.5,.75),p(.32*s,1.0,.60),p(.30*s,.42,.95),p(.30*s,.03,.85),[.14,.08,.05,.035],RAW,RAW,4,.16)
		bone=6+i
		rod(p(.22*s,1.5,-.75 if front else .75),p(.30*s,1.0,-.60 if front else .60),.03,.03,SINEW,4)
	bone=1
	var neck=[p(0,1.62,-.85),p(0,1.80,-1.05),p(0,1.92,-1.25)]
	for j in 2:
		rod(neck[j],neck[j+1],.15,.12,RAW,7)
	# Long crâne nu, mâchoire supérieure en avant, mâchoire inférieure pendue grande ouverte.
	rod(p(0,1.95,-1.22),p(0,1.88,-1.40),.14,.15,BONE,9,.8)
	rod(p(0,1.88,-1.40),p(0,1.66,-1.95),.13,.05,BONE,8,.6)
	rod(p(0,1.78,-1.35),p(0,1.15,-1.72),.07,.03,BONE,7,.55)
	rod(p(0,1.80,-1.38),p(0,1.30,-1.72),.06,.02,VOID,6,.5)
	rod(p(0,1.74,-1.42),p(0,1.45,-1.62),.035,.015,THROAT,5)
	for j in 7:
		var t=float(j)/6.
		for s in [-1.,1.]:
			var up=p(.06*s,1.86,-1.45).lerp(p(.04*s,1.67,-1.9),t)
			rod(up,up+p(0,-.16,-.02),.012,.001,BONE,3)
			var lo=p(.05*s,1.72,-1.42).lerp(p(.03*s,1.20,-1.70),t)
			rod(lo,lo+p(0,.12,-.06),.01,.001,BONE,3)
	for s in [-1.,1.]:
		var e=p(.1*s,1.97,-1.42)
		rod(e,e+p(.02*s,0,-.02),.05,.04,VOID,6)
		rod(e+p(.012*s,0,-.015),e+p(.02*s,0,-.025),.016,.012,"*ff2a10",5)
	bone=5
	var tail=[p(0,1.5,.80),p(0,1.35,1.2),p(0,1.05,1.6),p(0,.7,2.0),p(0,.45,2.45)]
	for j in 4:
		rod(tail[j],tail[j+1],.06-.012*j,.05-.012*j,BONE,5)
		rod(tail[j],tail[j]+p(0,.1,.06),.03,.001,BONE,4)

func _build_crow():
	## La Mère-Corbeau : masse voûtée de plumes en lambeaux, ailes repliées en béquilles, bec d'os.
	bone=0
	rod(p(0,1.15,.55),p(0,1.55,-.05),.32,.42,PLUME,9,.85)
	rod(p(0,1.55,-.05),p(0,1.95,-.45),.42,.22,PLUME,9,.85)
	# Plumes en lambeaux qui pendent partout.
	for j in 26:
		var a=j*2.399
		var z=-.4+.04*j
		var top=p(.38*cos(a),1.45+.35*sin(a),z)
		rod(top,top+p(.12*cos(a),-.55-.25*abs(sin(j*1.3)),.08),.06,.004,PITCH if j%3 else PLUME,3,.3)
	for i in 4:
		var front=i<2
		var s=-1. if i%2==0 else 1.
		if front:
			# Aile repliée : poignet haut, appui sur les phalanges, rémiges dressées en arrière.
			_leg(i,p(.35*s,1.15,-.45),p(.85*s,1.75,-.75),p(.95*s,.6,-.95),p(.95*s,.03,-1.02),[.09,.06,.04,.03],PLUME,PITCH,3,.2)
			bone=10+i
			for j in 6:
				var root=p(.85*s,1.75,-.75)
				rod(root,root+p((.15+.05*j)*s,.35+.12*j,.35+.18*j),.04,.004,PITCH if j%2 else PLUME,3,.25)
		else:
			_leg(i,p(.25*s,1.15,.45),p(.40*s,1.75,.75),p(.35*s,.45,.85),p(.32*s,.03,.70),[.1,.05,.03,.025],PITCH,BONE,4,.2)
	bone=0
	_face(p(0,1.55,-.5),p(0,-.15,-1),1.5,"c8beb4")
	bone=1
	rod(p(0,1.95,-.45),p(0,2.10,-.70),.15,.12,PLUME,7)
	# Crâne de corbeau : bec d'os ouvert, grappe d'yeux humains autour des orbites.
	rod(p(0,2.12,-.70),p(0,2.10,-.92),.15,.13,BONE,9,.85)
	rod(p(0,2.12,-.92),p(0,1.92,-1.55),.10,.01,BONE,7,.7)
	rod(p(0,2.0,-.9),p(0,1.75,-1.38),.07,.01,BONE,6,.6)
	rod(p(0,2.04,-.92),p(0,1.86,-1.25),.04,.01,VOID,5)
	_eyes(p(.11,2.16,-.93),4,.06,.024,1.)
	_eyes(p(-.11,2.16,-.93),4,.06,.024,3.)
	for j in 7:
		var a=-1.2+j*.4
		rod(p(.1*sin(a),2.22,-.75),p(.25*sin(a),2.55+.1*cos(a*2.),-.55),.035,.002,PITCH,3,.3)
	bone=5
	for j in 7:
		var a=-.9+j*.3
		rod(p(0,1.15,.55),p(.55*sin(a),.55+.2*cos(a),1.45),.07,.004,PITCH if j%2 else PLUME,3,.25)

const DRESS = "cfc6b4"
const SKIN_DEAD = "a9a49c"

func _build_bride():
	## La Mariée : renversée en pont, ventre vers le ciel, robe de noces pourrie qui pend en lambeaux,
	## tête à l'envers sous les épaules, bouche fendue jusqu'aux oreilles, voile et cheveux qui traînent.
	bone=0
	rod(p(0,1.10,-.62),p(0,1.18,-.05),.20,.17,DRESS,9,.7)
	rod(p(0,1.18,-.05),p(0,1.12,.58),.17,.24,DRESS,9,.75)
	# Côtes qui percent la robe déchirée, sang séché sur le ventre.
	for j in 5:
		var z=-.52+.1*j
		for s in [-1.,1.]:
			rod(p(.03*s,1.31,z),p(.17*s,1.24,z+.02),.012,.01,BONE,4)
	rod(p(0,1.30,-.25),p(0,1.33,.25),.07,.05,"5a0509",6,.4)
	# Lambeaux de la robe et du voile qui pendent jusqu'au sol.
	for j in 18:
		var a=j*2.399
		var z=-.5+.065*j
		var top=p(.2*cos(a),1.0+.12*sin(a),z)
		rod(top,top+p(.06*cos(a),-.55-.35*abs(sin(j*1.7)),.05),.05,.004,DRESS if j%3 else "8f8778",3,.3)
	for i in 4:
		var front=i<2
		var s=-1. if i%2==0 else 1.
		var dz=-1. if front else 1.
		if front:
			# Bras retournés : coude au-dessus du corps, mains à plat, doigts trop longs.
			_leg(i,p(.22*s,1.1,-.55),p(.58*s,1.65,-.75),p(.62*s,.3,-.98),p(.60*s,.02,-1.08),[.05,.04,.03,.02],SKIN_DEAD,SKIN_DEAD,5,.24,SKIN_DEAD)
		else:
			_leg(i,p(.20*s,1.1,.55),p(.55*s,1.65,.75),p(.55*s,.35,.95),p(.50*s,.02,1.02),[.07,.05,.035,.03],DRESS,SKIN_DEAD,3,.12,SKIN_DEAD)
	bone=1
	# Cou tordu vers le bas ; tête à l'envers, menton en haut.
	rod(p(0,1.12,-.66),p(0,.92,-.82),.06,.055,SKIN_DEAD,6)
	rod(p(0,.92,-.82),p(0,.70,-.88),.055,.06,SKIN_DEAD,6)
	var hb=p(0,.74,-.89)
	xf=Transform3D(Basis().scaled(Vector3.ONE*1.3),hb-hb*1.3)
	rod(p(0,.74,-.89),p(0,.36,-.94),.15,.13,SKIN_DEAD,9,.85)
	# Orbites creuses avec une braise au fond.
	for s in [-1.,1.]:
		var e=p(.055*s,.44,-1.06)
		rod(e,e+p(0,0,-.02),.04,.035,VOID,6)
		rod(e+p(0,0,-.012),e+p(0,0,-.022),.012,.01,EYE,5)
	# Bouche fendue jusqu'aux oreilles (à l'envers : le sourire « monte »), dents serrées.
	rod(p(-.12,.60,-1.02),p(.12,.60,-1.02),.03,.03,VOID,6,.4)
	for s in [-1.,1.]:
		rod(p(.12*s,.60,-1.0),p(.15*s,.52,-.94),.02,.012,VOID,5)
	for j in 9:
		var x=-.1+.025*j
		rod(p(x,.62,-1.04),p(x,.585,-1.045),.008,.002,BONE,3)
		rod(p(x,.575,-1.04),p(x,.61,-1.045),.007,.002,BONE,3)
	rod(p(0,.58,-1.03),p(0,.42,-1.0),.02,.006,"5a0509",4)
	xf=Transform3D.IDENTITY
	# Voile et longs cheveux noirs qui traînent par terre.
	for j in 16:
		var a=j*.41
		var top=p(.12*cos(a),.34,-.92+.09*sin(a))
		rod(top,top+p(.08*cos(a),-.32,.1*sin(a)+.06),.018,.004,HAIR_BLACK if j%4 else DRESS,3)
	# Bouquet de fleurs mortes serré dans une main.
	bone=10
	for j in 6:
		var c=p(-.62+.05*cos(j*1.1),.22+.04*j,-1.0+.05*sin(j*1.1))
		rod(c,c+p(0,.05,0),.035,.02,"3a1a22" if j%2 else "5a3a2a",5)
	bone=5
	rod(p(0,1.12,.58),p(0,.95,.9),.12,.04,DRESS,6)

func _build_faceless():
	## Le Sans-Visage : humanoïde trop grand et décharné à quatre pattes, bras plus longs que les jambes,
	## colonne saillante ; tête lisse sans traits qui s'ouvre en quatre lèvres bordées de dents.
	bone=0
	rod(p(0,1.42,-.72),p(0,1.36,-.05),.21,.16,SKIN_DEAD,9,.7)
	rod(p(0,1.36,-.05),p(0,1.30,.62),.16,.19,SKIN_DEAD,9,.75)
	for j in 12:
		var z=-.7+.12*j
		rod(p(0,1.52,z),p(0,1.63,z+.02),.035,.012,BONE,4)
	for j in 6:
		var z=-.6+.1*j
		for s in [-1.,1.]:
			rod(p(.05*s,1.52,z),p(.21*s,1.34,z+.02),.014,.012,"8d8780",4)
	_guts(p(0,1.18,.1),4,.4,6.)
	for i in 4:
		var front=i<2
		var s=-1. if i%2==0 else 1.
		if front:
			_leg(i,p(.22*s,1.35,-.50),p(.72*s,2.25,-.70),p(.80*s,.45,-1.05),p(.78*s,.02,-1.18),[.06,.045,.03,.022],SKIN_DEAD,SKIN_DEAD,5,.34,SKIN_DEAD)
		else:
			_leg(i,p(.20*s,1.35,.50),p(.62*s,2.25,.70),p(.62*s,.45,.92),p(.58*s,.02,.98),[.08,.05,.035,.03],SKIN_DEAD,SKIN_DEAD,4,.2,SKIN_DEAD)
	bone=1
	rod(p(0,1.44,-.72),p(0,1.50,-.92),.07,.065,SKIN_DEAD,6)
	# Tête : un œuf lisse, sans yeux ni nez (agrandie de 45 %).
	var hb=p(0,1.50,-.92)
	xf=Transform3D(Basis().scaled(Vector3.ONE*1.45),hb-hb*1.45)
	rod(p(0,1.52,-.90),p(0,1.56,-1.08),.15,.19,SKIN_DEAD,10,.95)
	rod(p(0,1.56,-1.08),p(0,1.52,-1.22),.19,.10,SKIN_DEAD,10,.95)
	# Quatre lèvres ouvertes en fleur, bordées de dents ; gorge qui rougeoie, petits yeux au fond.
	var c=p(0,1.53,-1.22)
	rod(c,c+p(0,0,.12),.09,.05,VOID,8)
	rod(c+p(0,0,.02),c+p(0,0,.1),.06,.03,THROAT,7)
	_eyes(c+p(0,0,.04),5,.04,.009,2.)
	for k in 4:
		var a=PI*.25+k*PI*.5
		var dirv=p(cos(a),sin(a),0)
		var tip=c+dirv*.30+p(0,0,-.16)
		rod(c+dirv*.06,tip,.075,.02,SKIN_DEAD,6,.3)
		for j in 5:
			var q=(c+dirv*.06).lerp(tip,.15+.17*j)
			var side=dirv.cross(Vector3.BACK).normalized()
			for sg in [-1.,1.]:
				rod(q+side*.04*sg,q+side*.04*sg+p(0,0,-.07)-dirv*.03,.009,.001,BONE,3)
	# Longue langue qui pend.
	rod(c,c+p(0,-.35,-.12),.03,.015,"7a2030",5)
	rod(c+p(0,-.35,-.12),c+p(0,-.62,-.08),.015,.006,"7a2030",4)
	xf=Transform3D.IDENTITY
	bone=5
	rod(p(0,1.30,.62),p(0,1.1,.85),.1,.05,SKIN_DEAD,6)

