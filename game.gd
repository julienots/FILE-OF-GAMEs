extends Node3D
## Les voix du déversoir. Les rues sont réservées aux parcours des témoins.
const NAMES=["Alma","Soline","Basile","Noé"]
const ROLES=["Porteuse de courrier","Sonneuse","Meunier","Gardien des eaux"]
const LINES=["J'ai livré quatre lettres. Les enveloppes étaient pleines d'eau.","La cloche n'a plus de battant. Ce matin elle a prononcé mon nom.","On avait promis de ne jamais ouvrir la vanne. J'ai gardé la clé.","On a noyé le vieux bourg pour sauver celui-ci. Qui sauvera leurs voix ?"]
const FRIGHTS=["Une lettre… avec ma voix dedans !","Elle sonne sous mes pieds !","Je rends la clé ! Reprends-la !","L'eau monte dans les miroirs !"]
const POWERS=["Murmure","Double","Clameur"]
const SOUNDS=["whisper","apparition","roar"]
const AXES=[Vector3.BACK,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD]
const ALTAR=Vector3(0,0,-35)
const FILE="user://deversoir"
var player=preload("res://player.gd").new()
var air=preload("res://atmosphere.gd").new()
var ui=preload("res://ui.gd").new()
var people=[]
var heard=0
var claimed=0
var endings=0
var selected=0
var cooldown=0.0
var poll=0.0
var save_timer=0.0
var event_timer=30.0
var gathering=0.0
var generation=0
var ready_to_save=false
var secret=0
const HOMES=[Vector3(-11,0,-10),Vector3(11,0,10),Vector3(-11,0,24)]
const NOTES=["Registre 1891. Quatre noms grattés, une seule adresse.","Facture du clocher. Battant remplacé par une clé de vanne.","Carte postale. Au dos, le lac est dessiné comme une bouche."]
var relics=[]
func _ready():
	add_child(preload("res://world.gd").new())
	player.name="Player"
	player.position=Vector3(0,0.2,6)
	add_child(player)
	air.name="Atmosphere"
	add_child(air)
	for i in 4:
		var model=preload("res://models.gd").new()
		model.variant=i+1
		model.position=AXES[i]*(2.2+i*4.2)
		add_child(model)
		var tag=Label3D.new()
		tag.position.y=2.25
		tag.text=NAMES[i]
		tag.font_size=42
		tag.pixel_size=0.004
		tag.modulate=Color("ffe0ab")
		tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		tag.visibility_range_end=15
		model.add_child(tag)
		people.append({"model":model,"fear":0.0,"wait":5.0,"out":false,"flight":0.0,"tag":tag,"last":-1})
	for i in 3:
		relics.append(ring(HOMES[i]+Vector3.UP*1.3,0.24,Color("ffc662"),true))
	for i in 3:
		ring(ALTAR+Vector3.UP*2.4,1.3+i*.23,Color("e9b66a"),true).rotation.y=i*.49
	ui.player=player
	ui.action.connect(action)
	add_child(ui)
	restore()
	ready_to_save=true
	refresh()

func ring(pos:Vector3,r:float,color:Color,vertical:bool=false)->MeshInstance3D:
	var node=MeshInstance3D.new()
	var mesh=TorusMesh.new()
	mesh.inner_radius=r-0.035
	mesh.outer_radius=r
	mesh.rings=32
	mesh.ring_segments=6
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=color
	mesh.material=mat
	node.mesh=mesh
	node.position=pos
	if vertical: node.rotation.x=PI/2
	add_child(node)
	return node

func count_bits(mask:int)->int:
	var n=0
	for i in 4: n+=(mask>>i)&1
	return n

func closest(fresh:bool=false)->int:
	var best=-1
	var reach=10000.
	for i in 4:
		if fresh and claimed&(1<<i): continue
		var d=distance(i)
		if d<reach:
			best=i
			reach=d
	return best

func distance(i:int)->float:
	return player.position.distance_to(people[i].model.position)

