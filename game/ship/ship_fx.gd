class_name ShipFx
extends Node3D
## Everything you see and hear of a ship, driven only by state that is also networked, so the player, AI and
## remote ships all look alike. This node is the "rig": it banks, bobs and shudders on top of the physics body.

const STEPS := 24            ## must match trail.gdshader
const SHARD_CALM := Color("7fe9ff")
const SHARD_ANGRY := Color("ff5fc8")
const FAR := 1.0e9

static var _tube: ArrayMesh
static var _ribbon: ArrayMesh
static var _quad: QuadMesh
static var _bubble: SphereMesh
static var _shader: Dictionary = {}

var ship: Ship
var model: Node3D
var bounds := AABB(Vector3(-4, -1, -6), Vector3(8, 2, 12)) ## in rig space, visible parts only
var rest_height := 3.0
var power := 0.0             ## smoothed engine output, 0..~2.4
var tint := Color.CYAN
var audio: ShipAudio
var cam_distance := FAR

var _length := 13.0
var _nozzles: Array[Transform3D] = []
var _plume_mat: ShaderMaterial
var _glow_mat: ShaderMaterial
var _plumes: Array[MeshInstance3D] = []
var _shard_mat: StandardMaterial3D
var _shard_light: OmniLight3D
var _shard_halo: ShaderMaterial
var _bow: MeshInstance3D
var _bow_mat: ShaderMaterial
var _bow_k := 0.0
var _trail: MeshInstance3D
var _trail_mat: ShaderMaterial
var _left := PackedVector4Array()
var _right := PackedVector4Array()
var _trail_tick := 0
var _tip_l := Vector3.ZERO
var _tip_r := Vector3.ZERO
var _trail_k := 0.0
var _shield: MeshInstance3D
var _shield_mat: ShaderMaterial
var _shield_age := 1.0
var _smoke: GPUParticles3D
var _bank := 0.0
var _lean := Vector2.ZERO    ## nose leads the turn: x yaw, y pitch
var _t := 0.0
var _wait := 0
var _acc := 0.0
var _was_state := Ship.State.FLYING
var _was_cruise := Ship.Cruise.OFF
var _was_boost := false
var _was_shield := 1.0
var _settle := 0.0           ## landing-gear compression
var _gear: Node3D
var _gear_k := 1.0           ## 1 = legs down
var _door: Node3D            ## tail ramp, hinged at its origin
var _door_k := 0.0           ## 1 = open
## Degrees that bring each hull's ramp edge down to the pad.
const RAMP := {&"kestrel": 96.0, &"marlin": 78.0, &"wraith": 90.0, &"ox": 118.0}


func build_for(s: Ship) -> void:
	ship = s
	_length = s.stats.length
	_t = float(s.entity_id) * 1.7 # so a fleet does not bob in step
	_wait = s.entity_id % 8
	tint = s.build.get("glow", Color.CYAN)
	model = ModelLib.instance("res://assets/models/ships/%s.glb" % s.build.id)
	if model.has_meta(&"fallback"):
		model.free()
		model = _stand_in(_length)
	model.name = "Model"
	add_child(model)
	ShipPaint.dress(model, s.build)
	bounds = _measure()
	rest_height = maxf(-bounds.position.y + 0.15, 1.0)
	_gear = model.find_child("gear", true, false) as Node3D
	_door = model.find_child("door", true, false) as Node3D
	_gear_k = 0.0 if s.state == Ship.State.FLYING else 1.0
	_door_k = 1.0 if s.state == Ship.State.LANDED else 0.0
	_was_state = s.state; _was_shield = s.shield
	_build_engines()
	_build_shard()
	_tip_l = Vector3(bounds.position.x + 0.1, bounds.get_center().y, bounds.end.z * 0.45)
	_tip_r = Vector3(bounds.end.x - 0.1, _tip_l.y, _tip_l.z)
	audio = ShipAudio.new(s)
	Events.entity_damaged.connect(_on_damaged)


