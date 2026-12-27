extends Node
## Turns the car on its roof with the foot down: the game has to offer a way out, take it, and stop offering.
##   HEADLESS=1 tools/run.sh --mode=car --island=halcyon --bot=res://tests/bots/stuck_hint.gd

var text := ""


func _ready() -> void:
	Events.interact_prompt.connect(func(t: String, _r: float) -> void: text = t)
	while Game.player == null or Game.player.car == null: await get_tree().physics_frame
	await get_tree().create_timer(2.0).timeout
	var c := Game.player.car
	var r: Dictionary = Game.world.island(&"halcyon").roads.nearest(c.global_position + Vector3(120, 0, 0), 600.0)
	c.place(Transform3D(Basis.looking_at(r.dir), r.pos + Vector3.UP * 0.6))
	await get_tree().create_timer(3.0).timeout
	if text.contains("Back on"): return Dev.finish(false, "offered while parked: %s" % text)
	c.place(Transform3D(Basis.looking_at(r.dir).rotated(r.dir, PI), r.pos + Vector3.UP * 1.6))
	await get_tree().create_timer(6.0).timeout
	var offered := text
	if not offered.contains("Back on"): return Dev.finish(false, "on the roof (up %.2f) and the prompt says '%s'" % [c.global_basis.y.y, offered])
	Input.action_press(&"car_reset")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(&"car_reset")
	await get_tree().create_timer(2.0).timeout
	Dev.finish(c.global_basis.y.y > 0.9 and not text.contains("Back on"), "'%s', then upright (%.2f) and the prompt says '%s'" % [offered, c.global_basis.y.y, text])
