extends Node3D
## Val-des-Cendres. All meshes built locally, shared by spatially batched instances.
## The dry lanes cross at the origin. Doors face the north/south lane.

var rng := RandomNumberGenerator.new()
var frame := Transform3D.IDENTITY
var parts := {}
## Matières scannées posées par bake() : couche de kit/surface.gd -> nombre de pièces.
var matters := {}
var primitives := {}
var body := StaticBody3D.new()
## Vitres (Claude Inter, HUNT-002) : couche 4. Le joueur s'y cogne (masque 1|4), mais les regards
## (rayons de masque 1) et la caméra passent au travers.
const PROPS=preload("res://kit/props/props.gd")
const GLASS_LAYER := 4
var glass_body := StaticBody3D.new()
var paint := StandardMaterial3D.new()
var amber := StandardMaterial3D.new()
var glass := StandardMaterial3D.new()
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
## Chasse libre : 16 maisons habitées. 8 le long de l'allée nord-sud (x = ±10), 8 le long de l'allée est-ouest.
const NAMES = ["LES ORMES","LA POSTE","MAISON DU SEL","LA VEILLE","LA FERME","BUREAU DES BRUMES","ÉPICERIE","LE REFUGE","LES SAULES","LA FORGE","MAISON BASSE","LE MOULIN","LA TANNERIE","LES TROIS PUITS","LA CROIX","LE BOUT DU MONDE"]
## Porte : ouverture de DOOR_W m centrée sur l'avant (z local = 4), charnière à x = -DOOR_W/2.
const DOOR_W = 1.3
const DOOR_H = 2.85
## Fenêtres de façade : trou de WIN_W × WIN_H centré en (±2,6 ; 1,85).
const WIN_W = 1.2
const WIN_H = 1.2
## [{frame, name}] des maisons habitables, dans l'ordre de NAMES.
var houses := []
## Chasse libre : terrain dégagé au bout de la grand-rue pour le manoir (hunt/manor.gd). Faux dans l'histoire.
var manor_site := false
## Chasse libre (Claude Inter) : carte agrandie à 232 m de côté, forêt prolongée et six lieux hors du bourg.
## `extra` est appelé avant la fusion des maillages pour y ajouter les décors (hunt/outskirts.gd).
var wide := false
var extra := Callable()
const WIDE_EDGE := 372.0
## Bord du monde d'avant le tournant réaliste : la forêt y garde ses tirages, au-delà commencent les terres lointaines.
const OLD_EDGE := 236.0
## Anneau de forêt de la v8 (58 à 116 m), conservé à l'identique ; au-delà, le monde sauvage de la v9.
const RING := 116.0
## Monde sauvage (Claude Inter, v9) : la ville de Saint-Gral à l'est, la rivière à l'ouest, prairies au nord.
const TOWN_CENTER := Vector3(178, 0, 0)
const TOWN_HALF := 46.0
const MEADOW_Z := -135.0
const DEEP_Z := 135.0
## Lieux hors du bourg : [centre, rayon dégagé, point de départ du sentier sur une allée].
const ZONES := {
	"Cimetière": [Vector3(-30, 0, -80), 14.0, Vector3(0, 0, -80)],
	"Déversoir": [Vector3(78, 0, -62), 16.0, Vector3(78, 0, 0)],
	"Camp de l'Ordre": [Vector3(80, 0, 44), 13.0, Vector3(80, 0, 0)],
	"Moulin noyé": [Vector3(-82, 0, -24), 12.0, Vector3(-82, 0, 0)],
	"Fosse du Noyé": [Vector3(-74, 0, 82), 16.0, Vector3(-74, 0, 0)],
	"Cendres-le-Bas": [Vector3(26, 0, 90), 18.0, Vector3(0, 0, 90)],
	# Terres lointaines (hunt/farlands.gd) ; quatrième valeur : cap du lieu.
	"Abbaye de Roc-Noir": [Vector3(-262, 0, -286), 26.0, Vector3(-262, 0, 0), 0.3],
	"Sanatorium Sainte-Agathe": [Vector3(52, 0, -312), 26.0, Vector3(0, 0, -312), -PI * 0.5 + 0.12],
	"Ferme des Aubrac": [Vector3(292, 0, -236), 28.0, Vector3(292, 0, 0), 0.0],
	"Halte de Saint-Gral": [Vector3(316, 0, 52), 30.0, Vector3(338, 0, 0), 0.0],
	"Foire Barnave": [Vector3(262, 0, 272), 26.0, Vector3(262, 0, 0), PI - 0.1],
	"Mine du Fer-Rouge": [Vector3(-46, 0, 318), 27.0, Vector3(0, 0, 318), PI * 0.5],
	"Marais des Pendus": [Vector3(-272, 0, 250), 24.0, Vector3(-272, 0, 0), PI],
	"Maison du Passeur": [Vector3(-190, 0, -62), 15.0, Vector3(-190, 0, 0), 0.0],
}

