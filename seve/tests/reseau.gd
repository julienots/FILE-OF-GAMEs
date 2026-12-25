extends Node
## Une instance d'une partie en ligne, jouée par un robot. reseau role code mode sortie [options clé=valeur...]
## role : hote:N (attend N invités), invite, rapide. Options : perte delai gigue sans_udp=1 tls=1 coupe=t1-t2 quitte=t dort=t1-t2 (téléphone en veille en pleine partie) coupe_salon=t1-t2 attends=t (l'hôte ne lance pas avant) vitesse
var role := ""
var sortie := ""
var opt := {}
var p: Partie
var t := 0.0
var ia: IA
var s: Salon
var rech: Recherche
var log: Array = []
var _lance := false

func note(x: String) -> void:
	log.append("%.1f %s" % [t, x])

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Sauve.jetable = true
	randomize()
	role = a[0]
	sortie = a[3]
	for x in a.slice(4): opt[x.split("=")[0]] = x.split("=")[1]
	Canal.essai = {"courtiers": [["127.0.0.1", int(opt.get("port", "18830")), false]], "stuns": [], "local": true}
	for k in ["perte", "delai", "gigue"]:
		if opt.has(k): Canal.essai[k] = float(opt[k])
	if opt.has("sans_udp"): Canal.essai["sans_udp"] = true
	Sauve.p.nom = opt.get("nom", role.left(6) + str(randi() % 90))
	Sauve.p.choix = Donnees.ORDRE.pick_random()
	Sauve.p.heros = Donnees.ORDRE.duplicate()
	if role.begins_with("hote"): _prend(Salon.creer(self, a[1], a[2]))
	elif role == "reprend":
		# le jeu de quelqu'un vient d'être tué : on revient avec ce que son profil avait gardé
		var f := a[3].get_base_dir() + "/reprise.json"
		while not FileAccess.file_exists(f): await get_tree().create_timer(0.2).timeout
		await get_tree().create_timer(2.0).timeout
		Sauve.p["reprise"] = JSON.parse_string(FileAccess.get_file_as_string(f))
		note("peut reprendre : %s" % Salon.peut_reprendre())
		_prend(Salon.reprendre(self))
	elif role == "rapide":
		rech = Recherche.neuf(self, "" if a[2] == "-" else a[2])
		rech.trouve.connect(_prend)
		rech.rate.connect(func(x): note("raté " + x); _fin({}))
	else: _prend(Salon.rejoindre(self, a[1]))

func _prend(x: Salon) -> void:
	s = x
	note("salon %s hôte %s" % [s.code.left(5), s.hote])
	s.refuse.connect(func(x2): note("refusé : " + x2); _fin({"refus": x2}))
	s.arrive.connect(func(n): note("arrive " + n))
	s.parti.connect(func(n): note("part " + n))
	s.change.connect(func():
		if not s.hote and s.etat == "salon" and s.ma_place() >= 0 and not s.places[s.ma_place()].pret: s.dit_pret(true))
	s.lance.connect(_joue)

func _joue(r: Dictionary) -> void:
	note("lance %s rang %d" % [r.mode, s.ma_place()])
	if p:
		p.queue_free()
		await get_tree().process_frame
	if opt.has("vite"): r["duree"] = float(opt.vite)
	p = Partie.new()
	add_child(p)
	p.demarrer(r)
	ia = IA.new(p.c.joueur, 0, 0.6)
	p.c.fini.connect(func(x):
		if int(opt.get("encore", "0")) > 0:
			opt.encore = str(int(opt.encore) - 1)
			note("première finie %s %s" % [p.c.gagnant, p.c.score])
			await get_tree().create_timer(1.0).timeout
			s.partie_finie()
			_lance = false
		else: _fin(x))
	if p.c.lien: p.c.lien.message.connect(func(q, w): note("%d %s" % [q, w]))

var _pas := 0
var _rtt := 0.0
var _dir := 0
var _tot := 0
func _process(dt: float) -> void:
	t += dt
	if opt.has("coupe"):
		var q: PackedStringArray = opt.coupe.split("-")
		Canal.essai["coupe"] = p != null and p._etape == "jeu" and p._t > float(q[0]) and p._t < float(q[1])
	if opt.has("coupe_salon"):
		var q: PackedStringArray = opt.coupe_salon.split("-")
		Canal.essai["coupe"] = t > float(q[0]) and t < float(q[1])
	if opt.has("dort") and p and p._etape == "jeu" and p._t > float(opt.dort.split("-")[0]):
		var d := float(opt.dort.split("-")[1]) - float(opt.dort.split("-")[0])
		opt.erase("dort")
		note("je dors")
		OS.create_process("sh", ["-c", "kill -STOP %d; sleep %f; kill -CONT %d" % [OS.get_process_id(), d, OS.get_process_id()]])
	if opt.has("quitte") and p and p._etape == "jeu" and p._t > float(opt.quitte):
		note("je pars")
		Salon.quitter()
		opt.erase("quitte")
		await get_tree().create_timer(1.5).timeout
		_fin({"parti": true})
	if opt.has("meurt") and p and p._etape == "jeu" and p._t > float(opt.meurt):
		var f := FileAccess.open(sortie.get_base_dir() + "/reprise.json", FileAccess.WRITE)
		f.store_string(JSON.stringify(Sauve.p.reprise))
		f.close()
		OS.kill(OS.get_process_id())
	if s and is_instance_valid(s) and s.hote and s.etat == "salon" and not s.rapide and s.humains().size() > int(role.split(":")[1]) and s.peut_lancer() and not _lance and t > float(opt.get("attends", "0")):
		_lance = true
		s.lance_partie()
	if s and is_instance_valid(s) and s.etat == "jeu":
		for k: int in s.canal.pairs:
			_tot += 1
			_dir += int(s.canal.direct(k))
			_rtt = s.canal.rtt(k)
	if p and p.c and p.c.phase == "jeu":
		var c := p.c
		var pas := c.lien.pas if c.lien else -1
		if pas != _pas:
			_pas = pas
			var g := c.joueur.veut
			if c.joueur.vivant and c.joueur.etourdi <= 0.0: ia.pense(1.0 / 30.0)
			var v := c.joueur.veut
			c.joueur.veut = g
			c.pousse(v)
	if t > float(opt.get("max", "100")):
		note("trop long, étape " + (p._etape if p else "salon"))
		_fin({})

var _clos := false
func _fin(r: Dictionary) -> void:
	if _clos: return
	_clos = true
	var x := {"role": role, "gagnant": p.c.gagnant if p else -9, "score": p.c.score if p else [], "stats": p.c.acteurs.filter(func(a): return not a.sec and not a.fixe).map(func(a): return [a.num, a.id, a.stats.ko, a.stats.morts, a.stats.degats]) if p else [], "vue": r.get("gagnant", -9),
		"direct": "%d%%" % (100 * _dir / maxi(1, _tot)), "rtt": int(_rtt * 1000), "recolle": p.c.lien.recolle if p and p.c.lien else -1, "journal": log}
	var f := FileAccess.open(sortie, FileAccess.WRITE)
	f.store_string(JSON.stringify(x))
	f.close()
	await get_tree().create_timer(3.0).timeout
	get_tree().quit()
