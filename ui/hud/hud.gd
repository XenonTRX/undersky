extends CanvasLayer
## PLACEHOLDER HUD: raw numbers.
var label := Label.new()
var prompt := ""

func _ready() -> void:
	label.position = Vector2(24, 24)
	add_child(label)
	Events.interact_prompt.connect(func(t: String, r: float) -> void: prompt = t + ("" if r <= 0.0 else " %d%%" % int(r * 100)))

func _process(_d: float) -> void:
	var v := Game.vehicle()
	if v == null: return
	label.text = "%s  %d m/s  alt %d\nheat %d\n%s\nfps %d" % [v.display_name, v.speed(), v.global_position.y, Heat.level, prompt, Engine.get_frames_per_second()]