static func in_town(pt: Vector3, margin := 0.0) -> bool:
	return absf(pt.x - TOWN_CENTER.x) < TOWN_HALF + margin and absf(pt.z - TOWN_CENTER.z) < TOWN_HALF + margin

static func river_x(z: float) -> float:
	## La Vive : coule du nord au sud à l'ouest du bourg, en méandres.
	return -165.0 + 16.0 * sin(z / 37.0) + 7.0 * sin(z / 13.0 + 1.0)

static func in_river(pt: Vector3, margin := 0.0) -> bool:
	return absf(pt.x - river_x(pt.z)) < 5.0 + margin

## Salle du fond de la mine : elle dépasse du cercle dégagé de son lieu.
const MINE_ROOM := Vector3(-74, 0, 318)

static func wild_clearing(pt: Vector3) -> bool:
	## Lieux hors du bourg et leurs sentiers (pas d'arbre dessus).
	# Abords de Saint-Gral défrichés sur 22 m (champs, v10).
	if in_town(pt, 22.0) or in_river(pt, 2.5) or Vector2(pt.x - MINE_ROOM.x, pt.z - MINE_ROOM.z).length() < 9.0:
		return true
	for k in ZONES:
		var z: Array = ZONES[k]
		var near: float = 3.0 + z[1]
		if (pt.x < minf(z[0].x, z[2].x) - near or pt.x > maxf(z[0].x, z[2].x) + near
				or pt.z < minf(z[0].z, z[2].z) - near or pt.z > maxf(z[0].z, z[2].z) + near):
			continue
		if Vector2(pt.x, pt.z).distance_to(Vector2(z[0].x, z[0].z)) < z[1]:
			return true
		var a := Vector2(z[2].x, z[2].z)
		var b := Vector2(z[0].x, z[0].z)
		if Vector2(pt.x, pt.z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(pt.x, pt.z), a, b)) < 2.8:
			return true
	return false

static func house_frames()->Array:
	## Repères des 16 maisons, calculés sans construire le monde (tests, sauvegarde).
	var out:=[]
	for side in [-1,1]:
		for z in [-24,-10,10,24]:
			out.append(Transform3D(Basis(Vector3.UP,-side*PI/2),Vector3(side*10,0,z)))
	for row in [-1,1]:
		for x in [-35,-23,23,35]:
			out.append(Transform3D(Basis(Vector3.UP,0.0 if row<0 else PI),Vector3(x,0,row*10)))
	return out

static func village_clearing(pt:Vector3)->bool:
	## Terrain dégagé autour des maisons de l'allée est-ouest (les autres sont dans le bourg déjà dégagé).
	for f in house_frames().slice(8):
		var l:Vector3=f.affine_inverse()*pt
		if absf(l.x)<6.5 and l.z>-6.5 and l.z<8.5:return true
	return false

## Matières scannées (kit/surface.gd) : réglé par la chasse, vide pour l'histoire.
var skin: GDScript

func p(k:String, pos:Vector3, size3:Vector3, tint:String, rot:=Vector3.ZERO, solid:=false):
	# Cailloux plats du premier rendu : la matière du sol les remplace.
	if skin!=null and tint=="766d62": return
	if skin!=null and k=="stone" and not (Color(tint).g>Color(tint).r*1.12): k="rock"
	# Flaques et traînées peintes : vraies taches à contour irrégulier.
	if skin!=null and k=="box" and size3.y<.035 and tint in ["4a0508","3a0a0e"]:
		k="blood" if maxf(size3.x,size3.z)<2.6*minf(size3.x,size3.z) else "smear"
		size3=Vector3(size3.x*1.45,1.0,size3.z*(1.45 if k=="blood" else 1.9))
		pos.y+=.012
	if skin!=null and tint=="1d3540":
		k="water"
		pos.y+=size3.y*.5
	var base := frame * Transform3D(Basis.from_euler(rot),pos)
	var cell := 48.0 if wide else 32.0
	var bucket := k+":"+str(floori((base.origin.x+13)/cell))+":"+str(floori((base.origin.z+13)/cell))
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

