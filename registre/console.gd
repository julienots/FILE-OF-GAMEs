extends CanvasLayer
## Le Registre (Claude) : écran développeur — Console SQL, Tables, Épreuves contre SQLite.
## Ouvert depuis le bouton REGISTRE de l'écran de chargement (studio/boot.gd).
## Direction : bureau de greffier (encre ardoise, parchemin, sceau, vérifié, cire) ;
## polices du jeu (Archivo Black, IBM Plex Mono) via studio/look.gd.
signal closed

const R = preload("res://registre/registre.gd")
const E = preload("res://registre/epreuves.gd")
const V = preload("res://registre/valeur.gd")
const Look = preload("res://studio/look.gd")

const ENCRE := Color("1E2A2F")
const PARCHEMIN := Color("E8DCC0")
const SCEAU := Color("C1502E")
const VERIFIE := Color("3F7F6E")
const CIRE := Color("D9A441")
const FICHIER := "console.reg"
const EXEMPLES := [
	["Veilleurs", "SELECT nom, nuits FROM veilleurs\nWHERE nuits > 3\nORDER BY nuits DESC LIMIT 4;"],
	["Par lieu", "SELECT lieu, count(*), sum(nuits)\nFROM veilleurs GROUP BY lieu ORDER BY lieu;"],
	["Ajouter", "INSERT INTO veilleurs (nom, lieu, nuits)\nVALUES ('Nouveau', 'déversoir', 1);"],
	["Intégrité", "PRAGMA integrity_check;"],
]
const LORE := [
	"Il écrit d'abord dans la marge ce qu'il va changer.",
	"Si la bougie s'éteint en pleine phrase, la marge dit comment revenir.",
	"Aucune feuille n'est à plus de trois pas de la racine.",
	"Chaque matin, un second greffier relit tout et cherche une seule différence.",
]

var db
var root: Control
var pages := {}
var tabs := {}
var editor: TextEdit
var result: RichTextLabel
var status: Label
var tables_text: RichTextLabel
var trial_cards := {}
var trial_detail: RichTextLabel
var trial_bar: ProgressBar
var trial_btn: Button
var _buttons := []        # [Button, Callable] pour le toucher direct
var _last_press := {}
var _running := false

func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	db = R.ouvrir(FICHIER)
	_seed_demo()
	_build()
	_show("console")
	_run_sql(EXEMPLES[0][1])

func _exit_tree() -> void:
	if db:
		db.close()

func _seed_demo() -> void:
	if db.error != "" or not db.tables.is_empty():
		return
	db.exec("CREATE TABLE veilleurs (id INTEGER PRIMARY KEY, nom TEXT NOT NULL, lieu TEXT, nuits INTEGER, peur REAL)")
	db.exec("CREATE INDEX idx_nuits ON veilleurs(nuits)")
	db.exec("""INSERT INTO veilleurs (nom, lieu, nuits, peur) VALUES
		('Odile', 'clocher', 11, 0.2), ('Ferrand', 'déversoir', 9, 0.45), ('la Muette', 'lavoir', 6, 0.1),
		('Bastien', 'déversoir', 4, 0.7), ('Soline', 'clocher', 2, 0.9)""")
	db.exec("PRAGMA user_version = 1")

# ---------------- construction ----------------

func _build() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = Look.theme()
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var bg := ColorRect.new()
	bg.color = ENCRE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var safe := _safe_margin()
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 16 + safe.x
	col.offset_right = -16 - safe.y
	col.offset_top = 10
	col.offset_bottom = -10
	col.add_theme_constant_override("separation", 10)
	root.add_child(col)
	# en-tête
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	var seal := Control.new()
	seal.custom_minimum_size = Vector2(44, 44)
	seal.draw.connect(_draw_seal.bind(seal))
	head.add_child(seal)
	var title := _label("Le Registre", Look.TITLE_FONT, 24, PARCHEMIN)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	for k in [["console", "Console"], ["tables", "Tables"], ["epreuves", "Épreuves"]]:
		tabs[k[0]] = _button(k[1], Color(0, 0, 0, 0.3), _show.bind(k[0]), 118)
		head.add_child(tabs[k[0]])
	head.add_child(_button("Retour", SCEAU, _close, 104))
	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	pages["console"] = _build_console()
	pages["tables"] = _build_tables()
	pages["epreuves"] = _build_trials()
	for k in pages:
		pages[k].set_anchors_preset(Control.PRESET_FULL_RECT)
		body.add_child(pages[k])
	var foot := _label(LORE[randi() % LORE.size()], Look.TEXT_FONT, 12, Color(PARCHEMIN, 0.6))
	col.add_child(foot)
	if db.error != "":
		status.text = "Registre indisponible : " + db.error

