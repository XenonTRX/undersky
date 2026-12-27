extends CreatureBody
## A small swarm that lives, moves and is hit as one entity. Members follow closed curves around a shared
## centre, so only the centre and who is still alive ever need sending.

const KINDS := {
	&"chorister": {mesh = "chorister", count = 8, scale = 1.7, roam = 34.0, tight = 13.0, fast = 62.0, bite = 7.0, rate = 0.55,
		hide = Color(0.13, 0.09, 0.26), belly = Color(0.42, 0.34, 0.62), glow = Color(0.62, 0.48, 1.0), eye = Color(0.9, 0.85, 1.0), notice = 420.0},
	&"splinter": {mesh = "splinter", count = 6, scale = 1.5, roam = 40.0, tight = 10.0, fast = 132.0, bite = 13.0, rate = 0.9,
		hide = Color(0.02, 0.01, 0.03), belly = Color(0.10, 0.02, 0.06), glow = Color(1.0, 0.16, 0.40), eye = Color(1.0, 0.25, 0.45), notice = 340.0},
	&"scrapmoth": {mesh = "scrapmoth", count = 7, scale = 1.35, roam = 26.0, tight = 11.0, fast = 55.0, bite = 6.0, rate = 0.7,
		hide = Color(0.34, 0.15, 0.09), belly = Color(0.45, 0.24, 0.14), glow = Color(1.0, 0.48, 0.14), eye = Color(1.0, 0.55, 0.2), notice = 360.0},
}

var alive := 0              ## bitmask of members
var frenzy := 0.0           ## 0 grazing .. 1 attacking
var k: Dictionary
var _hp: Array[float] = []
var _members: Array[Node3D] = []
var _shapes: Array[CollisionShape3D] = []
var _t := 0.0
var _phase: Array[Vector3] = []
var _home := Vector3.ZERO
var _tick := 0.0
var _anger := 0.0
var _mat: ShaderMaterial


