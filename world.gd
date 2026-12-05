extends Node3D
## Val-des-Cendres. All meshes built locally, shared by spatially batched instances.
## The dry lanes cross at the origin. Doors face the north/south lane.

var rng := RandomNumberGenerator.new()
var frame := Transform3D.IDENTITY
var parts := {}
var primitives := {}
var body := StaticBody3D.new()
var paint := StandardMaterial3D.new()
var amber := StandardMaterial3D.new()
const TIMBER = "483535"
const EDGE = "815c44"
const LIGHT = "ffc06a"
const LAKE = Vector3(32,0,-27)
## Repaire de la créature (lair/, REQ-002) : entrée tournée vers le carrefour.
const LAIR = Vector3(-38,0,36)
const LAIR_YAW = 2.33
const LAIR_CLEAR = 7.5
## Sentier dégagé devant l'entrée, jusqu'au bord du village (distances locales le long de +Z).
const LAIR_PATH = Vector2(5.0,29.0)
const LAIR_PATH_HALF = 2.4
const LAIR_CODE = preload("res://lair/lair.gd")
## Lieux mystérieux (places/, REQ-006) : centre et rayon sans arbre. Doit suivre places/mysteries.tscn
## (vérifié par tests/inter/integration_test.gd).
const PLACES = {"Puits":[Vector3(40,0,20),6.0],"Bornes":[Vector3(-40,0,-20),6.0],"Barque":[Vector3(21.5,0,-24),3.5]}
## Eau infranchissable : le joueur s'arrête sur la rive (WORLD-001).
const LAKE_RADIUS = 9.0
const SHORE = 8.4

func p(k:String, pos:Vector3, size3:Vector3, tint:String, rot:=Vector3.ZERO, solid:=false):
	var base := frame * Transform3D(Basis.from_euler(rot),pos)
	var bucket := k+":"+str(floori((base.origin.x+13)/32))+":"+str(floori((base.origin.z+13)/32))
	if not parts.has(bucket): parts[bucket]=[]
	parts[bucket].append([Transform3D(base.basis * Basis.from_scale(size3),base.origin),Color(tint)])
	if solid: wall(base,size3)

func wall(t:Transform3D,s:Vector3):
	var col:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=s
	col.shape=box
	col.transform=t
	body.add_child(col)

func block(x:float,y:float,z:float,w:float,h:float,d:float,c:String,solid:=false):
	p("box",Vector3(x,y,z),Vector3(w,h,d),c,Vector3.ZERO,solid)

func glow(x:float,y:float,z:float,w:float,h:float,d:float):
	p("light",Vector3(x,y,z),Vector3(w,h,d),LIGHT)

func _ready():
	rng.seed=37916
	add_child(body)
	paint.vertex_color_use_as_albedo=true
	paint.roughness=0.92
	amber.vertex_color_use_as_albedo=true
	amber.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var cone:=CylinderMesh.new()
	cone.radial_segments=6
	cone.rings=1
	cone.height=1
	cone.top_radius=0.01
	var rock:=SphereMesh.new()
	rock.radial_segments=7
	rock.rings=3
	rock.height=1
	primitives={"box":BoxMesh.new(),"light":BoxMesh.new(),"cone":cone,"stone":rock,"spruce":spruce_mesh()}
	terrain()
	var names=["LES ORMES","LA POSTE","MAISON DU SEL","LA VEILLE","LA FERME","BUREAU DES BRUMES","ÉPICERIE","LE REFUGE"]
	var i:=0
	for side in [-1,1]:
		for z in [-24,-10,10,24]:
			frame=Transform3D(Basis(Vector3.UP,-side*PI/2),Vector3(side*10,0,z))
			cottage(names[i],i)
			i+=1
	frame=Transform3D(Basis.IDENTITY,Vector3(0,0,-45))
	cottage("SAINTE CENDRE",8)
	block(0,7,-1,2.8,6,2.8,"736762")
	for a in [-1,1]:
		for b in [-1,1]: block(a*1.18,11,b*1.18-1,0.32,2.5,0.32,TIMBER)
	p("cone",Vector3(0,11,-1),Vector3(1.4,1.5,1.4),"a18655")
	p("cone",Vector3(0,16,-1),Vector3(5,8,5),"383942")
	block(0,20,-1,0.11,2,0.11,EDGE)
	block(0,20.4,-1,0.95,0.11,0.11,EDGE)
	frame=Transform3D.IDENTITY
	for side in [-1,1]:
		for z in [-30,-16,-5,5,16,30]:
			lantern(side*4.45,z)
	forest()
	lake()
	lair_path()
	bake()

