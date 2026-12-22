extends CanvasLayer
signal action(id:String)
var player
## Direction Cyanotype (DIRECTION.md) : INK = bleu de Prusse, PAPER = papier, COPPER = demi-teinte, MIST = papier vieilli.
const Look = preload("res://studio/look.gd")
const INK = Color(0.118,0.247,0.4,0.95)
const PAPER = Color(0.933,0.914,0.867)
const COPPER = Color(0.624,0.722,0.831)
const MIST = Color(0.788,0.749,0.659)
const NIGHT = Color(0.063,0.129,0.227)
var page = "title"
var parent_page = "title"
var objective = "Écoutez les voix du village."
var stats = ""
var journal = ""
var hero = Vector3.ZERO
var witnesses = []
var den = null
var sites = []
var notes = []
var note_on = false
var end_title = ""
var end_body = ""
var root:Control
var mission:Label
var metrics:Label
var notice:Label
var last_msg = ""
var until = 0.0
var seconds = 0.0
var buttons:Array[Button] = []
var fingers = {}
var cfg = ConfigFile.new()
var sensitivity = 2
var first = false
var rate = 60
var quality = 2
var silent = false
var calm = false   # UI-005 : mouvement réduit (intro en simple fondu, emblème immobile)
const SETTINGS = "user://field.cfg"
const STEPS = [0.5,0.75,1.0,1.25,1.5,2.0]
const SCALES = [0.60,0.78,0.92,1.0]
var emblem:Control
## Textes et commandes propres au mode de jeu (les valeurs par défaut sont celles de l'histoire « Les quatre voix »).
## Carte détaillée fournie par le jeu (Claude Inter, chasse) : Callable(control, côté en px). Vide = carte simple.
var atlas := Callable()
var controls = [["Interagir","interact",false],["Muer","transform",false],["Choisir","cycle",false],["Invoquer","power",true]]
var texts = {
	"file":"DOSSIER    001     /     LES QUATRE VOIX",
	"tagline":"Quatre voix ont gardé votre souvenir.\nRetrouvez-les sous votre autre peau.",
	"enter":"Entrer dans le village",
	"targets":"Voix restantes",
	"goal":"□ Rituel",
	"site":"○ Lieu étrange",
	"help":"Écoutez chaque témoin sous forme humaine. Muez, puis invoquez à proximité. Au terme du parcours, votre forme au rituel décide du sort du village.",
}

func _ready():
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().quit_on_go_back = false
	if cfg.load(SETTINGS)==OK:
		for key in ["sensitivity","quality","first","rate","silent","calm"]:
			var v = cfg.get_value("options",key,get(key))
			if typeof(v)==typeof(get(key)): set(key,v)
	sensitivity=clampi(sensitivity,0,5)
	quality=clampi(quality,0,3)
	if rate != 30: rate=60
	apply()
	show_page("title")
	get_viewport().size_changed.connect(redraw)

func apply():
	Engine.max_fps=rate
	var atmosphere=get_parent().get_node_or_null("Atmosphere")
	if atmosphere and atmosphere.has_method("set_quality"): atmosphere.set_quality(quality)
	get_viewport().scaling_3d_scale=SCALES[quality]
	AudioServer.set_bus_mute(0,silent)
	if is_instance_valid(player):
		player.sensitivity=STEPS[sensitivity]
		player.first_person=first

func status(o:String,s:String,j:String):
	objective=o
	stats=s
	journal=j
	if is_instance_valid(mission): mission.text=o
	if is_instance_valid(metrics): metrics.text=short_stats()

func short_stats()->String:
	## En jeu, la forme se voit à l'écran : sans elle, la ligne tient toujours sur sa hauteur.
	var i:=stats.find(" · ")
	return stats.substr(i+3) if i>0 else stats

func track(h:Vector3,w:Array,lair=null,places:=[]):
	## places : [[position, résolu], ...] pour les lieux déjà découverts.
	hero=h
	witnesses=w.duplicate()
	den=lair
	sites=places.duplicate()

