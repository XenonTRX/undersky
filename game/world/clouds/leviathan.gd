extends CreatureBody
## The thing in the Pale Maw. It is blind to the quiet: speed, boost, cruise and gunfire wake it.
## It hunts with a lure that glows exactly like the relic. Order of events: a light ahead that is not the
## relic, a flank that takes too long to pass, every light on its body going out, then the mouth.
## The head is what gets replicated; every peer trails the same body behind it.

enum S { LURK, STALK, TELL, CHARGE, PASS, FLEE }

const JOINTS := 24
const STEP := 16.52                 ## metres between joints; LEV_LENGTH / 23 in tools/blender/make_sky.py
const LURE_AT := Vector3(0, 34.2, -105.5)
const BITE_AT := Vector3(0, -2, -48)
const BITE_REACH := 40.0
const BITE_DAMAGE := 430.0
const TELL_TIME := 2.1
const CHARGE_TIME := 3.4
const CHARGE_SPEED := 215.0
const CHARGE_TURN := 24.0           ## deg/s: turn across it and it cannot follow
const FLINCH := 1500.0              ## damage in a few seconds that breaks off an attack

var st := S.LURK
var alert := 0.0                    ## 0 asleep .. 1 hunting
var target_id := 0
var _t := 0.0                       ## time in state
var _life := 0.0
var _speed := 20.0
var _dir := Vector3.FORWARD
var _up := Vector3.UP
var _spin := 1.0
var _recent := 0.0
var _bitten := false
var _rng := RandomNumberGenerator.new()

# looks, eased on every peer
var _jaw := 0.1; var _glow := 0.05; var _eyes := 0.0; var _throat := 0.0; var _lure := 1.0; var _hurt := 0.0
var _swim := 0.0
var _now_p := PackedVector3Array(); var _was_p := PackedVector3Array()
var _now_u := PackedVector3Array()
var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _flare: MeshInstance3D
var _light: OmniLight3D
var _voice: AudioStreamPlayer3D
var _joints: Array[CollisionShape3D] = []


func _ready() -> void:
	_rng.seed = int(creature.spawn_data.get("seed", 5))
	linger = 14.0
	_dir = -creature.global_basis.z
	for i in JOINTS:
		_now_p.append(creature.global_position - _dir * STEP * i)
		_now_u.append(Vector3.UP)
	_was_p = _now_p.duplicate()
	_joints.append(sphere(23.0)) # skull
	_joints.append(sphere(25.0))
	for i in range(1, JOINTS, 2):
		_joints.append(sphere(_girth(float(i) / (JOINTS - 1))))
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/sky/beast.gdshader")
	_mat.set_shader_parameter(&"noise_tex", load(SkyMeshes.NOISE))
	_mat.set_shader_parameter(&"spined", true)
	_mat.set_shader_parameter(&"spine_step", STEP)
	_mat.set_shader_parameter(&"flap_amp", 0.30)
	_mesh = MeshInstance3D.new()
	_mesh.mesh = SkyMeshes.find("leviathan", "leviathan")
	_mesh.material_override = _mat
	_mesh.top_level = true
	_mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mesh.custom_aabb = AABB(Vector3.ONE * -480.0, Vector3.ONE * 960.0)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	var c := DangerCloud.relic_color(Db.CLOUDS[&"pale_maw"].relic)
	_mat.set_shader_parameter(&"lure_col", c)
	_flare = SkyMeshes.flare_node(c, 44.0, 1.6)
	_mesh.add_child(_flare)
	_light = OmniLight3D.new()
	_light.light_color = c
	_light.omni_range = 95.0
	_light.light_energy = 5.0
	_light.shadow_enabled = false
	_mesh.add_child(_light)
	_voice = Sfx.attach_loop(&"relic_hum", _mesh, -4.0)
	_voice.max_distance = 700.0


static func _girth(s: float) -> float:
	return 25.0 * (0.90 + 0.42 * exp(-pow((s - 0.22) / 0.16, 2.0))) * pow(1.0 - s, 0.62) * 0.9 + 1.5