func terrain():
	wall(Transform3D(Basis.IDENTITY,Vector3(0,-0.55,0)),Vector3(120,1.1,120))
	for side in [-1,1]:
		wall(Transform3D(Basis.IDENTITY,Vector3(side*56,3,0)),Vector3(2,8,120))
		wall(Transform3D(Basis.IDENTITY,Vector3(0,3,side*56)),Vector3(120,8,2))
	var ground:=PlaneMesh.new()
	ground.size=Vector2(160,160)
	var sh:=Shader.new()
	sh.code="""shader_type spatial;
varying vec2 coord;
float grain(vec2 p){return fract(sin(dot(floor(p),vec2(13.12,81.2)))*413.72);}
void vertex(){coord=VERTEX.xz;}
void fragment(){
float v=grain(coord*2.5)*.04+grain(coord*21.)*.055;
float d=min(abs(coord.x),abs(coord.y));
float path=1.-smoothstep(2.65,4.15,d+grain(coord*3.)*.55);
vec3 earth=mix(vec3(.23,.29,.22),vec3(.46,.38,.32),path);
ALBEDO=earth+vec3(v)-.04;ROUGHNESS=.96;
}"""
	var mat:=ShaderMaterial.new()
	mat.shader=sh
	ground.material=mat
	var mi:=MeshInstance3D.new()
	mi.mesh=ground
	add_child(mi)
	for i in 600:
		var pt:=Vector3(rng.randf_range(-3.1,3.1),-0.02,rng.randf_range(-49,49))
		if i%2==0: pt=Vector3(pt.z,pt.y,pt.x)
		p("box",pt,Vector3(rng.randf_range(.12,.58),.052,.22),"766d62",Vector3(0,rng.randf_range(-.4,.4),0))