func note(msg:String):
	## Message différé (quêtes) : affiché quand le message en cours a fini, sans l'écraser.
	if msg=="" or msg in notes:return
	if notes.size()>=4:notes.pop_front()
	notes.append(msg)

func toast(msg:String):
	## Message immédiat. S'il interrompt un message de quête encore lisible, celui-ci revient ensuite (UI-002).
	if note_on and until>1.0 and not last_msg in notes: notes.push_front(last_msg)
	note_on=false
	show_msg(msg,4.8)

func show_msg(msg:String,seconds:float):
	last_msg=msg
	until=seconds
	if is_instance_valid(notice):
		notice.text=msg
		notice.show()

func read(title:String,body:String):
	## Lecture d'un document trouvé (chasse, Claude Inter) : titre et texte qui défile, puis retour au jeu.
	end_title=title
	end_body=body
	show_page("read")

func ending(title:String,body:String):
	end_title=title
	end_body=body
	show_page("ending")

func _process(dt):
	seconds+=dt
	if page=="title" and is_instance_valid(emblem) and not calm: emblem.modulate.a=0.7+0.24*sin(seconds*1.15)
	if page=="play" and until>0:
		until-=dt
		if until<=0 and is_instance_valid(notice): notice.hide()
	if page=="play" and until<=0 and notes.size():
		show_msg(notes.pop_front(),5.6)
		note_on=true

func show_page(id):
	page=id
	get_tree().paused=id!="play"
	redraw()

func place(c,x,y,w,h):
	root.add_child(c)
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	c.position=Vector2(x,y)
	c.size=Vector2(w,h)
	return c

func label_at(s,x,y,w,h,n,col=PAPER):
	var l=Label.new()
	l.size=Vector2(w,h)
	l.add_theme_font_size_override("font_size",n)
	if n>=30: l.add_theme_font_override("font",Look.font(Look.TITLE_FONT))
	l.add_theme_color_override("font_color",col)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	place(l,x,y,w,h)
	l.text=s
	return l

func slab(x,y,w,h,col):
	var s=ColorRect.new()
	s.color=col
	place(s,x,y,w,h)
	return s

func panel(x,y,w,h,grain=0.13):
	## Fiche d'archive : aplat bleu de Prusse, ombre de repérage, trame d'impression.
	slab(x+3,y+3,w,h,NIGHT)
	slab(x,y,w,h,INK)
	slab(x,y,w,h,Color.WHITE).material=Look.trame(Color(PAPER,grain))

func box(fill,border):
	var sb=Look.plate(fill)
	sb.border_color=border
	sb.set_border_width_all(0)
	return sb

func btn(s,id,x,y,w,h,hot=false):
	var b=Button.new()
	b.text=s.to_upper()
	b.set_meta("id",id)
	b.add_theme_font_override("font",Look.font(Look.TITLE_FONT))
	b.add_theme_font_size_override("font_size",14)
	# Aplat papier à texte bleu ; bouton principal bleu à filet papier. À l'appui, la couche décalée revient en place.
	var face=Look.plate(Color(INK,1.0) if hot else PAPER)
	if hot:
		face.border_color=PAPER
		face.set_border_width_all(2)
		face.set_expand_margin_all(0)
	var down=face.duplicate()
	down.shadow_offset=Vector2.ZERO
	for key in ["normal","hover"]: b.add_theme_stylebox_override(key,face)
	for key in ["pressed","hover_pressed"]: b.add_theme_stylebox_override(key,down)
	var focus=Look.plate(Color.TRANSPARENT,false)
	focus.border_color=COPPER
	focus.set_border_width_all(3)
	focus.set_expand_margin_all(3)
	b.add_theme_stylebox_override("focus",focus)
	for key in ["font_color","font_focus_color","font_hover_color","font_pressed_color"]:
		b.add_theme_color_override(key,PAPER if hot else Color(INK,1.0))
	place(b,x,y,w,h)
	b.mouse_filter=Control.MOUSE_FILTER_STOP
	b.focus_mode=Control.FOCUS_NONE if page=="play" else Control.FOCUS_ALL
	b.pressed.connect(dispatch.bind(id))
	buttons.append(b)

