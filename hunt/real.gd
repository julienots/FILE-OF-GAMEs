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

## Végétation scannée : arbres, sous-bois et rochers sont retirés du décor en boîtes avant sa fusion, puis plantés
## au même endroit (kit/flora/field.gd). Les collisions, posées par world.gd, ne changent pas.
const FLORA = preload("res://kit/flora/flora.gd")
const FIELD = preload("res://kit/flora/field.gd")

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

static func apply(world: Node3D) -> void:
	var prims: Dictionary = world.primitives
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

static func groves(w) -> void:
	## Feuillus (chasse) : chênes et bouleaux entre les sapins de la forêt mêlée et en bosquets dans les prairies.
	## Appelé depuis world.extra, avant bake() ; tirage à part, rien d'autre ne bouge.
	## Au-delà de l'ancien bord du monde, un second tirage prolonge les bosquets jusqu'au nouveau bord.
	var old: float = w.get_script().get_script_constant_map().get("OLD_EDGE", w.WIDE_EDGE)
	var list := []
	_grove(w, 4417, 62.0, old - 4.0, old - 2.0, list)
	if w.WIDE_EDGE > old:
		_grove(w, 90417, old - 4.0, w.WIDE_EDGE - 4.0, w.WIDE_EDGE - 2.0, list)
	harvest(w, list)

static func _grove(w, salt: int, from: float, to: float, span: float, list: Array) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = salt
	var step := 9.0
	var n := int(span / step)
	for a in range(-n, n + 1):
		for b in range(-n, n + 1):
			var x := a * step + 4.5 + r.randf_range(-2.5, 2.5)
			var z := b * step + 4.5 + r.randf_range(-2.5, 2.5)
			var roll := r.randf()
			var birch := r.randf() < 0.4
			var h := r.randf_range(9.0, 16.0)
			var spin := r.randf() * TAU
			var m := maxf(absf(x), absf(z))
			if m < from or m > to or minf(absf(x), absf(z)) < 6.0:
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
				r.randi()
				w.wall(Transform3D(Basis.IDENTITY, pt + Vector3.UP * h * .5), Vector3(.36, h, .36))
				list.append(["bouleau", pt, h, spin])
			else:
				r.randi()
				w.wall(Transform3D(Basis.IDENTITY, pt + Vector3.UP * h * .45), Vector3(.95, h * .9, .95))
				list.append(["chene", pt, h * 1.05, spin])

static func harvest(w, list: Array) -> void:
	## Retire les sapins et leurs troncs des lots à fusionner et plante les arbres scannés à leur place.
	var field := FIELD.new()
	var feet := {}
	for id: String in w.parts.keys():
		if id.begins_with("spruce:"):
			for e: Array in w.parts[id]:
				var t: Transform3D = e[0]
				var o := t.origin
				var h := t.basis.y.length()
				feet[Vector2i(roundi(o.x * 20.0), roundi(o.z * 20.0))] = true
				field.plant(FLORA.species(o.x, o.z, h, o.z > w.DEEP_Z), Vector3(o.x, o.y, o.z), h, atan2(-t.basis.x.z, t.basis.x.x))
			w.parts.erase(id)
	for id: String in w.parts.keys():
		if id.begins_with("cone:") or id.begins_with("stone:") or id.begins_with("rock:"):
			var keep := []
			for e: Array in w.parts[id]:
				if not _wild(w, field, feet, e[0], (e[1] as Color).to_html(false)):
					keep.append(e)
			if keep.is_empty():
				w.parts.erase(id)
			else:
				w.parts[id] = keep
	for e: Array in list + w.get_meta("morts", []):
		field.plant(e[0], e[1], e[2], e[3])
	field.bake()
	w.add_child(field)

static func _wild(w, field: Node3D, feet: Dictionary, t: Transform3D, tint: String) -> bool:
	## Reconnaît d'après sa teinte un élément de nature de world.gd et le remplace. Faux : c'est du bâti, à garder.
	var o := t.origin
	var ground := Vector3(o.x, 0, o.z)
	var yaw := FLORA.hash2(o.x, o.z, 12.0) * TAU
	var size := 0.8 + 0.5 * FLORA.hash2(o.x, o.z, 13.0)
	if minf(absf(o.x), absf(o.z)) < 4.7 and tint in ["3c5236", "4a5a33", "34492f", "4f6a3a", "5b743f"]:
		return true # Débordait sur l'allée.
	match tint:
		"483535":
			return feet.has(Vector2i(roundi(o.x * 20.0), roundi(o.z * 20.0)))
		"545854", "676660":
			field.stone(Transform3D(Basis(Vector3.UP, yaw) * t.basis * size, o))
		"5d605a":
			field.stone(t, true)
		"3c5236", "4a5a33", "34492f":
			field.sow("buisson" if yaw < 3.6 else "ronce", ground, Vector3.ONE * size, yaw)
		"4f6a3a", "5b743f":
			field.sow("fougere", ground, Vector3.ONE * size * (1.2 if tint == "4f6a3a" else 0.9), yaw)
		"4a3a30":
			var l := t.basis.y.length()
			if l < 4.0 or t.basis.x.length() > 0.8:
				return false
			# Tronc couché : même place, même axe, même longueur.
			var along := t.basis.y.normalized()
			var real: Array = FLORA.under()["tronc_a"]["t"]
			field.sow("tronc_a", ground - Vector3.UP * 0.04, Vector3(l / float(real[0]), 0.55, 0.55), atan2(-along.z, along.x))
		_:
			return false
	return true