## Marges latérales pour l'encoche (paysage) : gauche, droite.
func _safe_margin() -> Vector2:
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if win.x <= 0 or safe.size.x <= 0 or safe.size.x >= win.x:
		return Vector2.ZERO
	var scale := get_viewport().get_visible_rect().size.x / float(win.x)
	return Vector2(safe.position.x, win.x - safe.end.x) * scale

func _build_console() -> Control:
	var page := HBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 330
	left.size_flags_stretch_ratio = 0.8
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	page.add_child(left)
	editor = TextEdit.new()
	editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	editor.add_theme_font_override("font", Look.font(Look.TEXT_FONT))
	editor.add_theme_font_size_override("font_size", 14)
	editor.add_theme_color_override("font_color", ENCRE)
	editor.add_theme_color_override("caret_color", SCEAU)
	editor.add_theme_stylebox_override("normal", _paper())
	editor.add_theme_stylebox_override("focus", _paper(SCEAU))
	editor.text = EXEMPLES[0][1]
	left.add_child(editor)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	left.add_child(row)
	var run := _button("Exécuter", SCEAU, func(): _run_sql(editor.text))
	run.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(run)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	left.add_child(grid)
	for ex in EXEMPLES:
		var b := _button(ex[0], VERIFIE, func():
			editor.text = ex[1]
			_run_sql(ex[1]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	page.add_child(right)
	result = _rich()
	result.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(result)
	status = _label("", Look.TEXT_FONT, 13, Color(PARCHEMIN, 0.8))
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	right.add_child(status)
	return page

func _build_tables() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	tables_text = _rich()
	tables_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(tables_text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	row.add_child(_button("Vérifier l'intégrité", VERIFIE, _verify, 230))
	row.add_child(_button("Recréer la démo", SCEAU, _reset_demo, 210))
	return page

func _build_trials() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	page.add_child(grid)
	for k in [["same", "identiques", VERIFIE], ["diff", "divergences", SCEAU], ["crash", "coupures simulées", ENCRE], ["ok", "reprises correctes", VERIFIE]]:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _paper())
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := VBoxContainer.new()
		card.add_child(v)
		var cap := _label(k[1], Look.TEXT_FONT, 12, Color(ENCRE, 0.7))
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(cap)
		var n := _label("—", Look.TITLE_FONT, 26, k[2])
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(n)
		trial_cards[k[0]] = n
		grid.add_child(card)
	trial_bar = ProgressBar.new()
	trial_bar.custom_minimum_size.y = 14
	trial_bar.show_percentage = false
	var bgsb := StyleBoxFlat.new()
	bgsb.bg_color = Color(0, 0, 0, 0.35)
	var fgsb := StyleBoxFlat.new()
	fgsb.bg_color = CIRE
	trial_bar.add_theme_stylebox_override("background", bgsb)
	trial_bar.add_theme_stylebox_override("fill", fgsb)
	page.add_child(trial_bar)
	trial_detail = _rich()
	trial_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(trial_detail)
	trial_btn = _button("Lancer les épreuves", SCEAU, _run_trials)
	page.add_child(trial_btn)
	var data := E.load_cases()
	trial_detail.text = "Scénarios générés par SQLite %s (graine %s) : %d. Le téléphone rejoue chaque instruction et compare au résultat de SQLite, puis coupe le courant 60 fois au milieu d'une écriture." % [data.get("sqlite", "?"), str(int(data.get("graine", 0))), (data.get("cases", []) as Array).size()]
	return page

# ---------------- actions ----------------

func _show(which: String) -> void:
	for k in pages:
		pages[k].visible = k == which
		tabs[k].add_theme_stylebox_override("normal", Look.plate(CIRE if k == which else Color(0, 0, 0, 0.3)))
		tabs[k].add_theme_color_override("font_color", ENCRE if k == which else PARCHEMIN)
	if which == "tables":
		_refresh_tables()

func _close() -> void:
	closed.emit()
	queue_free()

func _run_sql(sql: String) -> void:
	if db.error != "":
		return
	var t0 := Time.get_ticks_usec()
	var r: Dictionary = db.exec(sql)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	if not r.ok:
		result.text = "[color=#%s][b]Erreur[/b][/color]\n%s" % [SCEAU.to_html(false), _esc(r.error)]
		status.text = "%.1f ms" % ms
		return
	if r.columns.is_empty():
		result.text = "[color=#%s]✓[/color] %d ligne(s) modifiée(s)" % [VERIFIE.to_html(false), r.changes]
	else:
		result.text = _table(r.columns, r.rows)
	var plan: String = r.plan if r.plan != "" else "—"
	status.text = "plan : %s · pages lues : %d · %.1f ms" % [plan, r.pages, ms]

func _table(cols: Array, rows: Array) -> String:
	var s := "[table=%d]" % cols.size()
	for c in cols:
		s += "[cell][b]%s[/b]   [/cell]" % _esc(str(c))
	for i in mini(rows.size(), 200):
		for v in rows[i]:
			s += "[cell]%s   [/cell]" % _esc(E.show(v) if typeof(v) != TYPE_STRING else v)
	s += "[/table]"
	if rows.size() > 200:
		s += "\n… %d lignes au total" % rows.size()
	elif rows.is_empty():
		s += "\n(aucune ligne)"
	return s

func _refresh_tables() -> void:
	if db.error != "":
		tables_text.text = _esc(db.error)
		return
	var s := "[b]%s[/b] · %d pages de 4 Kio · version de sauvegarde %d\n\n" % [FICHIER, db.pager.page_count, db.pager.user_version]
	for k in db.tables:
		var t: Dictionary = db.tables[k]
		var n = db.exec("SELECT count(*) FROM %s" % t.name).rows[0][0]
		var cols := PackedStringArray()
		for c in t.cols:
			cols.append("%s %s" % [c.name, c.type])
		s += "[color=#%s][b]%s[/b][/color] — %d ligne(s), racine page %d\n  %s\n" % [SCEAU.to_html(false), _esc(t.name), n, t.root, _esc(", ".join(cols))]
		for ix in t.indexes:
			var names := PackedStringArray()
			for c in ix.cols:
				names.append(t.cols[c].name)
			s += "  index %s (%s)%s\n" % [_esc(ix.name), _esc(", ".join(names)), " unique" if ix.unique else ""]
		s += "\n"
	tables_text.text = s

func _verify() -> void:
	var errs: Array = db.check()
	_refresh_tables()
	if errs.is_empty():
		tables_text.text += "[color=#%s][b]✓ Intégrité vérifiée[/b][/color] : arbres triés, index identiques aux tables." % VERIFIE.to_html(false)
	else:
		tables_text.text += "[color=#%s][b]Problèmes :[/b][/color]\n%s" % [SCEAU.to_html(false), _esc("\n".join(errs))]

func _reset_demo() -> void:
	db.close()
	DirAccess.remove_absolute("user://registre/" + FICHIER)
	DirAccess.remove_absolute("user://registre/" + FICHIER + "-journal")
	db = R.ouvrir(FICHIER)
	_seed_demo()
	_refresh_tables()

func _run_trials() -> void:
	if _running:
		return
	_running = true
	trial_btn.disabled = true
	var data := E.load_cases()
	var cases: Array = data.get("cases", [])
	var same := 0
	var diff := 0
	var first := []
	var crash_runs := 60
	var total := cases.size() + crash_runs
	var t0 := Time.get_ticks_msec()
	for i in cases.size():
		var r := E.run_case(cases[i])
		same += r.passed
		diff += r.fails.size()
		if first.size() < 3:
			first.append_array(r.fails.slice(0, 3 - first.size()))
		trial_cards.same.text = str(same)
		trial_cards.diff.text = str(diff)
		trial_bar.value = 100.0 * (i + 1) / total
		await get_tree().process_frame
	var ok := 0
	var crash_errs := []
	for i in crash_runs:
		var e := E.crash_once(5000 + i)
		if e == "":
			ok += 1
		else:
			crash_errs.append(e)
		trial_cards.crash.text = str(i + 1)
		trial_cards.ok.text = str(ok)
		trial_bar.value = 100.0 * (cases.size() + i + 1) / total
		if i % 4 == 3:
			await get_tree().process_frame
	var s := "Terminé en %.1f s sur cet appareil.\n" % ((Time.get_ticks_msec() - t0) / 1000.0)
	if diff == 0 and crash_errs.is_empty():
		s += "[color=#%s][b]✓ Aucune différence avec SQLite, aucune reprise ratée.[/b][/color]" % VERIFIE.to_html(false)
	for f in first:
		s += "\n[color=#%s][b]graine %d · pas %d[/b][/color]\n%s\nSQLite : %s\nRegistre : %s\n" % [SCEAU.to_html(false), f.seed, f.i, _esc(f.sql), _esc(f.want), _esc(f.got)]
	for e in crash_errs.slice(0, 3):
		s += "\n[color=#%s]%s[/color]" % [SCEAU.to_html(false), _esc(e)]
	trial_detail.text = s
	trial_btn.disabled = false
	_running = false

# ---------------- outils d'interface ----------------

static func _esc(s: String) -> String:
	return s.replace("[", "[lb]")

func _label(s: String, font_path: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", Look.font(font_path))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _rich() -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.scroll_active = true
	r.selection_enabled = false
	r.add_theme_stylebox_override("normal", _paper())
	r.add_theme_font_override("normal_font", Look.font(Look.TEXT_FONT))
	r.add_theme_font_override("bold_font", Look.font(Look.BOLD_FONT))
	r.add_theme_font_size_override("normal_font_size", 14)
	r.add_theme_font_size_override("bold_font_size", 14)
	r.add_theme_color_override("default_color", ENCRE)
	return r

func _paper(border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PARCHEMIN
	sb.set_content_margin_all(12)
	sb.shadow_color = Color(0, 0, 0, 0.4)
	sb.shadow_offset = Vector2(4, 4)
	if border.a > 0:
		sb.set_border_width_all(3)
		sb.border_color = border
	return sb

## Bouton en relief (≥ 52 px de haut) ; sur téléphone il répond aussi au toucher direct.
func _button(text: String, fill: Color, action: Callable, width := 0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 52)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_stylebox_override("normal", Look.plate(fill))
	b.add_theme_stylebox_override("hover", Look.plate(fill.lightened(0.08)))
	b.add_theme_stylebox_override("pressed", Look.plate(fill.darkened(0.2), false))
	b.add_theme_stylebox_override("disabled", Look.plate(Color(fill, 0.4)))
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, PARCHEMIN)
	b.pressed.connect(_press.bind(b, action))
	_buttons.append([b, action])
	return b

## Un appui ne compte qu'une fois, qu'il arrive par le toucher direct ou par le clic émulé.
func _press(b: Button, action: Callable) -> void:
	if b.disabled:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_press.get(b.get_instance_id(), -1000)) < 350:
		return
	_last_press[b.get_instance_id()] = now
	action.call()

## Toucher direct (voir CRASH-001 dans studio/boot.gd : les clics émulés peuvent être avalés).
func _input(e: InputEvent) -> void:
	if not (e is InputEventScreenTouch) or e.pressed or e.canceled:
		return
	for pair in _buttons:
		var b: Button = pair[0]
		if b.is_visible_in_tree() and b.get_global_rect().has_point(e.position):
			get_viewport().set_input_as_handled()
			_press(b, pair[1])
			return
	if editor.is_visible_in_tree() and editor.get_global_rect().has_point(e.position):
		editor.grab_focus()

func _draw_seal(c: Control) -> void:
	var ctr := c.size / 2
	c.draw_circle(ctr + Vector2(2, 3), 21, Color(0, 0, 0, 0.4))
	c.draw_circle(ctr, 21, SCEAU)
	c.draw_arc(ctr, 18, 0, TAU, 32, Color(0.56, 0.23, 0.13), 3.0, true)
	var top := ctr + Vector2(0, -8)
	var l := ctr + Vector2(-8, 8)
	var r := ctr + Vector2(8, 8)
	c.draw_line(top, l, PARCHEMIN, 3.0, true)
	c.draw_line(top, r, PARCHEMIN, 3.0, true)
	for p in [top, l, r]:
		c.draw_circle(p, 4, PARCHEMIN)
		c.draw_circle(p, 2, SCEAU)
