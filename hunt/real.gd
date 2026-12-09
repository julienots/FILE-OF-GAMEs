extends RefCounted
## Rendu réaliste de la chasse (Claude Inter, 2026-12-08, demande « plus réaliste »).
## Remplace, après la construction du monde, les matériaux plats de world.gd par des shaders de surface :
## vraies couleurs (les teintes sont des couleurs sRGB), écorce, aiguilles ombrées au cœur des sapins,
## crépi sali au pied des murs, tuiles, mousse sur les rochers, sol sans pixels (herbe, terre, ornières, pavés).
## world.gd n'est pas modifié : l'histoire garde son rendu.

const SURFACE := """shader_type spatial;
uniform int kind = 0;
varying vec3 wp;
varying vec3 lp;
varying float seed;
varying float thin;
float h3(vec3 p){p=fract(p*.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float n3(vec3 x){vec3 i=floor(x);vec3 f=fract(x);f=f*f*(3.-2.*f);
return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),
mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x),f.y),f.z);}
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	lp=VERTEX;
	vec3 o=MODEL_MATRIX[3].xyz;
	seed=fract(sin(dot(o.xz,vec2(12.9898,78.233)))*43758.5453);
	thin=(length(MODEL_MATRIX[0].xyz)<1.3&&length(MODEL_MATRIX[1].xyz)>2.5)?1.:0.;
}
void fragment(){
	vec3 c=pow(COLOR.rgb,vec3(2.2));
	vec3 wn=(INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz;
	float rough=.9;
	float spec=.4;
	if(kind==0){
		// Planches, crépi, pierre de taille : grain, salissures au pied, coulures sous les rebords.
		float n=n3(wp*2.7)*.5+n3(wp*9.)*.5;
		c*=.86+.24*n;
		float base=smoothstep(0.,1.3,wp.y);
		c*=mix(.6,1.,base);
		float streak=n3(vec3(wp.x*5.,wp.y*.3,wp.z*5.));
		c*=mix(1.,.82,smoothstep(.6,.92,streak));
	}else if(kind==1){
		// Sapin : branches sombres au cœur et en bas, pointes plus claires, teinte propre à chaque arbre.
		float tip=clamp(length(lp.xz)*5.2,0.,1.);
		float ao=mix(.45,1.,smoothstep(.25,.95,lp.y))*mix(.5,1.2,tip);
		float needles=n3(wp*7.)*.55+n3(wp*1.9)*.45;
		c*=ao*(.7+.6*needles)*1.9;
		c*=mix(vec3(.62,1.1,.55),vec3(.9,1.1,.45),seed);
		rough=.97;
		spec=.12;
	}else if(kind==2){
		if(thin>.5&&dot(COLOR.rgb,vec3(.333))>.6){
			// Bouleau : écorce blanche marquée de traits noirs horizontaux.
			float a=atan(lp.x,lp.z);
			float mark=step(.68,n3(vec3(a*2.,wp.y*5.,seed*11.)));
			c*=(.8+.2*n3(wp*9.))*mix(1.,.12,mark)*mix(.55,1.,smoothstep(0.,.8,wp.y));
		}else if(thin>.5){
			// Écorce : sillons verticaux, gris-brun, pied plus sombre.
			float a=atan(lp.x,lp.z);
			float ridge=n3(vec3(a*3.,wp.y*1.1,seed*9.))*.65+n3(vec3(a*10.,wp.y*6.,seed*3.))*.35;
			vec3 bark=mix(vec3(.018,.012,.008),vec3(.12,.075,.045),ridge*ridge*1.4);
			c=mix(c*.4,bark,.9)*mix(.45,1.,smoothstep(0.,1.6,wp.y));
			rough=.98;
		}else{
			float n=n3(wp*.9)*.5+n3(wp*4.)*.5;
			c*=.72+.5*n;
		}
	}else if(kind==3){
		// Rochers : grain, mousse sur le dessus.
		float n=n3(wp*2.1)*.6+n3(wp*8.)*.4;
		c*=.65+.55*n;
		float moss=smoothstep(.35,.85,wn.y)*smoothstep(.35,.65,n3(wp*1.4+seed));
		c=mix(c,vec3(.035,.06,.02)*(.7+.6*n),moss*.85);
		rough=.93;
	}else if(kind==4){
		// Tuiles : rangs, tuiles décalées, mousse et suie.
		vec2 t=vec2(wp.x+wp.z,wp.y)*vec2(3.2,5.5);
		t.x+=floor(t.y)*.5;
		vec2 f=fract(t);
		float edge=smoothstep(0.,.12,f.y)*smoothstep(1.,.75,f.y)*smoothstep(0.,.06,f.x)*smoothstep(1.,.94,f.x);
		float v=h3(vec3(floor(t),seed*7.));
		c*=(.55+.5*v)*(.55+.45*edge);
		c=mix(c,vec3(.04,.05,.02),smoothstep(.62,.9,n3(wp*.8))*.6);
		rough=.85;
	}else if(kind==6){
		// Feuillus : masse sombre au cœur et dessous, feuilles éclairées en surface, teinte propre à chaque arbre.
		float leaf=n3(wp*5.)*.6+n3(wp*1.6)*.4;
		float ao=mix(.45,1.15,smoothstep(.1,.9,lp.y));
		c*=ao*(.65+.7*leaf)*1.5;
		c*=mix(vec3(.8,1.12,.62),vec3(1.1,1.08,.5),seed);
		rough=.95;
		spec=.12;
	}else if(kind==5){
		// Pierre de taille : assises décalées, joints creux, pierres de teintes inégales, pied salpêtré.
		bool fl=abs(wn.y)>.7;
		float u=fl?wp.x*1.1:(abs(wn.x)>abs(wn.z)?wp.z:wp.x)*1.6;
		float v=fl?wp.z*1.6:wp.y*3.2;
		u+=floor(v)*.5;
		vec2 f=vec2(fract(u),fract(v));
		float joint=smoothstep(0.,.06,f.x)*smoothstep(1.,.94,f.x)*smoothstep(0.,.1,f.y)*smoothstep(1.,.9,f.y);
		float v2=h3(vec3(floor(u),floor(v),seed*5.));
		float n=n3(wp*3.)*.5+n3(wp*11.)*.5;
		c*=(.72+.4*v2)*(.8+.3*n)*(.5+.5*joint);
		if(!fl){c*=mix(.6,1.,smoothstep(0.,1.4,wp.y));}
		c=mix(c,vec3(.03,.045,.02),smoothstep(.6,.85,n3(wp*.7+3.))*smoothstep(2.5,0.,wp.y)*.6);
		rough=.95;
	}
	ALBEDO=c;
	ROUGHNESS=rough;
	SPECULAR=spec;
}"""

