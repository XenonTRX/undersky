class_name PilotInput
## Mouse + keyboard -> ShipInput. PLACEHOLDER: owned by the flight work.

static func read(p: PlayerController, s: Ship, delta: float) -> void:
	if Dev.active and not Dev.has("human"):
		return # bots own the input; the real mouse must not leak into tests
	var i := s.input
	i.throttle = clampf(i.throttle + (Input.get_action_strength(&"ship_throttle_up") - Input.get_action_strength(&"ship_throttle_down")) * delta * 0.9, 0.0, 1.0)
	var vp := p.get_viewport().get_visible_rect().size
	var m := (p.get_viewport().get_mouse_position() - vp * 0.5) / (vp.y * 0.42)
	m = m.limit_length(1.0)
	var c := maxf(m.length() - 0.05, 0.0) / 0.95
	i.steer = Vector2(m.x, -m.y).normalized() * c * c
	i.roll = Input.get_axis(&"ship_roll_left", &"ship_roll_right")
	i.strafe = Vector2(Input.get_axis(&"ship_strafe_left", &"ship_strafe_right"), Input.get_axis(&"ship_sink", &"ship_rise"))
	i.boost = Input.is_action_pressed(&"ship_boost")
	if Input.is_action_just_pressed(&"ship_cruise"): i.cruise = not i.cruise
	i.fire = Input.is_action_pressed(&"ship_fire")
	i.missile = Input.is_action_pressed(&"ship_missile")
	var mp := p.get_viewport().get_mouse_position()
	i.aim_point = p.camera.project_ray_origin(mp) + p.camera.project_ray_normal(mp) * 700.0
	i.target_id = p.target.entity_id if p.target and is_instance_valid(p.target) else 0