func glazing(t:Transform3D,s:Vector3):
	var col:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=s
	col.shape=box
	col.transform=t
	glass_body.add_child(col)

func block(x:float,y:float,z:float,w:float,h:float,d:float,c:String,solid:=false):
	p("box",Vector3(x,y,z),Vector3(w,h,d),c,Vector3.ZERO,solid)

func glow(x:float,y:float,z:float,w:float,h:float,d:float):
	p("light",Vector3(x,y,z),Vector3(w,h,d),LIGHT)

func pane(x:float,y:float,z:float,w:float,h:float,d:float):
	## Vitre légèrement teintée : laisse voir l'intérieur et les habitants.
	p("glass",Vector3(x,y,z),Vector3(w,h,d),"9fb8d4")

func lantern_ew(x:float,z:float):
	## Lanterne de l'allée est-ouest (bras tourné vers l'allée).
	block(x,1.8,z,.16,3.6,.16,TIMBER,true)
	var dz:=-signf(z)
	block(x,3.44,z+dz*.33,.13,.13,.88,EDGE)
	block(x,3.19,z+dz*.63,.045,.46,.045,TIMBER)
	glow(x,2.81,z+dz*.63,.24,.4,.24)
	for h in [2.56,3.05]:block(x,h,z+dz*.63,.34,.09,.34,"333235")

func _ready():
	rng.seed=37916
	add_child(body)
	glass_body.collision_layer=GLASS_LAYER
	glass_body.collision_mask=0
	add_child(glass_body)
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
	glass.vertex_color_use_as_albedo=true
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color=Color(.55,.6,.62,.11)
	glass.roughness=0.08
	glass.metallic_specular=0.9
	glass.cull_mode=BaseMaterial3D.CULL_DISABLED
	primitives={"box":BoxMesh.new(),"light":BoxMesh.new(),"glass":BoxMesh.new(),"cone":cone,"stone":rock,"spruce":spruce_mesh()}
	terrain()
	var frames:=house_frames()
	for i in frames.size():
		frame=frames[i]
		cottage(NAMES[i],i)
		houses.append({"frame":frames[i],"name":NAMES[i]})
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
	for side in [-1,1]:
		for x in [-41,-29,-17,17,29,41]:
			lantern_ew(x,side*4.45)
	forest()
	if wide:
		wild_forest()
		wilderness()
	lake()
	lair_path()
	if extra.is_valid():
		extra.call(self)
	bake()

## Cave du manoir (hunt/manor.gd) : le sol plein est évidé sous la maison (x, z, largeur, profondeur, monde)
## et la trémie de l'escalier de la cave ne reçoit pas de terre peinte. Doit suivre manor.gd (vérifié par manor_test).
const CELLAR_HOLE = Rect2(-7.95,46.8,15.9,5.2)
const CELLAR_STAIR = Rect2(-2.5,50.5,4.05,1.3)

static func around(outer:Rect2,hole:Rect2) -> Array:
	## Quatre rectangles qui couvrent outer sauf hole (hole entièrement dedans).
	return [Rect2(outer.position.x,outer.position.y,outer.size.x,hole.position.y-outer.position.y),
		Rect2(outer.position.x,hole.end.y,outer.size.x,outer.end.y-hole.end.y),
		Rect2(outer.position.x,hole.position.y,hole.position.x-outer.position.x,hole.size.y),
		Rect2(hole.end.x,hole.position.y,outer.end.x-hole.end.x,hole.size.y)]