func seal(c:Control):
	## Symbole du jeu : la cloche sans battant, sur des ondes d'eau.
	for i in range(9):
		var r=40+i*13
		c.draw_arc(Vector2(0,70),r,PI*1.08,PI*1.92,40,Color(COPPER,0.55-i*0.05),1.4,true)
		c.draw_arc(Vector2(0,70),r,PI*0.12,PI*0.88,40,Color(COPPER,0.35-i*0.03),1.2,true)
	var side=PackedVector2Array()
	for i in 25:
		var t=i/24.0
		side.append(Vector2(-lerpf(14,48,pow(t,1.8)),lerpf(-80,0,t)))
	var shape=side.duplicate()
	for i in range(side.size()-1,-1,-1): shape.append(Vector2(-side[i].x,side[i].y))
	shape.append(side[0])
	c.draw_polyline(shape,PAPER,3.0,true)
	c.draw_line(Vector2(-56,0),Vector2(56,0),PAPER,3.0,true)
	c.draw_rect(Rect2(-7,-96,14,16),PAPER,false,3.0)

func chart(c:Control):
	for i in range(-5,6):
		var shade=COPPER if i==0 else Color(COPPER,0.22)
		c.draw_line(Vector2(-120,i*22),Vector2(120,i*22),shade)
		c.draw_line(Vector2(i*22,-120),Vector2(i*22,120),shade)
	if texts["goal"]!="": c.draw_rect(Rect2(-7,-84,14,14),PAPER,false,2)
	for v in witnesses:
		c.draw_circle(Vector2(v.x,v.z)*2.2,5,COPPER)
	if den is Vector3:
		var d=Vector2(den.x,den.z)*2.2
		c.draw_colored_polygon(PackedVector2Array([d+Vector2(0,-8),d+Vector2(7,0),d+Vector2(0,8),d+Vector2(-7,0)]),MIST)
	for site in sites:
		var q=Vector2(site[0].x,site[0].z)*2.2
		if site[1]: c.draw_circle(q,6,MIST)
		else: c.draw_arc(q,6,0,TAU,16,MIST,2)
	var p=Vector2(hero.x,hero.z)*2.2
	c.draw_circle(p,8,NIGHT)
	c.draw_circle(p,5,PAPER)