func _process(dt):
	cooldown=maxf(0,cooldown-dt)
	gathering=maxf(0,gathering-dt)
	event_timer-=dt
	if event_timer<0:
		event_timer=randf_range(38,64)
		if randf()<.55:
			gathering=14
			ui.toast("La cloche appelle les témoins au carrefour.")
			air.effect("ritual",Vector3.ZERO)
		else:
			var i=randi()%4
			people[i].fear=minf(100,people[i].fear+18)
			ui.toast(NAMES[i]+" a entendu son nom dans les canalisations.")
			air.effect("whisper",people[i].model.position)
	for i in 4:
		var p=people[i]
		p.wait-=dt
		p.flight-=dt
		p.fear=maxf(0,p.fear-dt*.17)
		p.model.fright=p.fear*.01
		var panic=p.flight>0
		if not panic and (p.wait>0 or distance(i)<3.7): continue
		var endpoint=22.0 if air.clock<120 else 16.0
		var goal:Vector3=AXES[i]*(endpoint if (p.out and gathering<=0) or panic else 2.0)
		var path:Vector3=goal-p.model.position
		if path.length()<.04:
			p.out=not p.out
			p.wait=2+i
		else:
			p.model.rotation.y=lerp_angle(p.model.rotation.y,atan2(-path.x,-path.z),1-exp(-dt*8))
			p.model.position=p.model.position.move_toward(goal,(3.1 if panic else .72+.12*i)*dt)
	poll-=dt
	if poll<0:
		poll=.28
		refresh()
	save_timer+=dt
	if save_timer>16:
		save_timer=0
		save_game()

func action(id:String):
	if not ready_to_save:return
	match id:
		"interact": talk()
		"transform":
			player.monster=not player.monster
			air.effect("transform",player.position)
		"power": cast()
		"cycle":
			selected=(selected+1)%(mini(2,count_bits(claimed))+1)
			ui.toast(POWERS[selected]+(" · Réveillez un écho pour débloquer Double." if claimed==0 else ""))
		"reset":
			heard=0
			claimed=0
			endings=0
			secret=0
			selected=0
			cooldown=0
			player.position=Vector3(0,0.2,6)
			player.monster=false
			for i in 4:
				people[i].fear=0.
				people[i].last=-1
				people[i].model.position=AXES[i]*(2.2+i*4.2)
		"save":
			if save_game(): ui.toast("Registre sauvegardé.")
			return
		_: return
	refresh()
	save_game()

func relic_near()->int:
	for i in 3:
		if not (secret&(1<<i)) and player.position.distance_to(HOMES[i])<3.2:return i
	return -1

func talk():
	var s=relic_near()
	if s>=0:
		secret|=1<<s
		ui.toast(NOTES[s])
		return
	if player.position.distance_to(ALTAR)<4:
		if claimed!=15:
			ui.toast("Quatre voix doivent répondre à la cloche.")
			return
		air.effect("ritual",ALTAR)
		if player.monster:
			endings|=2
			ui.ending("La cinquième voix","Tu gardes les noms noyés dans ta gorge. Chaque soir, les quatre témoins reviennent t'écouter au bord du lac. Le village croit encore entendre une cloche.")
		else:
			endings|=1
			ui.ending("Le registre ouvert","Tu inscris les noms noyés au fronton du village. Au matin, les lettres cessent de pleuvoir. Pour la première fois, la cloche attend qu'une main la sonne.")
		return
	var i=closest(true)
	if i<0 or distance(i)>4:i=closest()
	if distance(i)>4:ui.toast("Approche un témoin ou un anneau doré.")
	elif player.monster:ui.toast("Reprends visage humain pour parler.")
	else:
		ui.toast(NAMES[i]+" · "+LINES[i])
		heard|=1<<i
		people[i].wait=6

func cast():
	if not player.monster:
		ui.toast("Change de forme pour manifester une voix.")
		return
	if cooldown>0:return
	cooldown=[1.6,2.7,4.5][selected]
	var radius:float=[6.,10.,15.][selected]
	air.effect(SOUNDS[selected],player.position)
	var wave=ring(player.position+Vector3.UP*.24,0.65,Color("91e7de"))
	var t=create_tween()
	t.tween_property(wave,"scale",Vector3(radius/.65,1,radius/.65),.56)
	t.tween_callback(wave.queue_free)
	if selected==1:
		var echo=preload("res://models.gd").new()
		echo.position=people[closest()].model.position+Vector3.RIGHT if distance(closest())<=radius else player.position+Vector3.RIGHT
		add_child(echo)
		echo.monster=true
		var v=create_tween()
		v.tween_interval(.9)
		v.tween_property(echo,"scale",Vector3(.02,2,.02),.35)
		v.tween_callback(echo.queue_free)
	var msg="Le bois seul te répond. Rapproche-toi."
	var previous=count_bits(claimed)
	for i in 4:
		if distance(i)>radius: continue
		var p=people[i]
		p.fear=minf(100,p.fear+([42,56,72][selected]-i*2)*(0.78 if p.last==selected else 1.))
		p.last=selected
		p.model.pulse()
		p.flight=1.1
		var peer=people[(i+1)%4]
		if p.model.position.distance_to(peer.model.position)<16:peer.fear=minf(100,peer.fear+9)
		msg=NAMES[i]+" · "+FRIGHTS[i]
		if heard&(1<<i) and p.fear>=60:claimed|=1<<i
	if previous<count_bits(claimed):
		selected=mini(2,count_bits(claimed))
		msg="Écho recueilli · %d/4 · %s"%( [count_bits(claimed),POWERS[selected]] )
	ui.toast(msg)

