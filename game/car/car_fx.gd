class_name CarFx
extends Node3D
## Everything about a car that is seen or heard but not simulated. Works the same for my car and for remote ones,
## because it only reads Car's public state. Cars far from the camera cost next to nothing.

const NEAR := 85.0
const MID := 260.0
const SPIN_CAP := 32.0              ## rad/s; faster than this just strobes
var car: Car
var _audio: CarAudio
var _wheels: Array = []
var _roll := PackedFloat32Array([0, 0, 0, 0])
var _last_mark: PackedVector3Array = [Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF]
var _steer := 0.0
var _lit := -1
var _flames: Array[MeshInstance3D] = []
var _flame_light: OmniLight3D
var _flame := 0.0
var _pop := 0.0
var _heads: SpotLight3D
var _pool: Node3D
var _siren_mats: Array = []
var _siren_lights: Array[OmniLight3D] = []
var _siren_on := false
var _smoke_debt := 0.0
var _tick := 0
var scrape := 0.0                   ## 0..1 grinding along something, read by the audio
var screech := 0.0                  ## 0..1 tyres complaining, read by the audio


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_tick = car.entity_id
	_wheels = CarLook.wheels(car.model)
	var holder := car.model.get_node_or_null(^"Wheels") as Node3D
	if holder: holder.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_pool = car.model.get_node_or_null(^"Neon/pool") as Node3D
	if _pool: _pool.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var box := CarLook.bounds(car.model)
	_heads = SpotLight3D.new()
	_heads.position = Vector3(0, 0.68, box.position.z + 0.1)
	_heads.rotation.x = deg_to_rad(-5.0)
	_heads.light_color = Color("ffeed2")
	_heads.spot_range = 62.0 if car.is_local_player() else 34.0
	_heads.spot_angle = 36.0; _heads.spot_angle_attenuation = 1.4; _heads.spot_attenuation = 0.9
	_heads.light_energy = 7.0 if car.is_local_player() else 3.5
	_heads.distance_fade_enabled = true; _heads.distance_fade_begin = 60.0; _heads.distance_fade_length = 25.0
	add_child(_heads)
	_find_siren()


# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	_tick += 1
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(car.global_position) if cam else 0.0
	if d > MID:
		if _audio: _audio.quiet()
		return
	if d > NEAR:
		if _tick & 7 == 0:
			_lights()
			_sirens()
		if _audio and d > 130.0: _audio.quiet()
		return
	var v := car.velocity()
	var sp := v.length()
	_lights()
	_sirens()
	_turn_wheels(delta, v, sp)
	_level_neon()
	_tyres(delta, v, sp)
	_nitro(delta)
	if car.armor_ratio() < 0.35 and _tick & 3 == 0:
		_engine_smoke(v)
	scrape = maxf(scrape - delta * 5.0, 0.0)
	if _audio == null:
		_audio = CarAudio.new(); _audio.car = car; _audio.fx = self
		add_child(_audio)
	_audio.update(delta, d, sp)


func _physics_process(_delta: float) -> void:
	if car.freeze or car.sleeping or (car.lod == Car.LOD_SIMPLE and car._promoted <= 0.0):
		return
	var st := PhysicsServer3D.body_get_direct_state(car.get_rid())
	for i in mini(st.get_contact_count(), 3):
		var n := st.get_contact_local_normal(i)
		var rub := st.get_contact_local_velocity_at_position(i).slide(n).length()
		if rub > 5.0 and (absf(n.y) < 0.6 or car.grounded < 2) and not st.get_contact_collider_object(i) is Car:
			scrape = minf(scrape + 0.4, 1.0)
			GroundFx.of(car).sparks(st.get_contact_collider_position(i), (n * 0.35 - car.linear_velocity.normalized() * 0.5 + Vector3.UP * 0.3).normalized(), 2, clampf(rub / 25.0, 0.4, 1.4))