func redraw():
	if not is_inside_tree(): return
	if is_instance_valid(root):
		root.hide()
		root.queue_free()
	root=Control.new()
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.theme=Look.theme()
	buttons.clear()
	fingers.clear()
	mission=null
	metrics=null
	notice=null
	var w=get_viewport().get_visible_rect().size.x
	var h=get_viewport().get_visible_rect().size.y
	var y=(h-540)*0.5
	if page=="play":
		panel(23,18,406,112,0.06)
		slab(23,18,4,112,PAPER)
		metrics=label_at(short_stats(),39,22,375,23,13,COPPER)
		mission=label_at(objective,39,46,373,78,15)
		mission.vertical_alignment=VERTICAL_ALIGNMENT_TOP
		btn("Plan","map",w-184,18,74,48)
		btn("Pause","pause",w-102,18,78,48)
		# Cinquième emplacement (Claude Inter) : « Sauter », au-dessus de la grappe, sous le pouce droit.
		var slots=[[w-250,h-144,108,54],[w-134,h-144,110,54],[w-250,h-82,108,56],[w-134,h-82,110,56],[w-134,h-206,110,54]]
		for k in mini(5,controls.size()):
			var c=controls[k]
			btn(c[0],c[1],slots[k][0],slots[k][1],slots[k][2],slots[k][3],c[2])
		notice=label_at(last_msg,23,138,406,74,15)
		notice.add_theme_stylebox_override("normal",Look.plate(PAPER))
		notice.add_theme_color_override("font_color",Color(INK,1.0))
		notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		notice.visible=until>0
		return
	slab(0,0,w,h,Color(NIGHT,0.42))
	slab(0,0,475,h,INK)
	slab(0,0,475,h,Color.WHITE).material=Look.trame()
	slab(475,0,3,h,NIGHT)
	label_at("A R C H I V E S    /    PHÉNOMÈNES FORESTIERS",36,y+20,398,26,13,COPPER)
	slab(36,y+58,396,1,Color(COPPER,0.6))
	var names={"pause":"Interlude","map":"Relevé de terrain","journal":"Dépositions","options":"Réglages","reset":"Effacer le dossier ?","ending":end_title,"read":end_title}
	if names.has(page): label_at(names[page],36,y+63,400,60,32)
	match page:
		"title":
			label_at(texts["file"],36,y+84,395,29,14,MIST)
			label_at("THE THING",33,y+118,420,70,50)
			label_at("IN THE WOODS",33,y+180,425,62,40)
			if texts.has("creature"): label_at(texts["tagline"],36,y+250,400,68,15,MIST)
			else: label_at(texts["tagline"],36,y+268,400,90,16,MIST)
			if texts.has("creature"): btn(texts["creature"],"creature",36,y+322,393,50)
			btn(texts["enter"],"play",36,y+383,246,55,true)
			btn("Réglages","options",292,y+383,137,55)
			label_at("ENQUÊTE SOLO     /     HORS LIGNE",36,y+469,396,29,13,COPPER)
			emblem=place(Control.new(),(w+475)*0.5,h*0.5,1,1)
			emblem.draw.connect(seal.bind(emblem))
		"pause":
			label_at(stats,36,y+123,396,37,17,COPPER)
			btn("Reprendre","play",36,y+172,390,53,true)
			btn("Journal","journal",36,y+237,190,51)
			btn("Plan","map",238,y+237,188,51)
			btn("Sauvegarder","save",36,y+300,190,51)
			btn("Réglages","options",238,y+300,188,51)
			if texts.has("creature"):
				# Chasse (Claude Inter) : changer de créature en cours de partie, sans repasser par le titre.
				btn("Nouvelle partie","reset",36,y+363,190,51)
				btn("Créature suivante","creature",238,y+363,188,51)
				label_at(texts["creature"]+"\nPouce gauche pour marcher, droit pour regarder. Sauter : bouton ou Espace.",36,y+428,389,72,15,MIST)
			else:
				btn("Nouvelle partie","reset",36,y+363,390,51)
				label_at("Pouce gauche pour marcher, droit pour regarder. Choisir change le pouvoir à invoquer.",36,y+441,389,62,16,MIST)
		"options":
			btn("Sensibilité   /   %d %%"%int(STEPS[sensitivity]*100),"sens",36,y+122,390,48)
			btn("Vue   /   "+("subjective" if first else "extérieure"),"view",36,y+176,390,48)
			btn("Résolution 3D   /   %d %%"%roundi(SCALES[quality]*100),"qual",36,y+230,390,48)
			btn("Limite   /   %d images par seconde"%rate,"fps",36,y+284,390,48)
			btn("Son   /   "+("coupé" if silent else "actif"),"mute",36,y+338,390,48)
			btn("Mouvement réduit   /   "+("oui" if calm else "non"),"calm",36,y+392,390,48)
		"map" when atlas.is_valid():
			var a=place(Control.new(),(w+475)*0.5,h*0.5,1,1)
			var side=minf(w-475-24,h-24)
			a.draw.connect(func(): atlas.call(a,side))
			label_at(texts.get("legend",""),36,y+120,396,320,14,MIST)
		"map":
			var c=place(Control.new(),235,y+268,1,1)
			c.draw.connect(chart.bind(c))
			label_at("N",227,y+118,40,24,15,COPPER)
			label_at("Vous",72,y+399,90,31,16,PAPER)
			label_at(texts["targets"],165,y+399,142,31,16,COPPER)
			if texts["goal"]!="": label_at(texts["goal"],321,y+399,96,31,16)
			if den is Vector3: label_at("◇ Repaire",321,y+423,110,26,15,MIST)
			if sites.size(): label_at(texts["site"],165,y+423,152,26,15,MIST)
		"journal":
			var scroll=ScrollContainer.new()
			place(scroll,36,y+137,388,288)
			scroll.mouse_filter=Control.MOUSE_FILTER_STOP
			scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
			var l=Label.new()
			l.text=journal+"\n\n"+texts["help"]
			l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			scroll.add_child(l)
		"read":
			var rs=ScrollContainer.new()
			place(rs,36,y+137,388,300)
			rs.mouse_filter=Control.MOUSE_FILTER_STOP
			rs.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
			var rl=Label.new()
			rl.text=end_body
			rl.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			rl.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			rs.add_child(rl)
			btn("Reprendre","play",36,y+454,390,51,true)
		"reset":
			label_at("La progression sauvegardée sera remplacée.",36,y+165,380,65,20)
			btn("Conserver ma partie","back",36,y+320,390,56,true)
			btn("Effacer et recommencer","confirm",36,y+392,390,53)
		"ending":
			label_at(end_body,36,y+147,389,195,21)
			btn("Explorer librement","play",36,y+430,390,55,true)
	if page in ["journal","map","options"]: btn("Retour","back",36,y+454,390,51,true)
	if buttons.size(): buttons[0].grab_focus()

