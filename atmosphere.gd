extends Node3D

# Solar time and the fronts are deterministic, including after loading.
# Solar cycle starts at 18:00. The weather cycle deliberately slips against it.
var clock := 0.0
## Vitesse de l'horloge (1 = journée de 240 s). La chasse libre la ralentit pour des nuits plus longues.
var pace := 1.0
var weather := "Les derniers feux"
var night := 0.0
var rainfall := 0.0
var gale := 0.0
var mist := 0.0
var storm := 0.0
var quality := 1
var sheltered := false
## Épouvante (Claude Inter, chasse) : 0 = nuits d'origine, 1 = nuits très sombres, brume noire et rougeâtre.
var dread := 0.0
## Rendu réaliste (Claude Inter, chasse) : faux par défaut, l'histoire garde sa lumière.
## Vrai : courbe filmique, contraste, brume plus légère et bleutée, soleil franc, ombres profondes, halo des lampes.
var real := false
var env := Environment.new()
var key := DirectionalLight3D.new()
var sky_mat := ShaderMaterial.new()
var field := MultiMeshInstance3D.new()
var dust := ShaderMaterial.new()
var rng := RandomNumberGenerator.new()
var tick := 1.0
var step_meter := 0.0
var bird_wait := 5.0
var thunder_wait := 3.0
var delay := -1.0
var _wet := 0.2
var flash := 0.0
var pipes: Array[AudioStreamPlayer3D] = []
var beds: Dictionary = {}
var bank: Dictionary = {}
var cursor := 0
var synthesizer := Thread.new()
const Trace = preload("res://common/trace.gd")
## Silence ajouté après chaque son synthétisé (images), voir CRASH-001.
const PAD_FRAMES := 64
const FRONTS := ["Accalmie","Brume","Pluie","Orage","Grand vent","Accalmie","Brume","Grand vent","Pluie"]
# Packed as rain, fog, wind, storm
const AIR := {
	"Accalmie":Vector4(0,0,0.18,0), "Brume":Vector4(0,0.9,0.25,0),
	"Pluie":Vector4(0.65,0.45,0.45,0), "Orage":Vector4(1,0.58,0.85,1),
	"Grand vent":Vector4(0,0.14,1,0)
}
const SKY_CODE = "
shader_type sky;
uniform sampler2D strata : repeat_enable, filter_linear;
uniform float bright;
uniform float dusk;
uniform float overcast;
uniform float drift;
uniform vec3 moon_dir;
uniform vec3 haze;
void sky() {
	vec3 r = EYEDIR;
	float h = max(r.y,0.);
	vec3 deep = mix(vec3(.045,.082,.14),vec3(.19,.44,.55),bright);
	deep = mix(deep,vec3(.16,.21,.29),dusk*.55);
	vec3 col = mix(haze,deep,smoothstep(.005,.56,h));
	vec3 sun = -moon_dir;
	float d = length(r-moon_dir);
	float s = length(r-sun);
	vec2 p = r.xz / (h+.16);
	float n = texture(strata,p*.17+vec2(drift,0.)).r*.8+texture(strata,p*.43+vec2(0.,drift*.3)).r*.2;
	float c = smoothstep(.48-overcast*.18,.74-overcast*.12,n)*smoothstep(.01,.15,h);
	col += vec3(.67,.32,.16)*exp(-s*4.)*(.42+.45*dusk);
	col += vec3(.28,.47,.51)*exp(-d*9.);
	col += vec3(.48,.62,.66)*.09*exp(-abs(d-.145)*100.);
	float grain=texture(strata,r.xy*9.).r;
	col=mix(col,vec3(.96,.96,.79)*(.74+.41*grain),1.-smoothstep(.048,.051,d));
	col=mix(col,vec3(1.,.91,.68),1.-smoothstep(.032,.037,s));
	vec2 uv=SKY_COORDS*vec2(670.,330.);
	vec2 q=fract(uv)-.5;
	float a=fract(sin(dot(floor(uv),vec2(12.451,91.174)))*1745.);
	col+=vec3(step(.983,a)*(1.-smoothstep(.015,.21,length(q)))*smoothstep(.08,.38,h)*(1.-bright)*.55);
	vec3 cloud=mix(deep*.65,mix(haze,vec3(.92,.84,.75),bright*.5),clamp(1.75-1.8*n,0.,1.));
	COLOR=mix(col,cloud,c*(.77+.2*overcast));
}"
const FIELD_CODE = "
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled;
uniform float t;
uniform float wet;
uniform float wind;
uniform vec3 origin;
varying float fade;
varying float drop;
void vertex(){
	vec3 seed=INSTANCE_CUSTOM.rgb;
	drop=step(.13,INSTANCE_CUSTOM.a);
	vec3 velocity=mix(vec3(.27,.13,.04),vec3(1.3,-12.,.34),drop);
	vec3 box=vec3(18.,10.,18.);
	vec3 offset=mod(seed*box+t*velocity-origin+box*.5,box)-box*.5;
	offset.x+=sin(t*1.9+seed.z*33.)*.18*(1.-drop);
	float spark=pow(.5+.5*sin(t*1.8+seed.x*34.),2.);
	fade=mix((1.-wet)*spark*.7,wet*.38,drop)*(1.-smoothstep(6.,9.,length(offset)))*smoothstep(.55,1.4,length(offset));
	vec2 quad=VERTEX.xy*mix(vec2(.033,.033),vec2(.012,.31),drop);
	VERTEX=offset+INV_VIEW_MATRIX[0].xyz*quad.x+vec3(-wind*.27,1.,0.)*quad.y;
}
void fragment() {
	ALBEDO=mix(vec3(1.,.77,.36),vec3(.56,.68,.77),drop);
	ALPHA=fade*(1.-smoothstep(.05,.51,length(UV-.5)));
}"