func cottage(title:String,n:int):
	var plaster:String=["ae8566","998478","938170","78908b"][n%4]
	var roof:String=["543d3a","384351","5a4440","475555"][n%4]
	block(0,.012,0,8,.02,8,EDGE)
	block(0,1.8,-4,8,3.6,.25,plaster,true)
	for side in [-1,1]:
		block(side*4,1.8,0,.22,3.6,8,plaster,true)
		block(side*2.6,1.8,4,2.8,3.6,.24,plaster,true)
		for x in [1.2,3.95]:block(side*x,1.8,4.14,.17,3.6,.15,TIMBER)
		block(side*2.6,.45,4.14,2.8,.25,.15,TIMBER)
		block(side*2.6,1.85,4.14,1.5,1.5,.13,TIMBER)
		for dx in [-.32,.32]:
			for h in [1.55,2.19]:glow(side*2.6+dx,h,4.22,.54,.52,.02)
		block(side*2.6,1.07,4.21,1.75,.14,.44,EDGE)
		p("box",Vector3(side*2.25,5.0,0),Vector3(5.53,.2,9.3),roof,Vector3(0,0,-side*.61),true)
		for j in 9:
			block(side*j*.50,6.67-j*.35,0,.055,.062,9.23,TIMBER)
		p("box",Vector3(side*2.23,5.0,4.68),Vector3(5.53,.20,.16),EDGE,Vector3(0,0,-side*.61))
	for row in 16:
		block(0,3.64+row*.18,0,8.0-row*.50,.179,8,EDGE if row%3 else TIMBER)
	block(0,3.28,4,2.4,.72,.27,TIMBER,true)
	block(0,3.29,4.25,3.7,.52,.12,"34282b")
	block(-2.1,5.9,-2,.7,3.5,.7,"694c44")
	block(-2.1,7.57,-2,.9,.17,.9,"413536")
	var sign:=Label3D.new()
	sign.text=title
	sign.font_size=44
	sign.pixel_size=.0053
	sign.modulate=Color("ffddaf")
	sign.visibility_range_end=23
	sign.transform=frame*Transform3D(Basis.IDENTITY,Vector3(0,3.29,4.34))
	add_child(sign)
	block(-2.55,.42,-2.1,1.6,.8,2.7,TIMBER,true)
	block(-2.55,.88,-2.1,1.58,.18,2.65,"74656a")
	p("stone",Vector3(-2.55,1.04,-3),Vector3(1.07,.26,.52),"c3b79f")
	block(2.5,.91,-2,1.8,.13,1.35,EDGE)
	for a in [-.76,.76]:
		for b in [-.54,.54]:block(2.5+a,.45,-2+b,.11,.9,.11,TIMBER)
	wall(frame*Transform3D(Basis.IDENTITY,Vector3(2.5,.45,-2)),Vector3(1.8,.9,1.35))
	glow(2.4,1.16,-2,.08,.34,.08)
	block(0,.031,-.6,2.5,.013,3.8,"834945")
	for j in [-2.27,-2.09,1.04,1.18]:block(0,.040,j,2.4,.005,.05,"dbad7c")

func lantern(x:float,z:float):
	block(x,1.8,z,.16,3.6,.16,TIMBER,true)
	var dx:=-signf(x)
	block(x+dx*.33,3.44,z,.88,.13,.13,EDGE)
	block(x+dx*.63,3.19,z,.045,.46,.045,TIMBER)
	glow(x+dx*.63,2.81,z,.24,.4,.24)
	for h in [2.56,3.05]:block(x+dx*.63,h,z,.34,.09,.34,"333235")
	if absf(z)<6:
		var l:=OmniLight3D.new()
		l.position=Vector3(x+dx*.63,2.8,z)
		l.light_color=Color("ffc077")
		l.light_energy=1.5
		l.omni_range=6.8
		l.distance_fade_enabled=true
		l.distance_fade_begin=15
		add_child(l)

func spruce_mesh()->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer in 5:
		var y:=.24+layer*.135
		var radius:=.21-layer*.029
		var ring:Array[Vector3]=[]
		for i in 14:
			var theta:=i*TAU/14+layer*.81
			var r:=radius*(1.0 if i%2==0 else .63)
			ring.append(Vector3(cos(theta)*r,y+(.052 if i%2 else -.02),sin(theta)*r))
		for i in 14:
			st.add_vertex(Vector3(.013,y+.32,0))
			st.add_vertex(ring[i])
			st.add_vertex(ring[(i+1)%14])
	st.generate_normals()
	return st.commit()

func forest():
	for a in range(-17,18):
		for b in range(-17,18):
			var x:=a*4.55+rng.randf_range(-1.45,1.45)
			var z:=b*4.55+rng.randf_range(-1.45,1.45)
			if maxf(absf(x),absf(z))<55:
				if minf(absf(x),absf(z))<5.3 or (absf(x)<17 and absf(z)<31):continue
				if absf(x)<8 and z< -33:continue
			var pt:=Vector3(x,0,z)
			if pt.distance_to(LAKE)<10:continue
			if lair_clearing(pt) or place_clearing(pt):
				# Mêmes tirages qu'un arbre planté : le reste de la forêt ne bouge pas.
				rng.randf_range(7,18)
				rng.randi()
				rng.randf()
				continue
			var h:=rng.randf_range(7,18)
			var c:String=["304841","3e5849","263b38","475745"][rng.randi()%4]
			p("spruce",pt,Vector3(h*.83,h,h*.83),c,Vector3(0,rng.randf()*TAU,0))
			p("cone",pt+Vector3.UP*h*.29,Vector3(.53,h*.60,.53),TIMBER,Vector3.ZERO,maxf(absf(x),absf(z))<56)
			if maxf(absf(x),absf(z))<55:
				p("stone",pt+Vector3(.46,.04,0),Vector3(.93,.35,.61),"545854")