func dispatch(id):
	match id:
		"interact","transform","power","cycle","attack","jump":
			if page=="play": action.emit(id)
		"creature":
			if page in ["title","pause"]: action.emit(id)
		"save","confirm":
			show_page("play")
			action.emit("save" if id=="save" else "reset")
		"options","map","journal","reset":
			parent_page=page
			show_page(id)
		"back":
			if page=="title": return
			if page=="play": show_page("pause")
			elif page in ["pause","ending","read"]: show_page("play")
			else: show_page(parent_page)
		"play","pause": show_page(id)
		_:
			match id:
				"sens": sensitivity=(sensitivity+1)%6
				"qual": quality=(quality+1)%4
				"fps": rate=90-rate
				"view": first=not first
				"mute": silent=not silent
				"calm": calm=not calm
			apply()
			for k in ["sensitivity","quality","first","rate","silent","calm"]: cfg.set_value("options",k,get(k))
			if cfg.save(SETTINGS)!=OK: toast("Réglages temporaires, écriture impossible.")
			redraw()
			for b in buttons:
				if b.get_meta("id")==id: b.grab_focus()

func _notification(what):
	if not is_inside_tree(): return
	if what==NOTIFICATION_WM_GO_BACK_REQUEST: dispatch("back")
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT] and page=="play": show_page("pause")

func _input(e):
	var id=""
	if e is InputEventMouseButton and e.device==-1:
		get_viewport().set_input_as_handled()
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			for b in buttons:
				if b.get_global_rect().has_point(e.position):
					fingers[e.index]=b
					b.modulate=Color(0.86,0.9,0.95)
					get_viewport().set_input_as_handled()
					break
		elif fingers.has(e.index):
			var b=fingers[e.index]
			fingers.erase(e.index)
			b.modulate=Color.WHITE
			if not e.canceled and b.get_global_rect().has_point(e.position): id=b.get_meta("id")
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE: id="back"
		elif page=="play":
			# Espace saute quand le jeu propose le saut (la chasse) ; le pouvoir passe alors sur C.
			var jumps=controls.any(func(c): return c[1]=="jump")
			id={KEY_E:"interact",KEY_F:"transform",KEY_SPACE:"jump" if jumps else "power",KEY_C:"power",KEY_R:"cycle",KEY_Q:"attack",KEY_M:"map"}.get(e.keycode,"")
	if e is InputEventJoypadButton and e.pressed:
		if e.button_index==JOY_BUTTON_START: id="back"
		elif page=="play": id={JOY_BUTTON_A:"interact",JOY_BUTTON_B:"transform",JOY_BUTTON_X:"power",JOY_BUTTON_Y:controls[2][1] if controls.size()>2 else "cycle",JOY_BUTTON_RIGHT_SHOULDER:"jump"}.get(e.button_index,"")
		elif e.button_index==JOY_BUTTON_B: id="back"
		elif e.button_index==JOY_BUTTON_A:
			for b in buttons:
				if b.has_focus(): id=b.get_meta("id")
	if id!="":
		get_viewport().set_input_as_handled()
		dispatch(id)
