extends Control
## PLACEHOLDER menu.
func _ready() -> void:
	var b := Button.new()
	b.text = "FLY SOLO"; b.position = Vector2(80, 80)
	b.pressed.connect(Game.start_world)
	add_child(b)