# ------------------------------------------------------------------ brain (host)
func think(delta: float) -> void:
	_t += delta
	_recent = maxf(_recent - delta * 300.0, 0.0)
	var c: Dictionary = Db.CLOUDS[&"pale_maw"]
	var heart: Vector3 = c.pos
	var at := creature.global_position
	var near := prey(heart, float(c.radius) * 1.35)
	var s: Ship = null
	var d := INF
	for p: Array in near:
		# It goes for what it hears best, not what is closest.
		var dist: float = p[0].global_position.distance_to(at)
		var score := dist / (0.35 + CloudHazards.noise_of(p[0]))
		if score < d:
			d = score
			s = p[0]
	if s:
		target_id = s.entity_id
		d = s.global_position.distance_to(at)
		var loud := CloudHazards.noise_of(s)
		var hears := 170.0 + 850.0 * loud
		if d < hears:
			alert = minf(alert + delta * (0.04 + 0.42 * loud) * (1.25 - d / hears), 1.0)
		else:
			alert = maxf(alert - delta * 0.05, 0.0)
	else:
		target_id = 0
		alert = maxf(alert - delta * 0.15, 0.0)
	var goal := heart
	var top := 22.0
	var turn := 20.0
	match st:
		S.LURK:
			if s:
				# Hang the light in front of them, a little to one side of the way to the real one.
				var way := (heart - s.global_position)
				way = way.normalized() if way.length() > 60.0 else -s.global_basis.z
				goal = s.global_position + way.rotated(Vector3.UP, 0.55 * _spin) * 330.0
				if at.distance_to(goal) < 90.0:
					goal = s.global_position
					top = 6.0
				else:
					top = 60.0
				if d < 185.0 or alert >= 1.0:
					_go(S.TELL)
				elif alert > 0.55 and _t > 4.0:
					_go(S.STALK)
			else:
				goal = heart + Vector3(cos(_life * 0.06), sin(_life * 0.05) * 0.25, sin(_life * 0.06)) * float(c.radius) * 0.45
		S.STALK:
			top = 88.0
			turn = 34.0
			if s == null or alert < 0.15:
				_go(S.LURK)
			else:
				# Round and round, close enough for the flank to fill the view.
				var out := (at - s.global_position)
				out = Vector3(out.x, 0, out.z).normalized() if out.length() > 1.0 else Vector3.RIGHT
				var ring := 165.0 + 70.0 * sin(_life * 0.4)
				goal = s.global_position + s.velocity() * 1.2 + out.rotated(Vector3.UP, 0.75 * _spin) * ring + Vector3.UP * sin(_life * 0.33) * 60.0
				if _t > lerpf(12.0, 3.5, alert):
					_go(S.TELL)
		S.TELL:
			turn = 75.0
			top = 14.0
			if s == null:
				_go(S.LURK)
			else:
				goal = s.global_position
				if _t > TELL_TIME:
					_bitten = false
					_go(S.CHARGE)
		S.CHARGE:
			top = CHARGE_SPEED
			turn = CHARGE_TURN
			if s:
				goal = s.global_position + s.velocity() * clampf(d / CHARGE_SPEED, 0.0, 1.0) * 0.8
			_bite()
			if _t > CHARGE_TIME or _bitten or at.distance_to(heart) > float(c.radius) * 1.2:
				_go(S.PASS)
		S.PASS:
			top = lerpf(150.0, 70.0, clampf(_t / 5.0, 0.0, 1.0))
			turn = 26.0
			goal = heart + (at - heart).rotated(Vector3.UP, 0.9 * _spin).limit_length(float(c.radius) * 0.6)
			if _t < 1.6:
				goal = at + _dir * 300.0
			if _t > lerpf(8.5, 4.5, alert):
				alert *= 0.75
				_go(S.LURK if alert <= 0.35 or s == null else S.TELL if alert > 0.6 else S.STALK)
		S.FLEE:
			top = 150.0
			turn = 45.0
			if s:
				goal = at + (at - s.global_position).normalized() * 400.0 + Vector3.DOWN * 120.0
			if at.distance_to(heart) > float(c.radius) * 0.85:
				goal = heart + (at - heart).rotated(Vector3.UP, 0.8 * _spin).normalized() * float(c.radius) * 0.7
			if _t > 16.0:
				alert = 0.2
				_go(S.LURK)
	if st != S.CHARGE and at.distance_to(heart) > float(c.radius) * 0.95 and st != S.PASS:
		goal = heart
	_swim_towards(goal, top, turn, delta)


func _swim_towards(goal: Vector3, top: float, turn_deg: float, delta: float) -> void:
	var at := creature.global_position
	var want := at.direction_to(goal) if at.distance_to(goal) > 1.0 else _dir
	want.y = clampf(want.y, -0.75, 0.75) # it never goes vertical; that much body needs room
	want = want.normalized()
	var ang := _dir.angle_to(want)
	var before := _dir
	if ang > 0.001:
		var axis := _dir.cross(want)
		axis = axis.normalized() if axis.length() > 0.001 else Vector3.UP
		_dir = _dir.rotated(axis, minf(ang, deg_to_rad(turn_deg) * delta)).normalized()
	_speed = move_toward(_speed, top, (150.0 if st == S.CHARGE else 45.0) * delta)
	var yaw_rate := before.cross(_dir).y / maxf(delta, 0.0001)
	var bank := (Vector3.UP - before.cross(Vector3.UP).normalized() * yaw_rate * 0.9).normalized()
	_up = _up.lerp(bank, 1.0 - exp(-1.5 * delta)).normalized()
	creature.motion = _dir * _speed
	creature.global_transform = Transform3D(Basis.looking_at(_dir, _up), at + creature.motion * delta)