func _ready():
	rng.seed = 683
	var we := WorldEnvironment.new()
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	env.fog_light_energy = 1.0
	env.sky = Sky.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	var sh := Shader.new()
	sh.code = SKY_CODE
	sky_mat.shader = sh
	var noise := FastNoiseLite.new()
	noise.frequency = 0.038
	noise.fractal_octaves = 4
	var tex := NoiseTexture2D.new()
	tex.width = 128
	tex.height = 128
	tex.seamless = true
	tex.noise = noise
	sky_mat.set_shader_parameter("strata",tex)
	env.sky.sky_material = sky_mat
	we.environment = env
	add_child(we)
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 36.0
	add_child(key)
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_custom_data = true
	mesh.mesh = QuadMesh.new()
	mesh.instance_count = 900
	for i in range(mesh.instance_count):
		mesh.set_instance_transform(i,Transform3D.IDENTITY)
		mesh.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	field.multimesh = mesh
	field.custom_aabb = AABB(Vector3(-10,-6,-10), Vector3(20,12,20))
	var f := Shader.new()
	f.code = FIELD_CODE
	dust.shader = f
	field.material_override = dust
	field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(field)
	if real:
		# Ciel photographié et image froide, peu saturée (tournant réaliste, 2026-12-21).
		sky_mat.shader = preload("res://kit/sky/sky.gdshader")
		for n in ["jour","crepuscule","nuit","orage"]:
			sky_mat.set_shader_parameter(n,load("res://kit/sky/%s.jpg" % n))
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 1.12
		env.tonemap_white = 4.0
		env.adjustment_enabled = true
		env.adjustment_contrast = 1.1
		env.adjustment_saturation = 0.86
		env.fog_light_energy = 1.0
		key.directional_shadow_max_distance = 45.0
		key.shadow_blur = 1.4
	set_quality(quality)
	_illuminate()
	for i in 8:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 7
		p.max_distance = 52
		p.max_db = -3
		add_child(p)
		pipes.append(p)
	synthesizer.start(_synthesize)

func set_quality(index:int):
	quality = clampi(index,0,3)
	key.shadow_enabled = quality >= 2
	if real:
		env.glow_enabled = quality >= 3
		env.glow_intensity = 0.55
		env.glow_bloom = 0.04
		env.glow_hdr_threshold = 1.1
	if field.multimesh:
		field.multimesh.visible_instance_count = [84,310,580,900][quality]