const GROUND := """shader_type spatial;
varying vec2 coord;
float h2(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
float n2(vec2 x){vec2 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);
return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x),f.y);}
float fbm(vec2 p){return n2(p)*.5+n2(p*2.03)*.25+n2(p*4.01)*.15+n2(p*8.07)*.1;}
void vertex(){coord=VERTEX.xz;}
void fragment(){
	float big=fbm(coord*.045);
	float mid=fbm(coord*.33);
	float fine=n2(coord*3.1)*.6+n2(coord*9.3)*.4;
	// Herbe rase, plaques de terre et d'herbe sèche.
	vec3 g=mix(vec3(.05,.085,.022),vec3(.11,.135,.035),big);
	g=mix(g,vec3(.1,.07,.035),smoothstep(.58,.78,mid)*.7);
	g=mix(g,vec3(.13,.115,.05),smoothstep(.62,.82,big)*.55);
	// Hautes herbes dorées au nord, mousse noire des bois profonds au sud.
	g=mix(g,vec3(.15,.13,.045)*(.75+.5*mid),smoothstep(-125.,-150.,coord.y));
	g=mix(g,vec3(.025,.045,.02)*(.75+.6*mid),smoothstep(125.,150.,coord.y));
	g*=.7+.6*fine;
	g=mix(g,vec3(.07,.045,.025)*(.7+.6*fine),smoothstep(.45,.7,n2(coord*.9+3.))*.45*(1.-smoothstep(-110.,-140.,coord.y)));
	// Chemins de terre battue, deux ornières, flaques sombres.
	float d=min(abs(coord.x),abs(coord.y));
	float path=1.-smoothstep(2.4,4.3,d+(mid-.5)*1.5);
	vec3 dirt=mix(vec3(.13,.085,.05),vec3(.22,.16,.1),fine);
	dirt*=1.-.4*smoothstep(.35,0.,abs(d-1.15));
	dirt=mix(dirt,vec3(.035,.03,.025),smoothstep(.72,.8,fbm(coord*.5+7.))*.8);
	vec3 e=mix(g,dirt,path);
	// Champs autour de Saint-Gral : parcelles de blé mûr, de labours et de prés, sillons, chemins exceptés.
	vec2 tq0=abs(coord-vec2(178.,0.));
	float ring=max(tq0.x,tq0.y);
	float field=step(48.5,ring)*(1.-smoothstep(64.,69.,ring))*(1.-path)*step(3.2,abs(coord.x-178.));
	vec2 cell=floor(coord/vec2(11.,8.));
	float crop=h2(cell);
	float furrow=.5+.5*sin((tq0.x>tq0.y?coord.y:coord.x)*7.);
	vec3 wheat=vec3(.32,.24,.07)*(.8+.3*furrow)*(.85+.3*fine);
	vec3 plow=vec3(.1,.07,.045)*(.55+.6*furrow);
	vec3 meadow2=vec3(.07,.11,.03)*(.8+.4*fine);
	vec3 fc=crop<.4?wheat:(crop<.7?plow:meadow2);
	e=mix(e,fc,field);
	// Pavés de Saint-Gral : rangs décalés, joints, pierres inégales.
	vec2 tq=abs(coord-vec2(178.,0.));
	float town=step(max(tq.x,tq.y),47.);
	vec2 cb=coord*vec2(2.4,3.1);
	cb.x+=floor(cb.y)*.5;
	vec2 cf=fract(cb);
	float joint=smoothstep(0.,.1,cf.x)*smoothstep(1.,.9,cf.x)*smoothstep(0.,.13,cf.y)*smoothstep(1.,.87,cf.y);
	vec3 cob=vec3(.1,.095,.088)*(.65+.7*h2(floor(cb)))*(.45+.55*joint)*(.85+.3*mid);
	e=mix(e,cob,town);
	ALBEDO=e;
	ROUGHNESS=mix(.96,.78,town*joint);
}"""