func _go(next: S) -> void:
	st = next
	_t = 0.0
	if next == S.STALK or next == S.PASS:
		_spin = 1.0 if _rng.randf() < 0.5 else -1.0
	if next in [S.TELL, S.CHARGE, S.FLEE, S.STALK]:
		Entities.event(creature.entity_id, &"mood", [next])


func _bite() -> void:
	if _bitten:
		return
	var mouth := creature.global_transform * BITE_AT
	for p: Array in prey(mouth, BITE_REACH + 20.0):
		var s: Ship = p[0]
		if p[1] < BITE_REACH + float(s.stats.length) * 0.4:
			_bitten = true
			Entities.damage(s.entity_id, {amount = BITE_DAMAGE, source = creature.entity_id, pos = s.global_position, type = &"bite", dir = _dir})
			Entities.event(creature.entity_id, &"snap", [])


func hit(info: Dictionary) -> float:
	var dealt := float(info.amount)
	alert = minf(alert + dealt / 500.0, 1.0)
	_recent += dealt
	if _recent > FLINCH and st != S.FLEE:
		_recent = 0.0
		_go(S.FLEE)
	return dealt


# ------------------------------------------------------------------ body (everyone)
func pose(delta: float) -> void:
	_life += delta
	if not creature.is_multiplayer_authority():
		_t += delta
	var b := creature.global_basis.orthonormalized()
	_was_p = _now_p.duplicate()
	var head := creature.global_position
	if head.distance_to(_now_p[0]) > 500.0: # arrived from nowhere
		for i in JOINTS: _now_p[i] = head + b.z * STEP * i
		_was_p = _now_p.duplicate()
	_now_p[0] = head
	_now_u[0] = b.y
	for i in range(1, JOINTS):
		var away := _now_p[i] - _now_p[i - 1]
		away = away.normalized() if away.length() > 0.01 else b.z
		if i == 1:
			away = away.lerp(b.z, 0.6).normalized() # a stiff neck keeps the skull attached to something
		_now_p[i] = _now_p[i - 1] + away * STEP
		_now_u[i] = _now_u[i].lerp(_now_u[i - 1], 1.0 - exp(-5.0 * delta)).normalized()
	_ease(delta)
	var inv := creature.global_transform.affine_inverse()
	_joints[0].position = Vector3(0, 0, -34)
	_joints[1].position = Vector3(0, 0, -6)
	for j in range(2, _joints.size()):
		_joints[j].position = inv * _now_p[mini(1 + (j - 2) * 2, JOINTS - 1)]


func _ease(delta: float) -> void:
	var v := creature.velocity().length()
	_swim += delta * lerpf(0.8, 3.4, clampf(v / 200.0, 0.0, 1.0))
	var jaw := 0.10; var glow := 0.10; var eyes := 0.0; var throat := 0.0; var lure := 1.0
	match st:
		S.STALK: jaw = 0.12; glow = 0.75; eyes = 0.8; lure = 0.05
		S.TELL:
			# Everything goes dark first. That is the warning.
			var k := clampf((_t - 0.65) / (TELL_TIME - 0.65), 0.0, 1.0)
			jaw = k; glow = k * k * 2.6; eyes = 1.6 if _t > 0.45 else 0.0; throat = k * k * 1.4; lure = 0.0
		S.CHARGE: jaw = 1.0; glow = 2.4; eyes = 2.0; throat = 1.6; lure = 0.0
		S.PASS: jaw = 0.2; glow = 0.9; eyes = 1.0; lure = 0.0
		S.FLEE: jaw = 0.35; glow = 0.4; eyes = 0.4; lure = 0.0
	if creature.state == Ship.State.DEAD:
		jaw = 0.7; glow = 0.0; eyes = 0.0; throat = 0.0; lure = 0.0
	var fast := 1.0 - exp(-9.0 * delta)
	_jaw = lerpf(_jaw, jaw, fast * 0.8); _glow = lerpf(_glow, glow, fast)
	_eyes = lerpf(_eyes, eyes, fast); _throat = lerpf(_throat, throat, fast); _lure = lerpf(_lure, lure, fast * 0.6)
	_hurt = maxf(_hurt - delta * 0.35, 0.0)