func hour() -> String:
	var minute := posmod(1080+int(clock*6),1440)
	return "%02d:%02d" % [floori(minute/60.0),minute%60]

func _illuminate():
	var front := posmod(floori(clock/37),FRONTS.size())
	var k := smoothstep(29,37,fposmod(clock,37))
	weather = FRONTS[(front+int(k>0.5))%FRONTS.size()]
	var air: Vector4 = AIR[FRONTS[front]].lerp(AIR[FRONTS[(front+1)%FRONTS.size()]],k)
	rainfall=air.x
	mist=air.y
	gale=air.z
	storm=air.w
	var angle := clock*TAU/240
	var h := -sin(angle)
	var day := smoothstep(-0.36,0.32,h)
	night = 1-day
	var twilight := 1.0-smoothstep(0.02,0.43,absf(h))
	var fog := Color("355264").lerp(Color("c0d5d3"),day).lerp(Color("e3a98a"),twilight*0.8)
	fog = fog.lerp(Color("758895"),rainfall*0.46)
	var gloom := dread*night
	fog = fog.lerp(Color("140f12"),0.6*gloom)
	env.fog_density = 0.021+mist*0.047+night*0.008+0.014*gloom
	env.fog_light_color = fog
	env.ambient_light_color = Color("a6c4da").lerp(Color("f4edf1"),day).lerp(Color("6a6f86"),0.5*gloom)
	env.ambient_light_energy = (0.48+day*0.26)*(1.0-0.55*gloom)+flash*0.25
	key.light_color = Color("b3d9f8").lerp(Color("ffe4bc"),day).lerp(Color("ffd096"),twilight*0.6)
	key.light_energy = (0.68+0.53*day)*(1.0-rainfall*0.24)*(1.0-0.5*gloom)+flash
	key.rotation = Vector3(-0.49-absf(h)*0.61,-0.74+angle*0.65,0.0)
	sky_mat.set_shader_parameter("moon_dir",Vector3(-0.38*cos(angle),-h*0.73+0.17,-1.0).normalized())
	sky_mat.set_shader_parameter("drift",clock*0.002)
	sky_mat.set_shader_parameter("bright",day)
	sky_mat.set_shader_parameter("dusk",twilight)
	sky_mat.set_shader_parameter("haze",Vector3(fog.r,fog.g,fog.b))
	sky_mat.set_shader_parameter("overcast",rainfall)
	dust.set_shader_parameter("wet",rainfall)
	dust.set_shader_parameter("wind",gale)
	if real:
		_realize(day, twilight, gloom)

func _physics_process(dt):
	Trace.once("physique (atmosphère)")
	clock += dt*pace
	flash = move_toward(flash,0.0,dt*1.45)
	tick += dt
	var cam := get_viewport().get_camera_3d()
	if tick >= 0.125:
		tick = 0
		_illuminate()
		if cam:
			var a := cam.global_position
			sheltered = not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,a+Vector3.UP*12,1)).is_empty()
		_mix()
	if not cam:
		return
	var ear := cam.global_position
	if storm>0.55:
		thunder_wait -= dt
		if thunder_wait <= 0:
			thunder_wait = rng.randf_range(9,18)
			delay = rng.randf_range(0.45,1.4)
			flash = 0.48
	if delay >= 0:
		delay -= dt
		if delay < 0:
			effect("thunder",ear+Vector3(-7,4,-4))
	bird_wait -= dt
	if bird_wait <= 0:
		bird_wait = rng.randf_range(8,19)
		var call_name := "owl" if night>0.4 else "bird"
		if sheltered:
			call_name = "creak"
		effect(call_name,ear+Vector3(rng.randf_range(-10,10),2,rng.randf_range(-10,10)))
	var body = get_parent().get("player")
	if body is CharacterBody3D and body.is_on_floor():
		var vel: Vector3 = body.get_real_velocity()
		step_meter += Vector2(vel.x,vel.z).length()*dt
		if step_meter > 1.65:
			step_meter = 0.0
			effect(footing.call(body.global_position) if footing.is_valid() else ("wood" if sheltered else "step"),body.global_position)