## Marker transforms named prefix0.., topped up with sensible guesses if the model has too few.
func hardpoints(prefix: String, count: int) -> Array[Transform3D]:
	var found := ModelLib.markers(model, prefix)
	var out: Array[Transform3D] = []
	for i in count:
		if i < found.size():
			out.append(found[i])
		else:
			var side := -1.0 if i % 2 == 0 else 1.0
			@warning_ignore("integer_division")
			var row := i / 2
			out.append(Transform3D(Basis.IDENTITY, Vector3(side * bounds.size.x * (0.22 + 0.12 * row), bounds.position.y * 0.3, -_length * (0.32 - 0.08 * row))))
	return out


## Eye point for the closest camera, in body space: at the canopy, lifted just clear of the hull.
func cockpit() -> Vector3:
	var at := ModelLib.markers(model, "cockpit")
	var p := at[0].origin if not at.is_empty() else Vector3(0, bounds.end.y * 0.8, -_length * 0.12)
	return Vector3(p.x, maxf(p.y, 0.0) + _length * 0.05, p.z)


func silence() -> void:
	audio.stop()
	if _trail: _trail.visible = false


# ------------------------------------------------------------------ every physics tick
func tick(delta: float) -> void:
	# Far ships update rarely: nobody can see a bank angle at two kilometres.
	_acc += delta
	_wait -= 1
	if _wait > 0:
		return
	var dt := _acc
	_acc = 0.0
	_t += dt
	var cam := get_viewport().get_camera_3d()
	cam_distance = cam.global_position.distance_to(ship.global_position) if cam else FAR
	_wait = 1 if cam_distance < 450.0 else (3 if cam_distance < 1200.0 else (8 if cam_distance < 3000.0 else 20))
	if ship.state == Ship.State.DEAD:
		return
	_edges()
	_pose(dt)
	_engines(dt)
	_trails(dt)
	audio.tick(dt, cam_distance)
	if _shield_age < 1.0:
		_shield_age = minf(_shield_age + dt / 0.55, 1.0)
		_shield_mat.set_shader_parameter(&"age", _shield_age)
		_shield.visible = _shield_age < 1.0
	var hurt := ship.hull_ratio() < 0.35 and cam_distance < 2500.0
	if hurt != (_smoke != null and _smoke.emitting):
		_burn(hurt)


## Moments: things that happen once when the state changes, on every peer.
func _edges() -> void:
	var at := ship.global_position
	if ship.state != _was_state:
		if ship.state == Ship.State.LANDED:
			_settle = 1.0
			Sfx.play_at(&"ship_land", at)
			Combat.fx(&"smoke", at - Vector3.UP * rest_height, _length * 0.5)
		elif _was_state == Ship.State.LANDED:
			_settle = -0.6
			Sfx.play_at(&"ship_launch", at)
			Combat.fx(&"smoke", at - Vector3.UP * rest_height, _length * 0.7)
		_was_state = ship.state
	if ship.cruise != _was_cruise:
		if ship.cruise == Ship.Cruise.ON:
			Sfx.play_at(&"cruise_on", at, 3.0)
			_ring(3.2, 0.9, 1.6)
			_ring(1.8, 0.55, 1.2)
		elif _was_cruise == Ship.Cruise.ON:
			Sfx.play_at(&"cruise_off", at)
		_was_cruise = ship.cruise
	if ship.boosting != _was_boost:
		_was_boost = ship.boosting
		if _was_boost: _ring(1.7, 0.45, 1.0)
	if (ship.shield > 0.0) != (_was_shield > 0.0):
		Sfx.play_at(&"shield_up" if ship.shield > 0.0 else &"shield_down", at)
	_was_shield = ship.shield


## Legs fold into the hull in flight; the ramp drops once the ship is down.
func _moving_parts(dt: float) -> void:
	if _gear:
		_gear_k = move_toward(_gear_k, 0.0 if ship.state == Ship.State.FLYING else 1.0, dt / 0.9)
		_gear.visible = _gear_k > 0.02
		_gear.scale = Vector3(1.0, maxf(smoothstep(0.0, 1.0, _gear_k), 0.02), 1.0)
	if _door:
		_door_k = move_toward(_door_k, 1.0 if ship.state == Ship.State.LANDED else 0.0, dt / 1.3)
		_door.rotation.x = deg_to_rad(float(RAMP.get(StringName(ship.build.id), 90.0))) * smoothstep(0.0, 1.0, _door_k)


