extends Node
## Full throttle with a gentle weave; proves the car moves.
var t := 0.0
func _physics_process(d: float) -> void:
	var c := Game.player.car
	if c == null: return
	t += d
	c.input.throttle = 1.0
	c.input.steer = sin(t * 0.8) * 0.3
