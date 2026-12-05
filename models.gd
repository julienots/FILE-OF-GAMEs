extends Node3D
## L'Écho du déversoir (forme créature ; nom « la Veilleuse » réservé au lore du studio) : quadrupède décharné
## en bois noyé, genoux d'araignée plus hauts que le dos, crâne pâle à six yeux au bout d'un long cou, bois et queue-fouet.
## One surface per form. UV.x encodes an anatomical segment for vertex animation.
var variant := 0
var monster := false
var fright := 0.0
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
void bend(inout vec3 p,inout vec3 n,vec2 origin,float a){
	mat2 r=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
	p.yz=r*(p.yz-origin)+origin;n.yz=r*n.yz;
}
void beast(inout vec3 p,inout vec3 n,float id,float f,float stride,float t,float pose,float panic){
	// Quadrupède : 6-9 cuisses (avant G, avant D, arrière G, arrière D), 10-13 bas des pattes,
	// 1 cou et crâne, 5 queue. Allure en diagonale : avant gauche avec arrière droite.
	float breath=sin(t*1.7);
	if(id>=6. && id<=13.){
		float leg=id>=10.?id-10.:id-6.;
		bool front=leg<2.;
		float ph=(leg==0.||leg==3.)?0.:3.14159;
		float hz=front?-.55:.55;
		float kz=front?-.72:.72;
		float fidget=.05*sin(t*(1.3+leg*.37)+leg*2.1)*(1.-stride);
		if(id>=10.) bend(p,n,vec2(1.82,kz),.55*stride*max(cos(f+ph),0.)+fidget);
		bend(p,n,vec2(1.28,hz),.42*stride*sin(f+ph)+fidget*.6);
	}else if(id==1.){
		// Tête : tressautements irréguliers, se relève quand un pouvoir est lancé.
		float jerk=step(.86,sin(t*1.13)*sin(t*.71))*sin(t*31.);
		float reach=max(-.62-p.z,0.);
		p.x+=reach*(.10*jerk+.05*sin(t*.9));
		bend(p,n,vec2(1.36,-.62),.035*breath+.55*pose+.30*panic-.12*stride+.08*jerk);
	}else if(id==5.){
		float tail=max(p.z-.75,0.);
		p.x+=sin(t*2.6-tail*3.)*.22*tail;
		p.y+=sin(t*1.9-tail*2.)*.06*tail;
	}
	if(id<6.) p.y+=.012*breath+.03*stride*cos(f*2.);
}
void vertex(){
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
		if(id>=8.) bend(VERTEX,NORMAL,vec2(.47+.09*k,-.025),-.58*stride*max(side*cos(f),0.));
		bend(VERTEX,NORMAL,vec2(.87+.17*k,0.),.53*w);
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
}
"""

func _ready():
	if shader == null:
		shader = Shader.new()
		shader.code = SHADER_CODE
	clock = variant * 3.91
	prev = global_position
	blend = float(monster)
	_add(false)
	if variant == 0 or monster:
		_add(true)
	_draw_pose()

func _add(beast:bool):
	var key = -1 if beast else variant % 8
	if not cache.has(key):
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_build(beast)
		cache[key] = st.commit()
		st = null
	var node = MeshInstance3D.new()
	node.mesh = cache[key]
	node.extra_cull_margin = 1.4
	var mat = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("other",float(beast))
	node.material_override = mat
	forms.append(node)
	add_child(node)

func pulse():
	accent = 1.0

func _process(dt):
	var diff = global_position - prev
	prev = global_position
	diff.y = 0
	speed = lerpf(speed, minf(8., diff.length()/maxf(dt,0.001)),1.-exp(-13.*dt))
	phase = fmod(phase + dt * (3.+speed*1.9),TAU)
	clock += dt
	accent = move_toward(accent,0.,dt*1.55)
	if monster and forms.size()==1: _add(true)
	blend = move_toward(blend,float(monster),dt*1.45)
	_draw_pose()

func _draw_pose():
	for i in forms.size():
		var g = smoothstep(0.,.85,blend if i==1 else 1.-blend)
		forms[i].visible = g>.015
		if not forms[i].visible: continue
		var mat = forms[i].material_override as ShaderMaterial
		mat.set_shader_parameter("motion",Vector4(phase,clampf(speed/3.4,0,1),clock,clampf(fright,0,1)))
		mat.set_shader_parameter("state",Vector3(sin(PI*accent),g,sin(PI*blend)))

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
const EYE = "*fff1c4"

func _build_beast():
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