func _process(_dt):
	var cam := get_viewport().get_camera_3d()
	if cam:
		field.global_position = cam.global_position
		field.visible = not sheltered
		dust.set_shader_parameter("origin",cam.global_position)
		dust.set_shader_parameter("t",clock)

const SON = preload("res://kit/son/banque.gd")
## Nature du sol sous un point (chasse) : renvoie "step", "stone", "wood", "puddle" ou "heavy".
var footing: Callable

func effect(kind:String,pos:Vector3):
	var clip:AudioStream = SON.pick(kind) if real else null
	if clip == null and not bank.has(kind):
		return
	var p := pipes[cursor]
	cursor = (cursor+1)%pipes.size()
	p.global_position = pos
	p.stream = clip if clip else bank[kind]
	p.pitch_scale = rng.randf_range(0.91,1.09)
	p.volume_db = -9 if kind in ["wood","step","bird","creak","owl","stone","puddle","heavy"] else -2
	if clip: p.volume_db += SON.gain(kind)
	Trace.once("son : " + kind)
	p.play()

func _mix():
	if synthesizer.is_started() and not synthesizer.is_alive():
		Trace.once("sons synthétisés")
		bank = synthesizer.wait_to_finish()
		for k in ["wind","rain","strings"]:
			var bed := AudioStreamPlayer.new()
			bed.volume_db = -60
			bed.stream = SON.pick({"wind":"wind","rain":"rain","strings":"night"}[k]) if real else bank[k]
			if bed.stream == null: bed.stream = bank[k]
			add_child(bed)
			beds[k] = bed
			Trace.once("son : ambiance " + k)
			bed.play()
	var roof := 0.34 if sheltered else 1.0
	var gain := {"wind":(0.19+0.37*gale)*roof,"rain":rainfall*0.46*roof,"strings":0.08+night*0.16+mist*0.08}
	if real: gain = {"wind":(0.24+0.6*gale)*roof,"rain":rainfall*0.7*roof,"strings":(0.02+night*0.34)*(1.0-rainfall*0.8)*(0.4 if sheltered else 1.0)}
	for k in beds:
		beds[k].volume_db = lerpf(beds[k].volume_db,linear_to_db(maxf(0.0001,gain[k])),0.24)

func _exit_tree():
	if synthesizer.is_started():
		synthesizer.wait_to_finish()

