extends Node
func _ready() -> void:
	for f in ["etat","son","perso","decor","monde","fx","cam","mjolnir","cape","pouvoirs","ennemi","boss","thor","regard","film","hud","menu","jeu","main"]: print("== ", f); ResourceLoader.load("res://scripts/%s.gd" % f)
	get_tree().quit()