func _ready() -> void:
	k = KINDS[creature.species]
	linger = 1.5
	_home = creature.global_position
	var rng := RandomNumberGenerator.new()
	rng.seed = int(creature.spawn_data.get("seed", 1))
	_t = rng.randf() * 50.0
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/sky/beast.gdshader")
	_mat.set_shader_parameter(&"noise_tex", load(SkyMeshes.NOISE))
	for p: Array in [[&"hide_col", k.hide], [&"belly_col", k.belly], [&"glow_col", k.glow], [&"eye_col", k.eye], [&"scale_uv", 7.0], [&"flap_amp", 0.45]]:
		_mat.set_shader_parameter(p[0], p[1])
	var mesh := SkyMeshes.find("swarm", k.mesh)
	var hp: float = float(creature.stats.hull) / int(k.count)
	for i in int(k.count):
		alive |= 1 << i
		_hp.append(hp)
		_phase.append(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.top_level = true
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
		add_child(mi)
		var fl := SkyMeshes.flare_node(k.glow, 7.0, 0.55)
		(fl.material_override as ShaderMaterial).set_shader_parameter(&"extinction", 0.006)
		mi.add_child(fl)
		_members.append(mi)
		_shapes.append(sphere(3.4 * float(k.scale)))
	pose(0.0)
	for m in _members:
		m.reset_physics_interpolation()


## Where member i is relative to the centre. Same on every peer up to a little clock drift, which is fine.
func _offset(i: int, t: float) -> Vector3:
	var p := _phase[i]
	var r := lerpf(k.roam, k.tight, frenzy) * (0.7 + 0.5 * absf(sin(p.x * 3.0)))
	var w: float = k.rate * lerpf(1.0, 2.1, frenzy)
	return Vector3(sin(t * w + p.x) + 0.35 * sin(t * w * 2.3 + p.z), 0.6 * sin(t * w * 0.8 + p.y), cos(t * w * 0.9 + p.z) + 0.35 * cos(t * w * 1.9 + p.x)) * r


func think(delta: float) -> void:
	var at := creature.global_position
	_anger = maxf(_anger - delta * 0.12, 0.0)
	var c: Dictionary = Db.CLOUDS.get(creature.cloud, {pos = _home, radius = 600.0})
	# They listen, like everything in here: a slow ship slips by at less than half the distance a burning one is heard from.
	var near := prey(at, float(k.notice) * 1.5 * (1.0 + _anger)).filter(func(p: Array) -> bool:
		return p[1] < float(k.notice) * (0.3 + CloudHazards.noise_of(p[0])) * (1.0 + _anger))
	var want := Vector3.ZERO
	var top := 26.0
	if near.is_empty() or at.distance_to(c.pos) > float(c.radius) * 0.95:
		# Graze: wander round a point that itself drifts about the cloud.
		frenzy = move_toward(frenzy, 0.0, delta * 0.3)
		_tick -= delta
		if _tick <= 0.0 or at.distance_to(_home) < 30.0:
			_tick = randf_range(9.0, 18.0)
			_home = c.pos + Vector3(randfn(0, 1), randfn(0, 0.5), randfn(0, 1)).limit_length(1.0) * float(c.radius) * 0.55
		want = at.direction_to(_home)
	else:
		var s: Ship = near[0][0]
		var d: float = near[0][1]
		# Passes, not a constant smother: dive through, swing wide, come again.
		var pass_beat := sin(_t * 0.75 + _phase[0].x)
		frenzy = move_toward(frenzy, 1.0 if pass_beat > -0.2 else 0.25, delta * 0.9)
		var aim := s.global_position + s.velocity() * clampf(d / 130.0, 0.0, 1.2)
		if pass_beat <= -0.2:
			aim += s.global_basis.x * 110.0 * signf(sin(_t * 0.37)) + Vector3.UP * 45.0
		want = at.direction_to(aim)
		top = k.fast
		_bite(s, delta)
	creature.motion = creature.motion.lerp(want * top, 1.0 - exp(-1.6 * delta))
	creature.global_position = at + creature.motion * delta


var _bite_t := 0.0
func _bite(s: Ship, delta: float) -> void:
	_bite_t -= delta
	if _bite_t > 0.0:
		return
	for i in _members.size():
		if alive & (1 << i) and _members[i].global_position.distance_to(s.global_position) < 11.0 + float(s.stats.length) * 0.35:
			_bite_t = 0.45
			Entities.damage(s.entity_id, {amount = k.bite, source = creature.entity_id, pos = _members[i].global_position, type = &"bite", dir = creature.motion.normalized()})
			return


func pose(delta: float) -> void:
	_t += delta
	if Engine.get_physics_frames() % 30 == 0: yield_to_ships()
	_mat.set_shader_parameter(&"flap_time", _t * lerpf(4.0, 9.0, frenzy))
	_mat.set_shader_parameter(&"glow", lerpf(0.7, 2.2, frenzy))
	var centre := creature.global_position
	var v := creature.velocity()
	for i in _members.size():
		var on := alive & (1 << i) != 0
		_shapes[i].disabled = not on
		_members[i].visible = on
		if not on:
			continue
		var o := _offset(i, _t)
		var heading := (_offset(i, _t + 0.12) - o) / 0.12 + v
		var up := (Vector3.UP + heading.cross(Vector3.UP).normalized() * clampf(sin(_t + _phase[i].y), -0.6, 0.6)).normalized()
		var b := Basis.looking_at(heading, up) if heading.length() > 0.5 and absf(heading.normalized().dot(up)) < 0.98 else _members[i].global_basis.orthonormalized()
		_members[i].global_transform = Transform3D(b.scaled(Vector3.ONE * float(k.scale)), centre + o)
		_shapes[i].position = creature.global_basis.inverse() * o


func hit(info: Dictionary) -> float:
	_anger = 1.0
	var pos: Vector3 = info.get("pos", creature.global_position)
	var best := -1
	var best_d := INF
	for i in _members.size():
		if alive & (1 << i):
			var d := _members[i].global_position.distance_to(pos)
			if d < best_d:
				best_d = d
				best = i
	if best < 0:
		return float(creature.stats.hull)
	var dealt := minf(float(info.amount), _hp[best])
	_hp[best] -= dealt
	if _hp[best] <= 0.01:
		alive &= ~(1 << best)
		Entities.event(creature.entity_id, &"pop", [best])
	return dealt if alive != 0 else float(creature.stats.hull)


func on_event(event_name: StringName, args: Array) -> void:
	if event_name == &"pop":
		alive &= ~(1 << int(args[0]))
		CloudFx.burst(_members[args[0]].global_position, k.glow, 11.0)
		Sfx.play_at(&"creature_hit", _members[args[0]].global_position, 0.0, randf_range(0.9, 1.3))


func net_write() -> Variant: return [alive, snappedf(frenzy, 0.1)]
func net_read(s: Variant) -> void:
	alive = s[0]
	frenzy = s[1]