func _turn_wheels(delta: float, v: Vector3, sp: float) -> void:
	if _wheels.size() < 4:
		return
	var vf := -v.dot(car.global_basis.z)
	var lock := -car.input.steer * lerpf(0.58, 0.14, clampf(sp / 60.0, 0.0, 1.0))
	if car.drifting:
		lock = lock * 0.35 - car.slip_angle * 0.8      # front wheels keep pointing where the car is going
	_steer = lerpf(_steer, clampf(lock, -0.72, 0.72), 1.0 - exp(-16.0 * delta))
	var turn := clampf(vf / Car.WHEEL_RADIUS, -SPIN_CAP, SPIN_CAP)
	var hand := car.input.handbrake and car.is_local_player()
	for i in 4:
		var rate := turn
		if i >= 2:
			if hand and not car.input.throttle > 0.5: rate = 0.0
			elif car.wheelspin > 0.0: rate = lerpf(turn, SPIN_CAP, car.wheelspin * 0.8)
		_roll[i] = fposmod(_roll[i] + rate * delta, TAU)
		(_wheels[i] as Node3D).transform = CarLook.wheel_pose(car.hubs[i], clampf(car.wheel_offset[i], -0.12, 0.16), _steer if i < 2 else 0.0, _roll[i])


## The neon spill belongs to the road, not to the body: tilt it back by however much the springs have moved.
func _level_neon() -> void:
	if _pool == null:
		return
	var o := car.wheel_offset
	var front := (o[0] + o[1]) * 0.5; var rear := (o[2] + o[3]) * 0.5
	var left := (o[0] + o[2]) * 0.5; var right := (o[1] + o[3]) * 0.5
	var base := car.hubs[2].z - car.hubs[0].z; var track := car.hubs[1].x - car.hubs[0].x
	_pool.visible = car.grounded >= 2
	_pool.position.y = (front + rear) * 0.5 + 0.035
	_pool.rotation = Vector3(atan2(front - rear, base), 0.0, atan2(right - left, track))


func _tyres(delta: float, v: Vector3, sp: float) -> void:
	var t := Car.now()
	var side := smoothstep(0.13, 0.5, absf(car.slip_angle)) if sp > 4.0 else 0.0
	var burn := car.wheelspin * (1.0 if sp < 16.0 else 0.5)
	var lock := 0.55 if car.braking and sp > 9.0 and car.input.brake + float(car.input.handbrake) > 0.9 else 0.0
	var rear := clampf(maxf(side, maxf(burn, lock)), 0.0, 1.0)
	var front := clampf(maxf(side * 0.6, lock), 0.0, 1.0)
	screech = lerpf(screech, rear if car.grounded >= 2 else 0.0, 1.0 - exp(-14.0 * delta))
	if car.grounded < 2 or car.lod == Car.LOD_SIMPLE:
		_last_mark.fill(Vector3.INF)
		return
	var fx := GroundFx.of(car)
	var xf := car.get_global_transform_interpolated()
	var up := xf.basis.y
	for i in 4:
		var amount := front if i < 2 else rear
		if amount < 0.2:
			_last_mark[i] = Vector3.INF
			continue
		var at := xf * (car.hubs[i] + Vector3(0, car.wheel_offset[i] - car.hubs[i].y, 0))
		if not _last_mark[i].is_finite():
			_last_mark[i] = at
		elif at.distance_squared_to(_last_mark[i]) > 0.2:
			fx.skid(_last_mark[i], at, up, 0.2, amount)
			_last_mark[i] = at
	var thick := maxf(side, burn * 0.9)
	if thick > 0.22:
		_smoke_debt += delta * lerpf(30.0, 110.0, thick)
		var tint := Color(0.78, 0.76, 0.84).lerp(car.build.get("neon", Color.WHITE), 0.22 if car.build.get("neon_on", false) else 0.0)
		tint.a = lerpf(0.16, 0.5, thick)
		while _smoke_debt > 1.0:
			_smoke_debt -= 1.0
			var i := 2 + (randi() & 1)
			var at := xf * (car.hubs[i] + Vector3(0, 0.08 - car.hubs[i].y, 0.18)) - v * delta * randf()
			fx.smoke(at, v * 0.32 + Vector3(randf() - 0.5, 0.5 + randf() * 0.6, randf() - 0.5) * 1.6, tint, 0.34 + randf() * 0.2)
	if car.spiked_until > t and sp > 6.0 and _tick & 1 == 0:
		var i := _tick / 2 % 4
		fx.sparks(xf * (car.hubs[i] - Vector3(0, car.hubs[i].y - 0.05, 0)), (-v / sp + Vector3.UP * 0.5).normalized(), 2, 0.8)