func _pose(dt: float) -> void:
	_moving_parts(dt)
	var i := ship.input
	var flying := ship.state == Ship.State.FLYING
	var k := 1.0 - exp(-minf(float(ship.stats.agility) * 0.9, 5.0) * dt)
	var bank := 0.0
	var lean := Vector2.ZERO
	if flying and not ship.is_disabled():
		var keen := clampf(float(ship.stats.turn) / 60.0, 0.25, 1.15)
		bank = i.steer.x * 0.62 * keen + i.strafe.x * 0.24
		lean = Vector2(-i.steer.x * 0.12, i.steer.y * 0.10 + i.strafe.y * 0.07) * keen
	_bank = lerpf(_bank, bank, k)
	_lean = _lean.lerp(lean, k)
	var up := 0.0
	var sway := 0.0
	var shiver := Vector3.ZERO
	if flying:
		# Hanging off its shard: a slow heave that fades as soon as the ship is going somewhere.
		var still := 1.0 - smoothstep(3.0, 22.0, ship.speed())
		up = (sin(_t * 1.25) * 0.24 + sin(_t * 0.73 + 1.0) * 0.12) * still
		sway = sin(_t * 0.9 + 0.5) * 0.014 * still
		var fight := maxf(ship.lift_strain - 0.25, 0.0) * 0.05 + (0.06 if ship.stalled else 0.0)
		if fight > 0.0:
			shiver = Vector3(sin(_t * 41.0), sin(_t * 53.0 + 1.0), 0.0) * fight
	_settle = move_toward(_settle, 0.0, dt * 2.2)
	if _settle != 0.0:
		up -= sin(absf(_settle) * PI) * 0.35 * signf(_settle)
	transform = Transform3D(Basis.from_euler(Vector3(_lean.y, _lean.x, sway - _bank)), Vector3(shiver.x, up + shiver.y, 0.0))


# ------------------------------------------------------------------ engines
func _build_engines() -> void:
	_nozzles = ModelLib.markers(model, "engine_")
	if _nozzles.is_empty():
		_nozzles = [Transform3D(Basis.IDENTITY, Vector3(0, bounds.get_center().y, bounds.end.z))]
	_plume_mat = _material("plume")
	_glow_mat = _material("glow")
	var r := _length * (0.044 if _nozzles.size() <= 2 else 0.034)
	r = minf(r, 1.7)
	_plume_mat.set_shader_parameter(&"tint", tint)
	_plume_mat.set_shader_parameter(&"radius", r)
	_plume_mat.set_shader_parameter(&"len", r * 7.5)
	_glow_mat.set_shader_parameter(&"tint", tint)
	_glow_mat.set_shader_parameter(&"size", r * 3.4)
	for n in _nozzles.size():
		var p := _mesh(_tube_mesh(), _plume_mat, _nozzles[n].origin)
		p.set_instance_shader_parameter(&"seed", float(n) + ship.entity_id * 0.37)
		p.custom_aabb = AABB(Vector3(-r * 2, -r * 2, 0), Vector3(r * 4, r * 4, r * 26))
		p.visibility_range_end = 1800.0
		_plumes.append(p)
		var g := _mesh(_quad_mesh(), _glow_mat, _nozzles[n].origin + Vector3(0, 0, r * 0.3))
		g.custom_aabb = AABB(Vector3.ONE * -r * 4, Vector3.ONE * r * 8)
		_plumes.append(g)