func _process(_delta: float) -> void:
	if _mesh == null or DisplayServer.get_name() == "headless":
		return
	var f := Engine.get_physics_interpolation_fraction()
	var head := _was_p[0].lerp(_now_p[0], f)
	var ps: Array[Vector4] = []; var qs: Array[Vector4] = []
	var v := creature.velocity().length()
	var pts: Array[Vector3] = []
	for i in JOINTS:
		var amp := pow(float(i) / JOINTS, 1.4) * lerpf(9.0, 21.0, clampf(v / 160.0, 0.0, 1.0))
		pts.append(_was_p[i].lerp(_now_p[i], f) - head + _now_u[i] * sin(_swim * 1.6 - i * 0.42) * amp)
	for i in JOINTS:
		var back := (pts[mini(i + 1, JOINTS - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if i == 0:
			back = creature.get_global_transform_interpolated().basis.z.normalized()
		var x := _now_u[i].cross(back).normalized()
		var q := Basis(x, back.cross(x).normalized(), back).get_rotation_quaternion()
		ps.append(Vector4(pts[i].x, pts[i].y, pts[i].z, 0))
		qs.append(Vector4(q.x, q.y, q.z, q.w))
	_mesh.global_transform = Transform3D(Basis.IDENTITY, head)
	_mat.set_shader_parameter(&"spine_p", ps)
	_mat.set_shader_parameter(&"spine_q", qs)
	_mat.set_shader_parameter(&"flap_time", _swim * 1.1)
	_mat.set_shader_parameter(&"jaw", _jaw)
	_mat.set_shader_parameter(&"glow", _glow)
	_mat.set_shader_parameter(&"eyes", _eyes)
	_mat.set_shader_parameter(&"throat", _throat)
	_mat.set_shader_parameter(&"lure", _lure)
	_mat.set_shader_parameter(&"hurt", _hurt)
	var q0 := Quaternion(qs[0].x, qs[0].y, qs[0].z, qs[0].w)
	var bob := q0 * (LURE_AT + Vector3(0, _jaw * 28.0, 0))
	_flare.position = bob
	_light.position = bob
	_light.light_energy = 6.0 * _lure
	var fm: ShaderMaterial = _flare.material_override
	fm.set_shader_parameter(&"power", 1.7 * _lure * (0.85 + 0.15 * sin(_life * 1.3)))
	var rig := SkyRig.current
	if rig:
		# A shape this size shows through murk that hides everything else.
		var m := rig.murk_amount()
		_mat.set_shader_parameter(&"see", 300.0 / maxf(m, 0.05) if m > 0.05 else 0.0)
		_mat.set_shader_parameter(&"murk_col", rig.env.fog_light_color)
		fm.set_shader_parameter(&"extinction", 0.0052 * m)
	if _voice:
		_voice.volume_db = linear_to_db(maxf(_lure * 0.6, 0.0001))


func on_event(event_name: StringName, args: Array) -> void:
	var pos := creature.global_position
	if event_name == &"snap":
		_jaw = 0.0
		CloudFx.shake(pos, 1.0, 400.0)
		Sfx.play_at(&"car_crash", pos, 6.0, 0.5)
		return
	st = args[0]
	_t = 0.0
	if not creature.is_in_group(&"contacts"):
		creature.add_to_group(&"contacts")
	match st:
		S.TELL:
			Sfx.play_at(&"leviathan_call", pos, 10.0, 1.0)
			CloudFx.shake(pos, 0.55, 900.0)
			if Game.vehicle() and DangerClouds.cloud_at(Game.vehicle().global_position) == &"pale_maw":
				Radio.say(&"isolde", "That light is not the relic. That light is NOT the relic!", &"worried", 3, &"maw_tell", 300.0)
		S.CHARGE:
			Sfx.play_at(&"leviathan_call", pos, 14.0, 0.72)
			CloudFx.shake(pos, 0.9, 700.0)
		S.STALK:
			Sfx.play_at(&"leviathan_call", pos, 0.0, 0.55)
		S.FLEE:
			_hurt = 1.0
			Sfx.play_at(&"leviathan_call", pos, 8.0, 1.35)


func die() -> void:
	_hurt = 1.0
	Sfx.play_at(&"leviathan_call", creature.global_position, 12.0, 0.45)
	# Lights out, and the whole length of it slides down into the Deep.
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		for i in JOINTS:
			_was_p[i] = _now_p[i]
			_now_p[i] += Vector3.DOWN * k * (0.35 + 0.65 * float(i) / JOINTS)
		_ease(0.016), 0.0, 1.6, linger)


func net_write() -> Variant: return [st, snappedf(_t, 0.05)]
func net_read(s: Variant) -> void:
	if s[0] != st:
		st = s[0]
		_t = s[1]
