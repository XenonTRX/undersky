extends Node

func _ready() -> void:
	if not Dev.boot():
		get_tree().change_scene_to_file.call_deferred(Game.MENU)
