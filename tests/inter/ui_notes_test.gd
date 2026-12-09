extends SceneTree
## File des messages (UI-002, Claude Inter). XDG_DATA_HOME=$(mktemp -d) godot --headless -s tests/inter/ui_notes_test.gd
const UI = preload("res://ui.gd")
var failures := 0
var checks := 0

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("ui_notes: " + msg)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var ui = UI.new()
	root.add_child(ui)
	ui.show_page("play")
	ui.toast("Alma · bonjour")
	ui.note("Nouvelle quête · A")
	ui._process(.5)
	check(ui.last_msg == "Alma · bonjour", "note waits for the current message")
	ui._process(5.)
	check(ui.last_msg == "Nouvelle quête · A" and ui.note_on, "note shown after the message")
	ui.toast("Le bois seul te répond.")
	check(ui.last_msg == "Le bois seul te répond." and ui.notes == ["Nouvelle quête · A"], "interrupted note goes back to the queue")
	ui._process(5.)
	check(ui.last_msg == "Nouvelle quête · A", "interrupted note shown again")
	ui._process(6.)
	ui.toast("Message suivant")
	check(ui.notes.is_empty(), "a note already read is not requeued")
	ui.note("B")
	ui.note("B")
	check(ui.notes.size() == 1, "duplicate notes ignored")
	for i in 6:
		ui.note("N%d" % i)
	check(ui.notes.size() == 4, "queue capped at four")
	print("ui_notes checks %d, failures %d" % [checks, failures])
	quit(1 if failures else 0)