func _engines(dt: float) -> void:
	var goal := 0.0
	var heat := 0.0
	match ship.state:
		Ship.State.LANDING:
			goal = 0.55
		Ship.State.FLYING:
			if ship.is_disabled():
				goal = 0.25 if sin(_t * 47.0) * sin(_t * 31.0) > 0.55 else 0.0 # coughing
			elif ship.cruise == Ship.Cruise.ON:
				goal = 1.95; heat = 1.0
			elif ship.boosting:
				goal = 1.65; heat = 0.75
			elif ship.coasting:
				goal = 0.0
			else:
				goal = 0.22 + ship.input.throttle * 0.78
				if ship.cruise == Ship.Cruise.CHARGING: # winding up: brighter and faster-pulsing until it lets go
					var c := ship.cruise_charge
					goal = maxf(goal, 0.5) + c * 0.5 + 0.16 * c * sin(_t * (12.0 + 30.0 * c))
					heat = c * 0.7
	power = lerpf(power, goal, 1.0 - exp(-(9.0 if goal > power else 5.0) * dt))
	var lit := power > 0.01
	for p in _plumes:
		if p.visible != lit: p.visible = lit
	if lit:
		_plume_mat.set_shader_parameter(&"power", power)
		_plume_mat.set_shader_parameter(&"heat", clampf(heat * power, 0.0, 1.0))
		_glow_mat.set_shader_parameter(&"power", minf(power, 1.9))
	_bow_k = lerpf(_bow_k, clampf((ship.speed() - 150.0) / 150.0, 0.0, 1.0) if ship.cruise == Ship.Cruise.ON else 0.0, 1.0 - exp(-4.0 * dt))
	if _bow_k > 0.02 and cam_distance < 1200.0:
		if _bow == null:
			_bow_mat = _material("bow")
			_bow_mat.set_shader_parameter(&"tint", tint.lerp(Color.WHITE, 0.35))
			_bow = _mesh(_bubble_mesh(), _bow_mat, bounds.get_center() + Vector3(0, 0, _length * 0.08))
			_bow.scale = Vector3(bounds.size.x * 0.62, maxf(bounds.size.y * 0.9, _length * 0.2), bounds.size.z * 0.74)
		_bow.visible = true
		_bow_mat.set_shader_parameter(&"strength", _bow_k)
	elif _bow and _bow.visible:
		_bow.visible = false
	if _shard_mat:
		var strain := ship.lift_strain
		var pulse := 1.0 + (0.12 + 0.3 * strain) * sin(_t * (2.0 + 9.0 * strain))
		if ship.stalled: pulse *= 0.35 + 0.65 * absf(sin(_t * 23.0) * sin(_t * 9.0)) # losing the argument
		var e := (1.6 + 7.0 * strain) * pulse
		_shard_mat.emission = SHARD_CALM.lerp(SHARD_ANGRY, smoothstep(0.1, 0.8, strain))
		_shard_mat.emission_energy_multiplier = e
		_shard_halo.set_shader_parameter(&"tint", _shard_mat.emission)
		_shard_halo.set_shader_parameter(&"size", _length * (0.24 + 0.85 * strain)) # big enough to spill out round the hull
		_shard_halo.set_shader_parameter(&"power", minf(0.12 * e, 1.1))
		if _shard_light:
			_shard_light.light_color = _shard_mat.emission
			_shard_light.light_energy = 0.25 * e


func _build_shard() -> void:
	_shard_mat = StandardMaterial3D.new()
	_shard_mat.resource_name = "Shard"
	_shard_mat.albedo_color = SHARD_CALM.darkened(0.5)
	_shard_mat.roughness = 0.2
	_shard_mat.emission_enabled = true
	ModelLib.set_material(model, "Shard", _shard_mat)
	var at := ModelLib.markers(model, "shard")
	var rock := at[0].origin if not at.is_empty() else Vector3(0, bounds.position.y * 0.8, _length * 0.08)
	_shard_halo = _material("glow")
	_shard_halo.set_shader_parameter(&"size", _length * 0.24)
	_shard_halo.set_shader_parameter(&"min_px", 0.0)
	_shard_halo.set_shader_parameter(&"pull", 0.0)
	_mesh(_quad_mesh(), _shard_halo, rock).custom_aabb = AABB(Vector3.ONE * -_length, Vector3.ONE * _length * 2.0)
	if ship.is_local_player(): # one real light, for the ship you stare at all day
		_shard_light = OmniLight3D.new()
		_shard_light.omni_range = _length * 0.9
		_shard_light.shadow_enabled = false
		_shard_light.position = rock + Vector3.DOWN * _length * 0.12
		add_child(_shard_light)