func _nitro(delta: float) -> void:
	_pop = maxf(_pop - delta, 0.0)
	_flame = lerpf(_flame, 1.0 if car.nitro_active else 0.0, 1.0 - exp(-(18.0 if car.nitro_active else 10.0) * delta))
	var power := maxf(_flame, 0.55 if _pop > 0.0 else 0.0)
	if power > 0.03 and _flames.is_empty():
		_build_flames()
	for i in _flames.size():
		_flames[i].visible = power > 0.03
		_flames[i].set_instance_shader_parameter(&"power", power)
	if _flame_light:
		_flame_light.visible = power > 0.03
		_flame_light.light_energy = power * (0.9 + randf() * 0.4)


func _build_flames() -> void:
	var at := ModelLib.markers(car.model, "exhaust_")
	if at.is_empty():
		var z := CarLook.bounds(car.model).end.z
		at = [Transform3D(Basis.IDENTITY, Vector3(-0.45, 0.32, z)), Transform3D(Basis.IDENTITY, Vector3(0.45, 0.32, z))]
	var c: Color = Color("2f7dff").lerp(car.build.get("neon", Color("4fa8ff")), 0.35)
	var quad := QuadMesh.new()
	for i in mini(at.size(), 4):
		for glare in 2:
			var f := MeshInstance3D.new()
			f.mesh = quad
			f.material_override = _flame_mat(c, glare)
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			f.custom_aabb = AABB(Vector3.ONE * -1.2, Vector3.ONE * 2.4)
			f.position = at[i].origin + Vector3(0, 0, 0.02)
			add_child(f)
			f.set_instance_shader_parameter(&"seed", float(i) * 3.7)
			_flames.append(f)
	_flame_light = OmniLight3D.new()
	_flame_light.light_color = Color("6fb0ff"); _flame_light.omni_range = 6.5
	_flame_light.position = Vector3(0, 0.5, at[0].origin.z + 0.6)
	add_child(_flame_light)


func _lights() -> void:
	var dark := car.disabled()
	if dark and not car.dead and _tick / 5 % 3 == 0: dark = false       # EMP flicker
	var state := (0 if dark else 1) | (2 if car.braking and not dark else 0)
	if state != _lit:
		_lit = state
		CarLook.set_lights(car.model, state & 1, state & 2)
		_heads.visible = state & 1


func _find_siren() -> void:
	for mi in ModelLib.meshes(car.model):
		for s in mi.mesh.get_surface_count() if mi.mesh else 0:
			var m := mi.mesh.surface_get_material(s)
			if m and m.resource_name.begins_with("Siren"):
				var red := m.resource_name.begins_with("SirenRed")
				_siren_mats.append([mi, s, red])
				mi.set_surface_override_material(s, CarLook.glow(_siren_color(red), 0.25))


func _siren_color(red: bool) -> Color: return Color("ff1830") if red else Color("1f5cff")


func _sirens() -> void:
	if not car.siren and not _siren_on:
		return
	if car.siren and _siren_lights.is_empty():
		for i in 2:
			var l := OmniLight3D.new()
			l.light_color = _siren_color(i == 0)
			l.omni_range = 17.0; l.omni_attenuation = 1.1; l.position = Vector3((i * 2 - 1) * 0.5, 1.9, 0.2)
			l.distance_fade_enabled = true; l.distance_fade_begin = 90.0; l.distance_fade_length = 40.0
			add_child(l)
			_siren_lights.append(l)
	_siren_on = car.siren
	var beat := Car.now() * 2.3 + car.entity_id * 0.37
	for i in 2:
		# Two quick flashes each side, then swap: reads as police even at a glance.
		var ph := fposmod(beat + i * 0.5, 1.0)
		var on := car.siren and (ph < 0.12 or (ph > 0.2 and ph < 0.36))
		for e: Array in _siren_mats:
			if e[2] == (i == 0):
				(e[0] as MeshInstance3D).set_surface_override_material(e[1], CarLook.glow(_siren_color(i == 0), 14.0 if on else 0.25))
		if i < _siren_lights.size():
			_siren_lights[i].light_energy = 9.0 if on else 0.0


