class_name DriverInput
## Keyboard / pad -> CarInput. PLACEHOLDER: owned by the driving work.

static func read(_p: PlayerController, c: Car, _delta: float) -> void:
	if Dev.active and not Dev.has("human"):
		return
	c.input.throttle = Input.get_action_strength(&"car_throttle")
	c.input.brake = Input.get_action_strength(&"car_brake")
	c.input.steer = Input.get_axis(&"car_left", &"car_right")
	c.input.handbrake = Input.is_action_pressed(&"car_handbrake")
	c.input.nitro = Input.is_action_pressed(&"car_nitro")
	c.input.gadget = Input.is_action_pressed(&"car_gadget")