const KIND := {"box": 0, "spruce": 1, "cone": 2, "stone": 3, "roof": 4, "masonry": 5, "crown": 6, "prism": 0, "drum": 5, "barrel": 0}

## Distance (m, au centre d'un lot de 48 m) au-delà de laquelle les sapins reprennent leur forme simple.
const LOD := 52.0

static var _mats := {}

static func material(k: int) -> ShaderMaterial:
	if not _mats.has(k):
		var sh := Shader.new()
		sh.code = SURFACE
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("kind", k)
		_mats[k] = m
	return _mats[k]

static func spruce_mesh() -> ArrayMesh:
	## Sapin : neuf étages de branches tombantes et irrégulières, dessous visible, cime en pointe.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 5150
	var layers := 7
	for layer in layers:
		var t := float(layer) / (layers - 1)
		var y := .3 + t * .56
		var radius := lerpf(.23, .05, t) * r.randf_range(.9, 1.08)
		var seg := 12
		var top := Vector3(r.randf_range(-.008, .008), y + .2 - t * .06, r.randf_range(-.008, .008))
		var ring: Array[Vector3] = []
		for i in seg:
			var th := i * TAU / seg + layer * .9
			var rr := radius * (1.0 if i % 2 == 0 else r.randf_range(.55, .75)) * r.randf_range(.85, 1.15)
			# Les pointes retombent sous leur base : silhouette de vraie branche.
			ring.append(Vector3(cos(th) * rr, y - (.05 if i % 2 == 0 else .015) * (1.0 - t * .5), sin(th) * rr))
		var under := Vector3(0, y - .02, 0)
		for i in seg:
			var a := ring[i]
			var b := ring[(i + 1) % seg]
			st.add_vertex(top)
			st.add_vertex(a)
			st.add_vertex(b)
			st.add_vertex(under)
			st.add_vertex(b)
			st.add_vertex(a)
	st.generate_normals()
	return st.commit()

static func apply(world: Node3D) -> void:
	var prims: Dictionary = world.primitives
	var spruce: Mesh = prims.get("spruce")
	var tree := spruce_mesh()
	for child in world.get_children().duplicate():
		if child is MultiMeshInstance3D:
			var mmi := child as MultiMeshInstance3D
			if mmi.material_override != world.paint:
				continue
			var mesh: Mesh = mmi.multimesh.mesh
			if prims.has("glowdrum") and mesh == prims["glowdrum"]:
				mmi.material_override = world.amber
				continue
			for k in KIND:
				if prims.has(k) and prims[k] == mesh:
					mmi.material_override = material(KIND[k])
					break
			if mesh == spruce:
				# Niveau de détail : sapin détaillé jusqu'à LOD m du centre du lot, forme simple au-delà (dans la brume).
				var far := MultiMeshInstance3D.new()
				var src := mmi.multimesh
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_colors = true
				mm.instance_count = src.instance_count
				mm.mesh = src.mesh
				for idx in src.instance_count:
					mm.set_instance_transform(idx, src.get_instance_transform(idx))
					mm.set_instance_color(idx, src.get_instance_color(idx))
				far.multimesh = mm
				far.material_override = mmi.material_override
				far.cast_shadow = mmi.cast_shadow
				far.visibility_range_begin = LOD
				far.visibility_range_end = mmi.visibility_range_end
				world.add_child(far)
				mmi.multimesh.mesh = tree
				mmi.visibility_range_end = LOD
			if mesh == prims.get("crown"):
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif child is MeshInstance3D and child.name != "LaVive":
			var mi := child as MeshInstance3D
			if mi.mesh and mi.mesh.get_surface_count() > 0:
				var m := mi.mesh.surface_get_material(0)
				if m is ShaderMaterial and (m as ShaderMaterial).shader.code.contains("path="):
					var sh := Shader.new()
					sh.code = GROUND
					var gm := ShaderMaterial.new()
					gm.shader = sh
					mi.mesh.surface_set_material(0, gm)