func refresh():
	var i=closest(true)
	var objective="Rejoins les anneaux au nord. Ta forme décidera du rituel."
	if i>=0:
		objective=("%s · %d m · "%[NAMES[i],roundi(distance(i))])
		if heard&(1<<i):
			objective+="Manifeste ta voix (%d/60)"%int(people[i].fear) if player.monster else "Change de forme"
		else:
			objective+="Redeviens humain" if player.monster else "Approche et parle"
	if relic_near()>=0: objective="Archive à portée · interagis"
	var stats="%s · %d/4 · %s"%["Créature" if player.monster else "Humain",count_bits(claimed),POWERS[selected]]
	if cooldown>0:stats+=" · %.1f s"%cooldown
	var journal="Quatre voix du bourg englouti hantent le déversoir. Écoute les témoins, puis éveille leur souvenir en portant leur peur à 60. Aux anneaux du nord, choisis qui parlera pour les disparus.\n"
	var pins=[]
	for j in 4:
		var done=bool(claimed&(1<<j))
		if not done: pins.append(people[j].model.position)
		people[j].tag.text=NAMES[j]+(" ◇" if done else "")
		journal+="\n%s · %s · %s\n"%[NAMES[j],ROLES[j],"Écho recueilli" if done else "Peur %d"%people[j].fear]
		if heard&(1<<j):journal+=LINES[j]+"\n"
	for j in 3:
		relics[j].visible=not (secret&(1<<j))
		journal+="\n"+(NOTES[j] if secret&(1<<j) else "Archive cachée dans une maison.")
	journal+="\n\nFins découvertes · %d/2"%count_bits(endings)
	ui.status(objective,stats,journal)
	ui.track(player.position,pins)

func save_game()->bool:
	var fears=[]
	for p in people:fears.append(p.fear)
	var state=[1,generation+1,heard,claimed,endings,secret,selected,int(player.monster),player.position.x,player.position.z,air.clock]+fears
	var f=FileAccess.open(FILE+str((generation+1)%2),FileAccess.WRITE)
	if f:
		var data=JSON.stringify(state)
		f.store_line(data.sha256_text())
		f.store_string(data)
		f.flush()
		if f.get_error()==OK:
			generation+=1
			return true
	ui.toast("Impossible d'écrire le registre.")
	return false

func restore():
	for slot in 2:
		var f=FileAccess.open(FILE+str(slot),FileAccess.READ)
		if not f or f.get_length()>4096:continue
		var check=f.get_line()
		var data=f.get_buffer(f.get_length()-f.get_position()).get_string_from_utf8()
		if check!=data.sha256_text():continue
		var a=JSON.parse_string(data)
		if not a is Array or a.size()!=15:continue
		var valid=true
		for x in a:
			if not (x is float or x is int) or not is_finite(float(x)):valid=false
		if not valid or a[0]!=1 or a[1]<=generation:continue
		generation=int(a[1])
		heard=int(a[2])&15
		claimed=int(a[3])&heard
		endings=int(a[4])&3
		secret=int(a[5])&7
		selected=clampi(int(a[6]),0,mini(2,count_bits(claimed)))
		player.monster=bool(a[7])
		if absf(a[8])<55 and absf(a[9])<55:player.position=Vector3(a[8],.2,a[9])
		air.clock=fposmod(a[10],240.)
		for i in 4:people[i].fear=clampf(a[11+i],0.,100.)

func _notification(what):
	if ready_to_save and what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_CLOSE_REQUEST]:save_game()