func terrain():
	var half := WIDE_EDGE + 4.0 if wide else 60.0
	if manor_site:
		for r in around(Rect2(-half,-half,half*2.0,half*2.0),CELLAR_HOLE):
			var c:Vector2=r.get_center()
			wall(Transform3D(Basis.IDENTITY,Vector3(c.x,-0.55,c.y)),Vector3(r.size.x,1.1,r.size.y))
	else:
		wall(Transform3D(Basis.IDENTITY,Vector3(0,-0.55,0)),Vector3(120,1.1,120))
	var edge := WIDE_EDGE if wide else 56.0
	for side in [-1,1]:
		wall(Transform3D(Basis.IDENTITY,Vector3(side*edge,3,0)),Vector3(2,8,edge*2.0+8.0))
		wall(Transform3D(Basis.IDENTITY,Vector3(0,3,side*edge)),Vector3(edge*2.0+8.0,8,2))
	var ground:Mesh
	if manor_site:
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		var g := WIDE_EDGE + 24.0 if wide else 80.0
		for r in around(Rect2(-g,-g,g*2.0,g*2.0),CELLAR_STAIR):
			var a:=Vector3(r.position.x,0,r.position.y)
			var b:=Vector3(r.end.x,0,r.position.y)
			var c:=Vector3(r.end.x,0,r.end.y)
			var d:=Vector3(r.position.x,0,r.end.y)
			for v in [a,b,c,a,c,d]: st.add_vertex(v)
		ground=st.commit()
	else:
		ground=PlaneMesh.new()
		(ground as PlaneMesh).size=Vector2(WIDE_EDGE*2.0+48.0,WIDE_EDGE*2.0+48.0) if wide else Vector2(160,160)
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
// Monde sauvage (v9) : prairies dorées au nord, mousse des bois profonds au sud, pavés de la ville à l'est.
earth=mix(earth,vec3(.36,.38,.2),smoothstep(-125.,-150.,coord.y)*(1.-path));
earth=mix(earth,vec3(.15,.22,.14),smoothstep(125.,150.,coord.y)*(1.-path));
vec2 tq=abs(coord-vec2(178.,0.));
float town=step(max(tq.x,tq.y),47.);
float cob=grain(coord*3.1)*.08;
earth=mix(earth,vec3(.31,.30,.29)+cob,town);
ALBEDO=earth+vec3(v)-.04;ROUGHNESS=.96;
}"""
	var mat:=ShaderMaterial.new()
	mat.shader=sh
	ground.surface_set_material(0,mat)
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
	var hw:=WIN_W*.5
	var wy0:=1.85-WIN_H*.5
	var wy1:=1.85+WIN_H*.5
	for side in [-1,1]:
		block(side*4,1.8,0,.22,3.6,8,plaster,true)
		# Façade percée d'une vraie fenêtre (on voit l'intérieur) : quatre morceaux de mur autour du trou.
		var c:float=side*2.6
		var lo:=1.2
		var hi:=4.0
		block(side*((lo+2.6-hw)*.5),1.8,4,(2.6-hw-lo),3.6,.24,plaster,true)
		block(side*((2.6+hw+hi)*.5),1.8,4,(hi-2.6-hw),3.6,.24,plaster,true)
		block(c,wy0*.5,4,WIN_W,wy0,.24,plaster,true)
		block(c,(wy1+3.6)*.5,4,WIN_W,3.6-wy1,.24,plaster,true)
		glazing(frame*Transform3D(Basis.IDENTITY,Vector3(c,1.85,4)),Vector3(WIN_W,WIN_H,.24))
		pane(c,1.85,4.0,WIN_W,WIN_H,.03)
		for x in [1.2,3.95]:block(side*x,1.8,4.14,.17,3.6,.15,TIMBER)
		block(side*2.6,.45,4.14,2.8,.25,.15,TIMBER)
		# Cadre et croisillons de la fenêtre.
		block(c,wy1+.05,4.16,WIN_W+.2,.1,.12,TIMBER)
		block(c,wy0-.05,4.16,WIN_W+.2,.1,.12,TIMBER)
		for dx in [-hw-.05,hw+.05]:block(c+dx,1.85,4.16,.1,WIN_H+.2,.12,TIMBER)
		block(c,1.85,4.16,.06,WIN_H,.08,TIMBER)
		block(c,1.85,4.16,WIN_W,.06,.08,TIMBER)
		block(side*2.6,1.07,4.21,1.75,.14,.44,EDGE)
		# Ouverture de porte réduite à DOOR_W : la porte elle-même est animée par hunt/village.gd.
		block(side*(DOOR_W*.5+(1.2-DOOR_W*.5)*.5),1.46,4,1.2-DOOR_W*.5,2.92,.24,plaster,true)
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
	if skin!=null: _cosy(n)
	else:
		for bz in [-2.1,1.0]:
			block(-2.55,.42,bz,1.6,.8,2.7,TIMBER,true)
			block(-2.55,.88,bz,1.58,.18,2.65,"74656a" if bz<0 else "6a5f72")
			p("stone",Vector3(-2.55,1.04,bz-.9),Vector3(1.07,.26,.52),"c3b79f")
		block(2.5,.91,-2,1.8,.13,1.35,EDGE)
		for a in [-.76,.76]:
			for b in [-.54,.54]:block(2.5+a,.45,-2+b,.11,.9,.11,TIMBER)
		wall(frame*Transform3D(Basis.IDENTITY,Vector3(2.5,.45,-2)),Vector3(1.8,.9,1.35))
		glow(2.4,1.16,-2,.08,.34,.08)
	block(0,.031,-.6,2.5,.013,3.8,"834945")
	for j in [-2.27,-2.09,1.04,1.18]:block(0,.040,j,2.4,.005,.05,"dbad7c")

static func _sheltered(homes:Array,at:Vector3)->bool:
	for inv:Transform3D in homes:
		if inv.origin.distance_squared_to(-(inv.basis*at))>60.0: continue
		var l:Vector3=inv*at
		if absf(l.x)<3.9 and absf(l.z)<3.9 and l.y<3.7: return true
	return false

func _cosy(n:int):
	## Intérieur de chaumière en meubles scannés, différent d'une maison à l'autre.
	var goods:=[]
	var put:=func(nom:String,at:Vector3,yaw:=0.0,sc:=Vector3.ONE,solid:=true):
		goods.append([nom,frame*Transform3D(Basis(Vector3.UP,yaw)*Basis.from_scale(sc),at),solid])
		if nom=="cadre_b": PROPS.portrait(self,frame*Transform3D(Basis(Vector3.UP,yaw)*Basis.from_scale(sc),at),n+int(at.x>0.0)*2)
	for bz in [-2.1,1.0]: put.call("lit_gothique",Vector3(-2.75,.02,bz-.02),0.0,Vector3(.78,1,1))
	put.call("table_manger",Vector3(2.5,.02,-2),0.0,Vector3(.78,.95,.92))
	put.call("chaise",Vector3(2.5,.02,-2.95),0.0,Vector3.ONE,false)
	put.call("chaise",Vector3(3.55,.02,-2.0),-PI*.5,Vector3.ONE,false)
	var top:=.79
	put.call("lampe_huile",Vector3(2.4,top,-2.05),n*1.1,Vector3.ONE,false)
	var small:Array=["assiette","bol","tasse","cruche","bouteille_a","panier","theiere"]
	for k in 4: put.call(small[(n*3+k*2)%7],Vector3(1.95+k*.36,top,-2.0+(.28 if k%2 else -.26)),k*1.7+n,Vector3.ONE,false)
	# La lanterne pendue à la poutre : c'est elle qui éclaire la pièce (hunt/village.gd).
	put.call("lanterne",Vector3(.8,2.42,-.6),n*.7,Vector3.ONE*.8,false)
	block(.8,3.2,-.6,.015,.72,.015,TIMBER)
	glow(.8,2.6,-.6,.05,.09,.05)
	block(.8,3.5,-.6,.12,.1,1.4,TIMBER)
	put.call("poele",Vector3(-.75,.02,-3.42),0.0,Vector3.ONE*1.1)
	block(-.75,2.3,-3.6,.15,2.7,.15,"2a2628")
	put.call("marmite",Vector3(-.75,.96,-3.42),.4,Vector3.ONE,false)
	put.call(["buffet","vitrine","bibliotheque","buffet"][n%4],Vector3(1.0,.02,-3.52),0.0,Vector3(.8,1,1))
	put.call(["rouet","malle","tonneau_a","fauteuil_bascule"][(n/2)%4],Vector3(3.3,.02,.9),-PI*.5-.3)
	put.call(["horloge","chevet","fauteuil","commode_gothique"][(n*5+1)%4],Vector3(3.42,.02,2.35),-PI*.5)
	put.call(["seau","valise_a","panier","caisse"][n%4],Vector3(-3.5,.02,2.7),.6,Vector3.ONE,false)
	put.call(["cadre_a","cadre_b","cadre_b","miroir"][n%4],Vector3(-3.812,1.5,-.55),PI*.5,Vector3.ONE,false)
	put.call(["cadre_b","miroir","cadre_a","cadre_b"][n%4],Vector3(3.812,1.45,-.5),-PI*.5,Vector3.ONE,false)
	# Murs intérieurs tapissés : des gens vivent là.
	var paper:String=["7c6a5a","5f6a5c","6a5f6c","77684c"][n%4]
	block(0,1.82,-3.855,7.76,3.6,.03,paper)
	for side in [-1,1]:
		block(side*3.875,1.82,0,.03,3.6,7.72,paper)
		for seg in [[.62,2.6-WIN_W*.5],[2.6+WIN_W*.5,3.86]]: block(side*(seg[0]+seg[1])*.5,1.82,3.865,seg[1]-seg[0],3.6,.03,paper)
		block(side*2.6,(1.85-WIN_H*.5)*.5,3.865,WIN_W,1.85-WIN_H*.5,.03,paper)
		block(side*2.6,(1.85+WIN_H*.5+3.62)*.5,3.865,WIN_W,3.62-1.85-WIN_H*.5,.03,paper)
		block(side*3.85,.1,0,.04,.18,7.7,TIMBER)
	block(0,.1,-3.83,7.7,.18,.04,TIMBER)
	for bz in [-2.6,0.0,2.6]: block(0,3.5,bz,7.8,.2,.18,TIMBER)
	for mi in PROPS.fuse(self,goods,true,24.0): mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for f:Vector3 in PROPS.fires("lampe_huile",Transform3D(Basis(Vector3.UP,n*1.1),Vector3(2.4,top,-2.05))): glow(f.x,f.y+.03,f.z,.03,.07,.03)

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
			if lair_clearing(pt) or place_clearing(pt) or village_clearing(pt) or (manor_site and absf(x) < 12.5 and z > 35.5 and z < 57.0) or (wide and (maxf(absf(x),absf(z)) >= 56.0 or minf(absf(x),absf(z)) < 5.3)):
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

func wild_forest():
	## Forêt au-delà de l'ancien mur (chasse seulement) : plus clairsemée, tirage à part, allées prolongées.
	var r2 := RandomNumberGenerator.new()
	r2.seed = 8821
	var step := 6.4
	var n := int(RING / step)
	for a in range(-n, n + 1):
		for b in range(-n, n + 1):
			var x := a * step + r2.randf_range(-2.0, 2.0)
			var z := b * step + r2.randf_range(-2.0, 2.0)
			var h := r2.randf_range(8, 21)
			var c: String = ["304841","3e5849","263b38","475745","2b3a33"][r2.randi() % 5]
			var spin := r2.randf() * TAU
			if maxf(absf(x), absf(z)) < 58.0 or maxf(absf(x), absf(z)) > RING - 1.0:
				continue
			if minf(absf(x), absf(z)) < 5.3:
				continue
			var pt := Vector3(x, 0, z)
			if wild_clearing(pt) or pt.distance_to(LAKE) < 10:
				continue
			p("spruce", pt, Vector3(h * .8, h, h * .8), c, Vector3(0, spin, 0))
			p("cone", pt + Vector3.UP * h * .29, Vector3(.6, h * .6, .6), TIMBER, Vector3.ZERO, true)
			if (a + b) % 3 == 0:
				p("stone", pt + Vector3(.5, .04, 0), Vector3(1.1, .4, .7), "545854")

func wilderness():
	## Monde sauvage au-delà de 116 m (chasse, v9) : forêt selon le biome, sous-bois, rochers, troncs couchés,
	## fleurs des prairies, rivière et pont, collines à l'horizon. Tirage à part : rien ne bouge en deçà.
	var r := RandomNumberGenerator.new()
	r.seed = 99173
	var step := 6.2
	var n := int(OLD_EDGE / step)
	for a in range(-n, n + 1):
		for b in range(-n, n + 1):
			var x := a * step + r.randf_range(-2.4, 2.4)
			var z := b * step + r.randf_range(-2.4, 2.4)
			var roll := r.randf()
			var h := r.randf_range(8, 23)
			var kind := r.randi() % 9
			var spin := r.randf() * TAU
			var m := maxf(absf(x), absf(z))
			if m < RING + 1.0 or m > OLD_EDGE - 1.5:
				continue
			var pt := Vector3(x, 0, z)
			if minf(absf(x), absf(z)) < 5.3 or wild_clearing(pt):
				continue
			var meadow := z < MEADOW_Z
			var deep := z > DEEP_Z
			var keep := 0.14 if meadow else (0.95 if deep else 0.72)
			if roll < keep:
				var c: String = ["304841","3e5849","263b38","475745","2b3a33","35503f"][kind % 6]
				if deep:
					h *= 1.15
					c = ["1f302b","263b33","2a3a2e"][kind % 3]
				p("spruce", pt, Vector3(h * .8, h, h * .8), c, Vector3(0, spin, 0))
				p("cone", pt + Vector3.UP * h * .29, Vector3(.62, h * .6, .62), TIMBER, Vector3.ZERO, true)
			# Sous-bois : buissons, fougères, rochers, troncs couchés, fleurs.
			match kind:
				0, 1:
					p("stone", pt + Vector3(2.2, .25, 1.3), Vector3(1.6, .9, 1.4), ["3c5236","4a5a33","34492f"][kind], Vector3(0, spin, 0))
				2:
					p("cone", pt + Vector3(1.8, .3, -1.5), Vector3(.9, .6, .9), "4f6a3a")
					p("cone", pt + Vector3(2.4, .25, -1.0), Vector3(.7, .5, .7), "5b743f")
				3:
					p("stone", pt + Vector3(-2.0, .35, 1.0), Vector3(2.2, 1.1, 1.7), "5d605a", Vector3(0, spin, 0), true)
				4:
					if not meadow:
						p("cone", pt + Vector3(-1.5, .28, 2.0), Vector3(.55, 5.5, .55), "4a3a30", Vector3(PI * .5, spin, 0), false)
				_:
					if meadow:
						for f in 4:
							var q := pt + Vector3(r.randf_range(-3, 3), .06, r.randf_range(-3, 3))
							if skin != null:
								var tall := .34 + .05 * ((kind + f * 3) % 5)
								p("fleur", q - Vector3(0, .07, 0), Vector3(tall, tall, tall), ["c9b94e","d6d0bd","9c4a60","7a68a8"][(kind + f) % 4], Vector3(0, spin + f * 1.7, 0))
								continue
							p("box", q + Vector3(0, .12, 0), Vector3(.025, .26, .025), "4a6a32")
							p("box", q + Vector3(0, .27, 0), Vector3(.1, .035, .1), ["d8cf6a","e9e3d0","b0506a","8a74c4"][(kind + f) % 4], Vector3(0, f * .7, 0))
	# Rivière la Vive et pont de l'allée ouest.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var z0 := -WIDE_EDGE
	while z0 < WIDE_EDGE:
		var z1 := z0 + 4.0
		var a0 := river_x(z0)
		var a1 := river_x(z1)
		var side := 0
		for v in [Vector3(a0 - 5, .04, z0), Vector3(a1 - 5, .04, z1), Vector3(a1 + 5, .04, z1), Vector3(a0 - 5, .04, z0), Vector3(a1 + 5, .04, z1), Vector3(a0 + 5, .04, z0)]:
			st.set_uv(Vector2([0, 0, 1, 0, 1, 1][side], 0))
			side += 1
			st.add_vertex(v)
		if int(z0) % 12 == 0:
			p("stone", Vector3(a0 - 5.6, .05, z0), Vector3(.9, .4, .6), "676660")
			p("stone", Vector3(a0 + 5.6, .05, z0 + 2.0), Vector3(.8, .35, .7), "676660")
		z0 = z1
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
varying vec2 p;
void vertex(){p=VERTEX.xz;}
void fragment(){
float t=sin(p.y*1.6-TIME*2.4+sin(p.x*1.3)*1.5);
float foam=smoothstep(.9,1.,t)*.5;
ALBEDO=mix(vec3(.12,.24,.27),vec3(.5,.62,.6),foam);
ROUGHNESS=.2;
}"""
	var wm := ShaderMaterial.new()
	wm.shader = sh
	var river := MeshInstance3D.new()
	river.mesh = st.commit()
	river.material_override = wm if skin == null else skin.water(2)
	river.name = "LaVive"
	add_child(river)
	var bx := river_x(0.0)
	p("box", Vector3(bx, .35, 0), Vector3(14, .25, 4.6), "5a4334")
	for side in [-1, 1]:
		p("box", Vector3(bx, .95, side * 2.2), Vector3(14, .12, .12), "4a3428", Vector3.ZERO, true)
		for k in 5:
			p("box", Vector3(bx - 6 + k * 3, .65, side * 2.2), Vector3(.18, .7, .18), "4a3428")
	if skin != null:
		farlands()
		return
	# Collines à l'horizon, au-delà du mur.
	for i in 44:
		var ang := TAU * i / 44.0 + r.randf_range(-.04, .04)
		var rad := r.randf_range(262, 300)
		var hh := r.randf_range(30, 75)
		p("cone", Vector3(cos(ang) * rad, hh * .5 - 4, sin(ang) * rad), Vector3(r.randf_range(70, 120), hh, r.randf_range(70, 120)), ["24342e","2b3b33","1f2d2a"][i % 3])