static func lair_clearing(pt:Vector3)->bool:
	var l:=Basis(Vector3.UP,-LAIR_YAW)*(pt-LAIR)
	var q:=Vector2(l.x,l.z)
	if q.length()<LAIR_CLEAR:return true
	if q.y>LAIR_PATH.x and q.y<LAIR_PATH.y and absf(q.x)<LAIR_PATH_HALF:return true
	return q.distance_to(Geometry2D.get_closest_point_to_segment(q,LAIR_CODE.TRUNK_XZ[0],LAIR_CODE.TRUNK_XZ[1]))<2.4

static func place_clearing(pt:Vector3)->bool:
	for k in PLACES:
		if pt.distance_to(PLACES[k][0])<PLACES[k][1]:return true
	return false

func lair_path():
	## Cailloux du sentier, tirage séparé pour ne rien déplacer ailleurs.
	var pebbles:=RandomNumberGenerator.new()
	pebbles.seed=5511
	var turn:=Basis(Vector3.UP,LAIR_YAW)
	for i in 90:
		var local:=Vector3(pebbles.randf_range(-1.25,1.25),-0.02,pebbles.randf_range(LAIR_CLEAR-1.5,LAIR_PATH.y))
		p("box",LAIR+turn*local,Vector3(pebbles.randf_range(.12,.5),.05,.2),"766d62",Vector3(0,pebbles.randf_range(-.6,.6)+LAIR_YAW,0))

func lake():
	var mesh:=CylinderMesh.new()
	mesh.top_radius=LAKE_RADIUS
	mesh.bottom_radius=LAKE_RADIUS
	mesh.height=.06
	mesh.radial_segments=36
	var sh:=Shader.new()
	sh.code="""shader_type spatial;
varying vec2 p;
void vertex(){p=VERTEX.xz;}
void fragment(){
float t=sin(p.y*4.+sin(p.x*1.4+TIME*.38)+TIME*.7);
float ripple=smoothstep(.93,1.,t)*smoothstep(.38,1.,sin(p.x*2.+p.y*.5));
ALBEDO=mix(vec3(.17,.32,.35),vec3(.53,.67,.64),ripple);
ROUGHNESS=.27;
}"""
	var mat:=ShaderMaterial.new()
	mat.shader=sh
	mesh.material=mat
	var mi:=MeshInstance3D.new()
	mi.mesh=mesh
	mi.position=LAKE
	add_child(mi)
	var col:=CollisionShape3D.new()
	var water:=CylinderShape3D.new()
	water.radius=SHORE
	water.height=1.6
	col.shape=water
	col.position=LAKE+Vector3.UP*.8
	body.add_child(col)
	for i in 39:
		var theta:=i*TAU/39
		p("stone",LAKE+Vector3(cos(theta),0,sin(theta))*9,Vector3(.83,.4,.57),"676660")

func bake():
	for id:String in parts:
		var k:=id.get_slice(":",0)
		var mm:=MultiMesh.new()
		mm.mesh=primitives[k]
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.instance_count=parts[id].size()
		for idx in mm.instance_count:
			mm.set_instance_transform(idx,parts[id][idx][0])
			mm.set_instance_color(idx,parts[id][idx][1])
		var inst:=MultiMeshInstance3D.new()
		inst.multimesh=mm
		inst.material_override=amber if k=="light" else paint
		if k=="spruce" or k=="stone":inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
	parts.clear()
