extends SceneTree
## Fumée : construit le jeu complet sans écran, lance une partie, laisse tourner 20 s.
const Game = preload("res://ciel/game.gd")
var game

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	game = Game.new()
	game.saves.dir = "user://ciel_test_smoke"
	game.saves.wipe()
	root.add_child(game)
	for s in game.build_steps():
		s.call()
		await process_frame
	game.show_title()
	await process_frame
	game.new_game()
	for i in 1200:
		await physics_frame
	print("SMOKE state=", game.state, " seq=", game.story.seq, " pos=", game.player.global_position, " dlg=", game.dialogue.active)
	quit(0)