func _engine_smoke(v: Vector3) -> void:
	var bad := 1.0 - car.armor_ratio() / 0.35
	var at := car.global_transform * Vector3(randf() - 0.5, 0.9, CarLook.bounds(car.model).position.z + 0.8)
	GroundFx.of(car).smoke(at, v * 0.6 + Vector3.UP * 2.2, Color(0.09, 0.08, 0.1, lerpf(0.25, 0.7, bad)), 0.3)
	if car.dead and randf() < 0.6:
		GroundFx.of(car).sparks(at, Vector3.UP, 1, 0.8, Color(1.0, 0.45, 0.12))


# ------------------------------------------------------------------ moments, called by Car
func on_shift(up: bool) -> void:
	if _audio: _audio.shifted(up)
	if up and car.input.throttle > 0.8 and car.rpm > 0.7:
		_pop = 0.07


func on_land(drop: float) -> void:
	if drop < 2.0:
		return
	Sfx.play_at(&"car_land", car.global_position, clampf(-14.0 + drop, -14.0, 3.0), clampf(1250.0 / car.mass, 0.75, 1.2))
	kick(clampf(drop / 22.0, 0.05, 0.6))
	if drop > 5.0:
		var g := GroundFx.of(car)
		for i in 10:
			var a := TAU * i / 10.0
			g.smoke(car.global_position + Vector3(cos(a), 0.1, sin(a)) * 1.2, car.linear_velocity * 0.4 + Vector3(cos(a), 0.2, sin(a)) * 3.0, Color(0.6, 0.57, 0.66, 0.2), 0.5)
		g.sparks(car.global_position + Vector3.UP * 0.1, -car.linear_velocity.normalized(), 8)


func on_hit(at: Vector3, hit: float) -> void:
	Sfx.play_at(&"car_crash", at, clampf(-16.0 + hit * 0.9, -14.0, 5.0), clampf(1.25 - hit * 0.012, 0.75, 1.2) * clampf(sqrt(1300.0 / car.mass), 0.7, 1.15))
	var out := (at - car.global_position).normalized()
	GroundFx.of(car).sparks(at, (out + Vector3.UP * 0.4).normalized(), clampi(int(hit * 1.6), 5, 34), clampf(hit / 14.0, 0.5, 1.7))
	kick(clampf(hit / 26.0, 0.08, 0.85))


func on_spiked() -> void:
	Sfx.play_at(&"spike", car.global_position, 2.0)
	kick(0.5)


func on_wrecked() -> void:
	Sfx.play_at(&"car_explode", car.global_position, 6.0)
	var g := GroundFx.of(car)
	for i in 26:
		var dir := Vector3(randf() - 0.5, randf() * 0.9, randf() - 0.5).normalized()
		g.smoke(car.global_position + dir, dir * (4.0 + randf() * 8.0), Color(0.08, 0.07, 0.09, 0.75), 0.9)
	g.sparks(car.global_position + Vector3.UP, Vector3.UP, 60, 1.8, Color(1.0, 0.5, 0.15))
	for mi in ModelLib.meshes(car.model):
		mi.material_overlay = _soot()
	var neon := car.model.get_node_or_null(^"Neon") as Node3D
	if neon: neon.visible = false
	kick(1.0)


static var _flame_mats := {}
static func _flame_mat(c: Color, glare: int) -> ShaderMaterial:
	var key := "%s%d" % [c.to_html(), glare]
	if not _flame_mats.has(key):
		var m := ShaderMaterial.new(); m.shader = preload("res://game/car/flame.gdshader")
		m.set_shader_parameter(&"color", c)
		m.set_shader_parameter(&"glare", float(glare))
		_flame_mats[key] = m
	return _flame_mats[key]


static var _soot_mat: StandardMaterial3D
static func _soot() -> StandardMaterial3D:
	if _soot_mat == null:
		_soot_mat = StandardMaterial3D.new()
		_soot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_soot_mat.albedo_color = Color(0.015, 0.013, 0.015, 0.88); _soot_mat.roughness = 1.0
	return _soot_mat


func on_teleport() -> void:
	_last_mark.fill(Vector3.INF)


## Camera shake, felt only by whoever is driving this car.
func kick(amount: float) -> void:
	if car.is_local_player() and Game.player and Game.player.camera is ChaseCamera and Game.player.car == car:
		(Game.player.camera as ChaseCamera).shake(amount)
