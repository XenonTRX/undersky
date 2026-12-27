class_name PilotInput
## Mouse + keyboard (or pad) -> ShipInput. The ship turns towards the cursor, harder the further out it is.

const DEAD := 0.045              ## of the steering radius: a calm spot in the middle to aim from
const RADIUS := 0.42             ## of the screen height from centre to full deflection, at sensitivity 1
const AIM_FAR := 900.0           ## m, where guns converge when there is nothing under the cursor

static var mouse_steer := true   ## off: the cursor only aims (Space)
static var cursor := Vector2.ZERO ## steering demand, -1..1, y up; for the HUD
static var _pad := Vector2.ZERO


static func read(p: PlayerController, s: Ship, delta: float) -> void:
	if Dev.active and not Dev.has("human"):
		return # bots own the input; the real mouse must not leak into tests
	if Input.mouse_mode != Input.MOUSE_MODE_CONFINED_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN # the HUD draws the reticle
	var i := s.input
	if s.state != Ship.State.FLYING:
		i.fire = false; i.missile = false; i.steer = Vector2.ZERO
		return
	var up := Input.get_action_strength(&"ship_throttle_up")
	var down := Input.get_action_strength(&"ship_throttle_down")
	i.throttle = clampf(i.throttle + (up - down) * delta * 0.95, 0.0, 1.0)
	i.boost = Input.is_action_pressed(&"ship_boost")
	if Input.is_action_just_pressed(&"ship_cruise"):
		i.cruise = not i.cruise
	elif i.cruise and down > 0.5:
		i.cruise = false
	if Input.is_action_just_pressed(&"ship_kill"):
		i.kill = not i.kill
		if i.kill: i.cruise = false
	elif i.kill and (up > 0.2 or down > 0.2 or i.boost or i.cruise):
		i.kill = false # any engine order relights them

	i.strafe = Vector2(Input.get_axis(&"ship_strafe_left", &"ship_strafe_right"), Input.get_axis(&"ship_sink", &"ship_rise"))
	i.roll = Input.get_axis(&"ship_roll_left", &"ship_roll_right")
	if Input.is_action_just_pressed(&"ship_level"):
		i.level = not i.level
	elif i.level and (absf(i.strafe.y) > 0.2 or absf(s.altitude_offset()) < 3.0):
		i.level = false

	if Input.is_action_just_pressed(&"ship_mouse_free"):
		mouse_steer = not mouse_steer
	var view := p.get_viewport().get_visible_rect().size
	var at := p.get_viewport().get_mouse_position()
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > 0.14 or _pad.length() > 0.02: # a pad moves its own cursor, which springs back
		_pad = _pad.lerp(stick if stick.length() > 0.14 else Vector2.ZERO, 1.0 - exp(-10.0 * delta))
		at = view * 0.5 + _pad * view.y * RADIUS
		cursor = _curve(Vector2(_pad.x, -_pad.y))
	else:
		var m := (at - view * 0.5) / (view.y * RADIUS) * float(Settings.get_v(&"mouse_sens"))
		cursor = _curve(Vector2(m.x, -m.y)) if mouse_steer else Vector2.ZERO
	i.steer = Vector2(cursor.x, -cursor.y if Settings.get_v(&"invert_y") else cursor.y)

	i.fire = Input.is_action_pressed(&"ship_fire")
	i.missile = Input.is_action_pressed(&"ship_missile")
	i.flare = Input.is_action_pressed(&"ship_flare")
	i.target_id = p.target.entity_id if p.target and is_instance_valid(p.target) and not p.target is Pickup else 0
	i.aim_point = _aim(p, s, at)


## Gentle near the middle for aiming, everything at the rim.
static func _curve(m: Vector2) -> Vector2:
	var r := minf(m.length(), 1.0)
	return Vector2.ZERO if r <= DEAD else m.normalized() * pow((r - DEAD) / (1.0 - DEAD), 1.6)


## Converge on whatever the cursor covers, else at the target's range, else far enough to be parallel.
static func _aim(p: PlayerController, s: Ship, at: Vector2) -> Vector3:
	var from := p.camera.project_ray_origin(at)
	var dir := p.camera.project_ray_normal(at)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * AIM_FAR * 1.5, Tuning.LAYER_WORLD | Tuning.LAYER_SHIPS, [s.get_rid()])
	var hit := s.get_world_3d().direct_space_state.intersect_ray(q)
	if hit and (hit.position as Vector3).distance_to(s.global_position) > float(s.stats.length) * 2.0:
		return hit.position
	if p.target and is_instance_valid(p.target):
		return from + dir * maxf(from.distance_to(p.target.global_position), 60.0)
	return from + dir * AIM_FAR