# Synthesis runs once off the render thread and touches no scene nodes.
static func _synthesize() -> Dictionary:
	var result := {}
	var noise := RandomNumberGenerator.new()
	noise.seed = 822
	var durations := {"wind":5.0,"rain":4.0,"strings":8.0,"transform":1.25,"whisper":1.3,"apparition":1.65,"roar":1.5,"ritual":3.0,"thunder":3.0,"owl":1.0,"creak":0.8,"step":0.19,"wood":0.23,"bird":0.36,"scream":1.2,"strike":0.5}
	for k in durations:
		var span:float = durations[k]
		var samples := int(12000*span)
		var buf := PackedByteArray()
		buf.resize(samples*2)
		var slow := 0.0
		var band := 0.0
		var looped:bool = k in ["wind","rain","strings"]
		for i in samples:
			var t := i/12000.0
			var u := t/span
			var w := TAU*t
			var n := noise.randf_range(-1,1)
			slow += (n-slow)*0.043
			band += (n-band)*0.32
			var y := 0.0
			match k:
				"wind": y=slow*(1.4+0.4*sin(TAU*u))+band*0.052
				"rain": y=0.28*band+0.087*n
				"strings": y=0.23*sin(w*82.375)+0.11*sin(w*123.5)+0.09*sin(w*164.875)+0.065*sin(w*174.625)*sin(PI*u)
				"transform": y=(sin(w*(54+48*t)+3*sin(w*30))*0.31+slow*1.6)*sin(PI*u)
				"whisper": y=(band-slow)*0.71*pow(sin(PI*u),2)*(0.65+0.35*cos(w*4))+0.07*sin(w*(310-70*t))*sin(PI*u)
				"apparition": y=(0.22*sin(w*(394-36*t))+0.17*sin(w*(402-37*t))+0.13*band)*sin(PI*u)
				"roar": y=(sin(w*(91-19*t)+2.8*sin(w*43))*0.36+slow*1.8)*exp(-2.1*t)
				"ritual": y=(0.24*sin(w*196)+0.18*sin(w*294)+0.08*sin(w*499)+0.09*sin(w*199))*exp(-1.1*t)
				"thunder": y=(slow*3.2+0.24*sin(w*(52-3*t)))*exp(-1.4*t)
				"owl": y=0.32*sin(w*(420-48*t)+sin(w*5))*pow(sin(2*PI*u),4)
				"bird": y=0.19*sin(w*(1810-430*t)+7*sin(w*8))*pow(sin(2*PI*u),2)
				"creak": y=0.18*sin(w*(217+24*t)+2*sin(w*23))*sin(PI*u)
				"step": y=(0.65*band+0.28*sin(w*108))*exp(-20*t)
				"wood": y=(0.32*sin(w*170)+0.23*sin(w*467)+slow)*exp(-20*t)
				"scream": y=(0.30*sin(w*(760+260*sin(w*5.5))+1.5*sin(w*11))+0.20*band)*pow(sin(PI*u),0.6)*(1.0-0.5*u)
				"strike": y=(0.9*band+0.5*slow*3.0+0.25*sin(w*(70-40*t)))*exp(-9*t)
			y *= minf(1,t*125)*minf(1,(span-t)*35)
			buf.encode_s16(i*2,int(clampf(y,-0.9,0.9)*32767))
		# CRASH-001 (Claude) : Godot 4.5 lit l'image d'indice loop_end incluse. loop_end = samples
		# lisait 2 octets après le tampon : plantage natif (SIGSEGV, fil AudioTrack) sur Android 15,
		# où les grands tampons touchent une page protégée. Dernière image valide + marge de silence.
		buf.resize((samples + PAD_FRAMES)*2)
		var sample := AudioStreamWAV.new()
		sample.mix_rate = 12000
		sample.format = AudioStreamWAV.FORMAT_16_BITS
		sample.data = buf
		if looped:
			sample.loop_mode = AudioStreamWAV.LOOP_FORWARD
			sample.loop_end = samples - 1
		result[k] = sample
	return result

func _realize(day: float, twilight: float, gloom: float) -> void:
	## Lumière réaliste (chasse) : jour couvert et froid, crépuscule cuivré, nuit de lune bleue où l'on devine tout
	## sans rien voir net. La pluie mouille le sol et les murs, qui sèchent lentement ensuite.
	var fog := Color("1f2a36").lerp(Color("8d989c"),day).lerp(Color("80695c"),twilight*0.6)
	fog = fog.lerp(Color("59646b"),rainfall*0.5*day).lerp(Color("10151c"),0.4*gloom)
	env.fog_light_color = fog
	env.fog_density = 0.0075+mist*0.036+night*0.009+rainfall*0.007+0.01*gloom
	env.ambient_light_color = Color("6f86a6").lerp(Color("c3ccd2"),day).lerp(Color("a08c86"),twilight*0.4)
	env.ambient_light_energy = (0.62+day*0.1)*(1.0-0.12*gloom)+flash*0.35
	key.light_color = Color("a9c6ea").lerp(Color("fff3e2"),day).lerp(Color("ffb987"),twilight*0.65)
	key.light_energy = (0.95+0.12*day)*(1.0-rainfall*0.55)*(1.0-0.08*gloom)*(1.0-mist*0.35)+flash*1.6
	sky_mat.set_shader_parameter("haze",Vector3(fog.r,fog.g,fog.b))
	sky_mat.set_shader_parameter("flash",flash)
	sky_mat.set_shader_parameter("dread",gloom)
	_wet = maxf(move_toward(_wet,0.12,0.0009),rainfall*0.95)
	RenderingServer.global_shader_parameter_set("wet",_wet)
	RenderingServer.global_shader_parameter_set("ciel",Color("16202b").lerp(Color("98a3a8"),day))
	RenderingServer.global_shader_parameter_set("wind",0.15+0.85*gale)