static func crown_mesh() -> ArrayMesh:
	## Houppier de feuillu : grappe de sept boules bosselées (hauteur 0..1, largeur ±0.5).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 7731
	var lumps := [Vector3(.2, .48, .12), Vector3(-.2, .5, -.1), Vector3(.02, .44, -.26), Vector3(-.04, .46, .26),
		Vector3(.04, .72, 0)]
	for c: Vector3 in lumps:
		var rad := r.randf_range(.28, .36)
		var segs := 7
		var rings := 5
		var pts: Array = []
		for i in rings + 1:
			var v := PI * float(i) / rings
			var row: Array[Vector3] = []
			for j in segs + 1:
				var u := TAU * float(j % segs) / segs
				var bump := 1.0 + 0.18 * sin(u * 3.0 + c.x * 9.0) * sin(v * 2.0 + c.z * 7.0)
				row.append(Vector3(sin(v) * cos(u), cos(v) * 0.85, sin(v) * sin(u)) * rad * bump)
			pts.append(row)
		for i in rings:
			for j in segs:
				var q: Array[Vector3] = [pts[i][j], pts[i + 1][j], pts[i + 1][j + 1], pts[i][j + 1]]
				for idx in [0, 2, 1, 0, 3, 2]:
					st.set_normal(q[idx].normalized())
					st.add_vertex(c + q[idx])
	return st.commit()

static func groves(w) -> void:
	## Feuillus (chasse) : chênes et bouleaux entre les sapins de la forêt mêlée et en bosquets dans les prairies.
	## Appelé depuis world.extra, avant bake() ; tirage à part, rien d'autre ne bouge.
	if not w.primitives.has("crown"):
		w.primitives["crown"] = crown_mesh()
	var r := RandomNumberGenerator.new()
	r.seed = 4417
	var step := 9.0
	var n := int(234.0 / step)
	for a in range(-n, n + 1):
		for b in range(-n, n + 1):
			var x := a * step + 4.5 + r.randf_range(-2.5, 2.5)
			var z := b * step + 4.5 + r.randf_range(-2.5, 2.5)
			var roll := r.randf()
			var birch := r.randf() < 0.4
			var h := r.randf_range(9.0, 16.0)
			var spin := r.randf() * TAU
			var m := maxf(absf(x), absf(z))
			if m < 62.0 or m > 232.0 or minf(absf(x), absf(z)) < 6.0:
				continue
			var pt := Vector3(x, 0, z)
			if w.wild_clearing(pt) or pt.distance_to(w.LAKE) < 12.0:
				continue
			var deep: bool = z > w.DEEP_Z
			var meadow: bool = z < w.MEADOW_Z
			if roll > (0.06 if deep else (0.045 if meadow else 0.26)):
				continue
			if birch:
				h *= 0.9
				w.p("cone", pt + Vector3.UP * h * .5, Vector3(.36, h, .36), "d9d4c6", Vector3.ZERO, true)
				w.p("crown", pt + Vector3.UP * h * .38, Vector3(h * .38, h * .66, h * .38), ["5f7a34", "6a8338", "57702f"][r.randi() % 3], Vector3(0, spin, 0))
			else:
				w.p("cone", pt + Vector3.UP * h * .45, Vector3(.95, h * .9, .95), "4a3a2e", Vector3.ZERO, true)
				w.p("crown", pt + Vector3.UP * h * .28, Vector3(h * .78, h * .72, h * .78), ["35502a", "3d5a2c", "2f4826", "46602f"][r.randi() % 4], Vector3(0, spin, 0))
