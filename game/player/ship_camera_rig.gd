class_name ShipCameraRig
## Flight framing. The camera is a heavy thing on a soft arm: it turns after the ship does, falls behind when the
## ship surges, and leans towards the cursor so you see where you are going. It only ever eases, so nothing
## oscillates, and it takes on half of the automatic bank, so turning never tips the horizon far.

enum View { CHASE, FAR, COCKPIT }

const BOX := 90.0
const MOTES := 420

class Rig:
	var ship: Ship
	var view := View.CHASE
	var rot := Quaternion.IDENTITY
	var look := Vector2.ZERO
	var slow_vel := Vector3.ZERO
	var fov := 75.0
	var punch := 0.0
	var close := 0.0          ## 0..1 burner/cruise: tuck in as the lens widens
	var parked := 0.0         ## 0..1 landing and landed framing
	var reach := 1.0          ## <1 when something is between us and the ship
	var frame := -100
	var t := 0.0
	var was_cruise := Ship.Cruise.OFF
	var was_boost := false
	var was_state := Ship.State.FLYING
	var dust: MeshInstance3D
	var dust_mat: ShaderMaterial


static func _rig(cam: ChaseCamera) -> Rig:
	if not cam.has_meta(&"ship_rig"):
		var r := Rig.new()
		_make_dust(cam, r)
		cam.set_meta(&"ship_rig", r)
	return cam.get_meta(&"ship_rig")


static func snap(cam: ChaseCamera, s: Ship) -> void:
	var r := _rig(cam)
	if r.ship == s and Engine.get_process_frames() - r.frame < 20:
		return # same ship, only landed or launched: keep the shot running
	r.ship = s
	r.rot = _heading(s, _body(s), r)
	r.look = Vector2.ZERO
	r.slow_vel = s.velocity()
	r.punch = 0.0
	r.parked = 1.0 if s.state == Ship.State.LANDED else 0.0
	r.was_state = s.state; r.was_cruise = s.cruise; r.was_boost = s.boosting
	r.fov = Settings.get_v(&"fov")
	update(cam, s, 0.0)


static func _body(s: Ship) -> Transform3D:
	return s.get_global_transform_interpolated() if s.is_inside_tree() else s.global_transform


## The orientation the camera is easing towards.
static func _heading(s: Ship, xf: Transform3D, r: Rig) -> Quaternion:
	var b := xf.basis.orthonormalized()
	if s.state == Ship.State.LANDED: # three-quarter view, breathing slightly
		var f := -b.z
		var yaw := atan2(-f.x, -f.z) + 0.62 + sin(r.t * 0.13) * 0.12
		return Quaternion.from_euler(Vector3(-0.2, yaw, 0.0))
	if s.state == Ship.State.LANDING: # ignore the body's leaning about; look down at where it is going
		return Quaternion.from_euler(Vector3(-0.16, atan2(b.z.x, b.z.z), 0.0))
	var bank := clampf(atan2(-b.x.y, b.y.y), -ShipFlight.BANK_BODY, ShipFlight.BANK_BODY)
	return (Basis(-b.z, -bank * 0.5) * b).get_rotation_quaternion()


static func update(cam: ChaseCamera, s: Ship, delta: float) -> void:
	var r := _rig(cam)
	r.ship = s
	r.frame = Engine.get_process_frames()
	r.t += delta
	if Input.is_action_just_pressed(&"camera") and Game.player and Game.player.active():
		r.view = ((r.view + 1) % 3) as View
	var xf := _body(s)
	var l: float = s.stats.length
	var vel := s.velocity()
	var landed := s.state == Ship.State.LANDED
	var cockpit := r.view == View.COCKPIT and s.state == Ship.State.FLYING
	_moments(cam, s, r)

	# --- turn after the ship
	var follow := 1.6 if landed else (3.5 if s.state == Ship.State.LANDING else (16.0 if cockpit else (5.0 if r.view == View.FAR else 6.5)))
	r.rot = r.rot.slerp(_heading(s, xf, r), 1.0 - exp(-follow * delta)).normalized()
	var steer := s.input.steer if s.state == Ship.State.FLYING else Vector2.ZERO
	r.look = r.look.lerp(steer, 1.0 - exp(-3.5 * delta))
	var lean := 0.03 if cockpit else 0.12
	var basis := Basis(r.rot) * Basis.from_euler(Vector3(r.look.y * lean * 0.75, -r.look.x * lean, 0.0))

	# --- lens
	var cruising := s.cruise == Ship.Cruise.ON
	var fast := clampf((vel.length() - Tuning.SHIP_SPEED) / (Tuning.CRUISE_SPEED - Tuning.SHIP_SPEED), 0.0, 1.0)
	var wide := 7.0 * fast + (12.0 if cruising else (7.0 if s.boosting else 0.0))
	if s.cruise == Ship.Cruise.CHARGING: wide -= 5.0 * s.cruise_charge # breathe in ...
	r.punch = r.punch * exp(-3.2 * delta)
	r.fov = lerpf(r.fov, float(Settings.get_v(&"fov")) + wide, 1.0 - exp(-4.0 * delta))
	cam.fov = clampf(r.fov + r.punch, 30.0, 120.0)
	r.close = lerpf(r.close, fast * 0.6 + (0.4 if cruising else (0.25 if s.boosting else 0.0)), 1.0 - exp(-2.5 * delta))
	r.parked = move_toward(r.parked, 1.0 if landed or s.state == Ship.State.LANDING else 0.0, delta * 0.8)

	# --- hang behind it on a soft arm
	r.slow_vel = r.slow_vel.lerp(vel, 1.0 - exp(-3.2 * delta))
	var pos: Vector3
	if cockpit:
		var eye := s.fx.cockpit()
		pos = xf * eye + (r.slow_vel - vel).limit_length(60.0) * 0.002
	else:
		var out := smoothstep(0.0, 1.0, r.parked)
		var back := l * (2.3 if r.view == View.FAR else 1.36) * (1.0 - 0.17 * r.close) * (1.0 + 0.25 * out)
		var high := l * (0.62 if r.view == View.FAR else 0.36) * (1.0 - 0.12 * r.close) * (1.0 - 0.35 * out)
		var drag := ((r.slow_vel - vel) * 0.055).limit_length(l * 0.45)
		var arm := basis * Vector3(0.0, high, back) + drag
		var pivot := xf.origin
		var want := arm.length()
		var free := _clear(s, pivot, arm / want, want)
		r.reach = minf(free, lerpf(r.reach, free, 1.0 - exp(-3.0 * delta))) # in at once, out gently
		pos = pivot + arm * r.reach

	# --- shake: smooth noise, never random jumps
	var amount := cam.trauma * cam.trauma
	var hum := (0.05 if cruising else (0.035 if s.boosting else 0.0)) + 0.03 * maxf(s.lift_strain - 0.3, 0.0) + (0.04 if s.stalled else 0.0)
	amount += hum * float(Settings.get_v(&"shake"))
	if amount > 0.0005:
		var q := r.t * 17.0
		var n := Vector3(sin(q * 1.31) + sin(q * 2.17 + 1.3), sin(q * 1.13 + 2.0) + sin(q * 2.41), sin(q * 0.97 + 4.0) + sin(q * 1.83 + 0.7)) * 0.5
		basis = basis * Basis.from_euler(n * Vector3(0.035, 0.035, 0.022) * amount)
		pos += basis * Vector3(n.y, n.x, 0.0) * amount * l * 0.02
	cam.global_transform = Transform3D(basis, pos)
	_update_dust(cam, r, vel, cruising)