func farlands():
	## Forêt des terres lointaines (236 à 372 m) : clairières, bosquets serrés, arbres tombés. Tirage à part.
	var r := RandomNumberGenerator.new()
	r.seed = 71187
	var thick := FastNoiseLite.new()
	thick.seed = 71
	thick.frequency = 0.017
	var step := 7.4
	var n := int(WIDE_EDGE / step) + 3
	for a in range(-n, n + 1):
		for b in range(-n, n + 1):
			var x := a * step + r.randf_range(-3.2, 3.2)
			var z := b * step + r.randf_range(-3.2, 3.2)
			var roll := r.randf()
			var h := r.randf_range(9, 25)
			var spin := r.randf() * TAU
			var kind := r.randi() % 8
			var m := maxf(absf(x), absf(z))
			if m < OLD_EDGE or m > WIDE_EDGE + 20.0 or minf(absf(x), absf(z)) < 5.3:
				continue
			var pt := Vector3(x, 0, z)
			if wild_clearing(pt):
				continue
			var keep := 0.62 + 0.55 * thick.get_noise_2d(x, z)
			if z < MEADOW_Z: keep -= 0.34
			if z > DEEP_Z: keep += 0.2
			if m > WIDE_EDGE - 6.0: keep = 1.0
			if roll < keep:
				p("spruce", pt, Vector3(h * .8, h, h * .8), ["263b38","2b3a33","1f302b","304841"][kind % 4], Vector3(0, spin, 0))
				p("cone", pt + Vector3.UP * h * .29, Vector3(.64, h * .6, .64), TIMBER, Vector3.ZERO, m < WIDE_EDGE)
			elif kind == 0:
				p("stone", pt + Vector3(0, .4, 0), Vector3(2.8, 1.6, 2.2), "5d605a", Vector3(0, spin, 0), true)
			elif kind == 1:
				p("cone", pt + Vector3(0, .3, 0), Vector3(.6, 7.0, .6), "4a3a30", Vector3(PI * .5, spin, 0))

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
	if skin!=null: mi.material_override=skin.water(1)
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
	if skin!=null:
		var sheet:=PlaneMesh.new()
		sheet.size=Vector2.ONE
		primitives["water"]=sheet
		primitives["mound"]=skin.mound()
		primitives["rock"]=skin.rock()
		primitives["wheel"]=skin.wheel()
		primitives["shroud"]=skin.shroud()
		primitives["ogive"]=skin.ogive()
		primitives["arche"]=skin.ogive(true)
		primitives["vitrail"]=primitives["ogive"]
		primitives["basin"]=skin.basin()
		primitives["auvent"]=skin.auvent()
		primitives["fleur"]=skin.fleur()
		for k in ["stele","cote","tente"]: primitives[k]=skin.call(k)
		primitives["blood"]=PlaneMesh.new()
		primitives["blood"].size=Vector2.ONE
		primitives["smear"]=primitives["blood"]
	var homes:Array=[]
	if skin!=null:
		for f:Transform3D in house_frames(): homes.append(f.affine_inverse())
	for id:String in parts:
		var k:=id.get_slice(":",0)
		var mm:=MultiMesh.new()
		mm.mesh=primitives[k]
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		var dressed:bool=skin!=null and k in ["box","roof","masonry","prism","drum","barrel","cone","mound","rock","wheel","shroud","ogive","arche","basin","auvent","stele","cote","tente"]
		mm.use_custom_data=dressed
		mm.instance_count=parts[id].size()
		for idx in mm.instance_count:
			mm.set_instance_transform(idx,parts[id][idx][0])
			mm.set_instance_color(idx,parts[id][idx][1])
			if dressed:
				var data: Color = skin.custom(k,parts[id][idx][1],parts[id][idx][0].basis,false,_sheltered(homes,parts[id][idx][0].origin))
				matters[int(data.r)] = int(matters.get(int(data.r),0))+1
				mm.set_instance_custom_data(idx,data)
		var inst:=MultiMeshInstance3D.new()
		inst.multimesh=mm
		inst.material_override=amber if k=="light" else glass if k=="glass" else paint
		if skin!=null and k=="light": inst.material_override=skin.window()
		if dressed: inst.material_override=skin.material(skin.shape_of(k))
		if k in ["blood","smear"]:
			var gore:=load("res://hunt/gore.gd") as GDScript
			inst.material_override=gore.stain_mat(gore.DARK,1 if k=="blood" else 4)
			inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if k=="vitrail": inst.material_override=skin.stained(1)
		if k=="fleur":
			inst.material_override=skin.petals()
			inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if k=="water":
			inst.material_override=skin.water(0)
			inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if k=="glass":inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if k=="spruce" or k=="stone":inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Grande carte (chasse) : un lot de décor au-delà de 130 m n'est pas dessiné, il est noyé dans la brume.
		if wide and inst.multimesh.instance_count > 0:
			var box:AABB=inst.get_aabb()
			if box.size.length() < 400.0:
				inst.visibility_range_end=(24.0 if k=="fleur" else 70.0 if k=="wheel" else 130.0)+box.size.length()*0.5
		add_child(inst)
	parts.clear()