func _trails(dt: float) -> void:
	var v := ship.speed()
	var goal := 0.0
	if ship.state == Ship.State.FLYING and cam_distance < 1500.0:
		goal = smoothstep(95.0, 145.0, v) * 0.55
		goal = maxf(goal, smoothstep(0.55, 1.0, absf(ship.input.steer.x)) * smoothstep(50.0, 75.0, v) * 0.4)
		if ship.cruise == Ship.Cruise.ON: goal = 0.9
	_trail_k = move_toward(_trail_k, goal, dt * 1.8)
	if _trail == null:
		if _trail_k <= 0.0:
			return
		_build_trail()
	_trail_tick += 1
	if _trail_tick % 2 == 0:
		return
	var alive := _trail_k > 0.0 or _left[STEPS - 1].w > 0.002
	if not alive:
		if _trail.visible: _trail.visible = false
		return
	var xf := ship.global_transform * transform
	var l := xf * _tip_l
	var r := xf * _tip_r
	if not _trail.visible or l.distance_squared_to(Vector3(_left[0].x, _left[0].y, _left[0].z)) > 2500.0:
		_left.fill(Vector4(l.x, l.y, l.z, 0.0)) # first use, or a teleport
		_right.fill(Vector4(r.x, r.y, r.z, 0.0))
		_trail.visible = true
	_left.insert(0, Vector4(l.x, l.y, l.z, _trail_k)); _left.resize(STEPS)
	_right.insert(0, Vector4(r.x, r.y, r.z, _trail_k)); _right.resize(STEPS)
	_trail_mat.set_shader_parameter(&"left", _left)
	_trail_mat.set_shader_parameter(&"right", _right)
	_trail_mat.set_shader_parameter(&"strength", _trail_k)


func _build_trail() -> void:
	_trail_mat = _material("trail")
	_trail_mat.set_shader_parameter(&"tint", tint.lerp(Color.WHITE, 0.55))
	_trail_mat.set_shader_parameter(&"tip_left", _tip_l)
	_trail_mat.set_shader_parameter(&"tip_right", _tip_r)
	_trail_mat.set_shader_parameter(&"width", clampf(_length * 0.007, 0.06, 0.3))
	_left.resize(STEPS); _right.resize(STEPS)
	_trail = _mesh(_ribbon_mesh(), _trail_mat, Vector3.ZERO)
	_trail.custom_aabb = AABB(Vector3.ONE * -260.0, Vector3.ONE * 520.0)
	_trail.visible = false


## Expanding pressure ring left hanging in the air behind the ship.
func _ring(size: float, seconds: float, strength: float) -> void:
	if cam_distance > 1500.0 or Game.world == null:
		return
	var m := _material("ring")
	m.set_shader_parameter(&"tint", tint.lerp(Color.WHITE, 0.4))
	m.set_shader_parameter(&"strength", strength)
	var r := MeshInstance3D.new()
	r.mesh = _quad_mesh(); r.material_override = m
	r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Game.world.fx_root.add_child(r)
	r.global_transform = Transform3D(ship.global_basis.orthonormalized().scaled(Vector3.ONE * _length * size), ship.global_position)
	var start := ship.global_position
	var drift := ship.velocity() * 0.75 # hangs back, but does not vanish behind a ship doing 300
	var tw := r.create_tween()
	tw.tween_method(func(a: float) -> void:
		m.set_shader_parameter(&"age", a)
		r.global_position = start + drift * a * seconds, 0.0, 1.0, seconds)
	tw.tween_callback(r.queue_free)


# ------------------------------------------------------------------ damage
func _on_damaged(id: int, amount: float, _source: int, pos: Vector3) -> void:
	if id != ship.entity_id or ship.state == Ship.State.DEAD:
		return
	if ship.is_local_player():
		var cam := get_viewport().get_camera_3d() as ChaseCamera
		if cam and cam.subject == ship:
			cam.shake(clampf(amount / float(ship.stats.hull) * 3.5, 0.08, 0.75))
	if cam_distance > 1500.0:
		return
	if ship.shield <= 0.0:
		Sfx.play_at(&"hull_hit", pos)
		return
	Sfx.play_at(&"shield_hit", pos, -3.0)
	if _shield == null:
		_shield_mat = _material("shield")
		_shield_mat.set_shader_parameter(&"tint", tint)
		_shield = _mesh(_bubble_mesh(), _shield_mat, bounds.get_center())
		_shield.scale = Vector3(bounds.size.x * 0.66, maxf(bounds.size.y * 0.85, _length * 0.16), bounds.size.z * 0.62)
	var local := (_shield.global_transform.affine_inverse() * pos)
	_shield_mat.set_shader_parameter(&"hit_dir", local.normalized() if local.length_squared() > 0.001 else Vector3.FORWARD)
	_shield_mat.set_shader_parameter(&"strength", clampf(0.7 + amount / 60.0, 0.7, 2.2))
	_shield_mat.set_shader_parameter(&"age", 0.0)
	_shield_age = 0.0
	_shield.visible = true