## Punches that go with the ship's own fireworks. Local camera only.
static func _moments(cam: ChaseCamera, s: Ship, r: Rig) -> void:
	if s.cruise != r.was_cruise:
		if s.cruise == Ship.Cruise.ON: # ... and out
			r.punch = 13.0
			cam.shake(0.5)
		elif r.was_cruise == Ship.Cruise.ON:
			r.punch = -5.0
		r.was_cruise = s.cruise
	if s.boosting != r.was_boost:
		r.was_boost = s.boosting
		if s.boosting:
			r.punch = maxf(r.punch, 4.0)
			cam.shake(0.22)
	if s.state != r.was_state:
		if s.state == Ship.State.LANDED: cam.shake(0.3)
		elif r.was_state == Ship.State.LANDED: cam.shake(0.35)
		r.was_state = s.state


## Fraction of the arm that is free of scenery.
static func _clear(s: Ship, from: Vector3, dir: Vector3, length: float) -> float:
	if not s.is_inside_tree() or length < 0.1:
		return 1.0
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * (length + 1.0), Tuning.LAYER_WORLD)
	var hit := s.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return 1.0
	return clampf((from.distance_to(hit.position) - 1.0) / length, 0.15, 1.0)


# ------------------------------------------------------------------ motes in the air
static func _make_dust(cam: ChaseCamera, r: Rig) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var idx := PackedInt32Array()
	for i in MOTES:
		var home := Vector3(rng.randf(), rng.randf(), rng.randf())
		var k := rng.randf()
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v.append(home); uv.append(c); uv2.append(Vector2(k, 0))
		idx.append_array([i * 4, i * 4 + 1, i * 4 + 2, i * 4, i * 4 + 2, i * 4 + 3])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	r.dust_mat = ShaderMaterial.new()
	r.dust_mat.shader = load("res://game/ship/fx/streaks.gdshader")
	r.dust_mat.set_shader_parameter(&"box", BOX)
	r.dust = MeshInstance3D.new()
	r.dust.name = "Motes"
	r.dust.mesh = mesh
	r.dust.material_override = r.dust_mat
	r.dust.custom_aabb = AABB(Vector3.ONE * -BOX, Vector3.ONE * BOX * 2.0)
	r.dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(r.dust)
	Events.player_vehicle_changed.connect(func(e: Node3D) -> void:
		if is_instance_valid(r.dust): r.dust.visible = e is Ship)


static func _update_dust(cam: ChaseCamera, r: Rig, vel: Vector3, cruising: bool) -> void:
	var p := cam.global_position / BOX
	var v := vel.length()
	r.dust_mat.set_shader_parameter(&"offset", Vector3(fposmod(p.x, 1.0), fposmod(p.y, 1.0), fposmod(p.z, 1.0)))
	r.dust_mat.set_shader_parameter(&"travel", vel)
	r.dust_mat.set_shader_parameter(&"shutter", 0.03 if cruising else 0.014)
	r.dust_mat.set_shader_parameter(&"strength", 0.1 + 0.3 * smoothstep(5.0, 80.0, v) + 0.5 * smoothstep(80.0, 145.0, v) + 0.7 * smoothstep(150.0, 300.0, v))