func _burn(on: bool) -> void:
	if _smoke == null:
		if not on: return
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = _length * 0.06
		pm.gravity = Vector3(0, 3.0, 0)
		pm.initial_velocity_min = 0.5; pm.initial_velocity_max = 3.0; pm.spread = 180.0
		pm.inherit_velocity_ratio = 0.35 # hangs in view a moment before it falls behind
		pm.angle_min = 0.0; pm.angle_max = 360.0
		pm.scale_min = _length * 0.09; pm.scale_max = _length * 0.16
		var c := Curve.new(); c.max_value = 4.0
		c.add_point(Vector2(0, 0.6)); c.add_point(Vector2(1, 3.4))
		var ct := CurveTexture.new(); ct.curve = c
		pm.scale_curve = ct
		_smoke = GPUParticles3D.new()
		_smoke.process_material = pm
		var q := QuadMesh.new(); q.material = _material("smoke")
		_smoke.draw_pass_1 = q
		_smoke.amount = 110; _smoke.lifetime = 1.6
		_smoke.local_coords = false
		_smoke.interpolate = true; _smoke.fixed_fps = 60 # 145 m/s leaves gaps at the default 30
		_smoke.visibility_aabb = AABB(Vector3.ONE * -250.0, Vector3.ONE * 500.0)
		_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_smoke.position = Vector3(bounds.size.x * 0.12, bounds.end.y * 0.4, bounds.end.z * 0.5)
		add_child(_smoke)
	_smoke.emitting = on


## A fan of burning decoys dropped behind the ship.
func flares() -> void:
	Sfx.play_at(&"flare", ship.global_position)
	if Game.world == null or cam_distance > 3000.0:
		return
	var b := ship.global_basis
	for k in 8:
		var m := _material("glow")
		m.set_shader_parameter(&"tint", Color(1.0, 0.62, 0.28))
		m.set_shader_parameter(&"size", 1.5)
		var g := MeshInstance3D.new()
		g.mesh = _quad_mesh(); g.material_override = m
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.custom_aabb = AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0)
		g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		Game.world.fx_root.add_child(g)
		var side := (float(k) - 3.5) / 3.5
		var from := ship.global_position + b.z * _length * 0.4
		var push := ship.velocity() * 0.95 + b.x * side * 30.0 + b.z * 7.0 + b.y * (16.0 - absf(side) * 12.0)
		var tw := g.create_tween()
		tw.tween_method(func(t: float) -> void:
			g.global_position = from + push * t * (1.0 - 0.22 * t) + Vector3.DOWN * 5.0 * t * t
			m.set_shader_parameter(&"power", (1.0 - t / ShipFlight.FLARE_TIME) * (1.3 + 0.5 * sin(t * 40.0 + k * 2.0))), 0.0, ShipFlight.FLARE_TIME, ShipFlight.FLARE_TIME)
		tw.tween_callback(g.queue_free)


# ------------------------------------------------------------------ building blocks
func _measure() -> AABB:
	var out := AABB()
	var first := true
	for mi in ModelLib.meshes(model):
		var n: Node = mi
		var t := Transform3D.IDENTITY
		var shown := true
		while n != self:
			if n is Node3D:
				t = (n as Node3D).transform * t
				shown = shown and (n as Node3D).visible
			n = n.get_parent()
		if shown and mi.mesh:
			out = t * mi.get_aabb() if first else out.merge(t * mi.get_aabb())
			first = false
	return bounds if first else out


func _mesh(mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(mi)
	return mi


static func _material(shader_name: String) -> ShaderMaterial:
	if not _shader.has(shader_name):
		_shader[shader_name] = load("res://game/ship/fx/%s.gdshader" % shader_name)
	var m := ShaderMaterial.new()
	m.shader = _shader[shader_name]
	return m


static func _quad_mesh() -> QuadMesh:
	if _quad == null:
		_quad = QuadMesh.new()
	return _quad


static func _bubble_mesh() -> SphereMesh:
	if _bubble == null:
		_bubble = SphereMesh.new()
		_bubble.radius = 1.0; _bubble.height = 2.0
		_bubble.radial_segments = 32; _bubble.rings = 16
	return _bubble


## Unit open tube, UV.y running from nozzle to tip; plume.gdshader gives it its shape.
static func _tube_mesh() -> ArrayMesh:
	if _tube == null:
		var v := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
		for ring in 13:
			for s in 15:
				var a := TAU * s / 14.0
				v.append(Vector3(cos(a), sin(a), ring / 12.0))
				uv.append(Vector2(s / 14.0, pow(ring / 12.0, 1.4)))
		for ring in 12:
			for s in 14:
				var o := ring * 15 + s
				idx.append_array([o, o + 1, o + 15, o + 1, o + 16, o + 15])
		_tube = _arrays(v, uv, idx)
	return _tube


static func _ribbon_mesh() -> ArrayMesh:
	if _ribbon == null:
		var v := PackedVector3Array(); var uv := PackedVector2Array(); var idx := PackedInt32Array()
		for side in 2:
			for i in STEPS + 1:
				v.append(Vector3(side, i, -1)); v.append(Vector3(side, i, 1))
				uv.append(Vector2.ZERO); uv.append(Vector2.ZERO)
				if i < STEPS:
					var o := side * (STEPS + 1) * 2 + i * 2
					idx.append_array([o, o + 1, o + 2, o + 1, o + 3, o + 2])
		_ribbon = _arrays(v, uv, idx)
	return _ribbon


static func _arrays(v: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## A recognisable little ship for when the .glb is not there yet.
static func _stand_in(l: float) -> Node3D:
	var root := Node3D.new()
	root.set_meta(&"fallback", true)
	var part := func(mesh: PrimitiveMesh, mat_name: String, at: Vector3, rot := Vector3.ZERO) -> void:
		var m := StandardMaterial3D.new()
		m.resource_name = mat_name
		m.albedo_color = Color(0.12, 0.12, 0.16)
		mesh.material = m
		var mi := MeshInstance3D.new()
		mi.mesh = mesh; mi.position = at * l; mi.rotation_degrees = rot
		root.add_child(mi)
	var nose := PrismMesh.new(); nose.size = Vector3(0.2, 0.5, 0.11) * l
	part.call(nose, "Paint", Vector3(0, 0, -0.25), Vector3(-90, 0, 0))
	var body := BoxMesh.new(); body.size = Vector3(0.2, 0.13, 0.42) * l
	part.call(body, "Paint", Vector3(0, 0, 0.2))
	var wing := PrismMesh.new(); wing.size = Vector3(0.86, 0.34, 0.025) * l
	part.call(wing, "Paint2", Vector3(0, -0.01, 0.2), Vector3(-90, 0, 0))
	var fin := PrismMesh.new(); fin.size = Vector3(0.2, 0.16, 0.02) * l; fin.left_to_right = 1.0
	part.call(fin, "Paint2", Vector3(0, 0.13, 0.31), Vector3(0, -90, 0))
	var glass := SphereMesh.new(); glass.radius = 0.055 * l; glass.height = 0.11 * l
	part.call(glass, "Glass", Vector3(0, 0.06, -0.04))
	var rock := SphereMesh.new(); rock.radius = 0.05 * l; rock.height = 0.14 * l; rock.radial_segments = 6; rock.rings = 2
	part.call(rock, "Shard", Vector3(0, -0.09, 0.08))
	for s: float in [-1.0, 1.0]:
		var e := Node3D.new()
		e.name = "engine_%d" % (0 if s < 0.0 else 1); e.position = Vector3(0.07 * s, 0.0, 0.42) * l
		root.add_child(e)
	return root
