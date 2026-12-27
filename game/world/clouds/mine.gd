extends CreatureBody
## Rust Veil drift mine. Wakes to the noise of a ship, from further off the louder it is, leans towards it, blinks faster, goes off close by.
## Shooting it sets it off, which is the point.

const WAKE := 320.0        ## m, for a ship on full burn; a creeping one gets to within a third of that
const FUSE := 24.0
const BLAST := 58.0
const DAMAGE := 180.0
const TOP := 28.0

var alarm := 0.0            ## 0 asleep .. 1 about to blow
var _mat: ShaderMaterial
var _flare: MeshInstance3D
var _spin := Vector3.UP
var _t := 0.0
var _armed_at := -1.0
var _last_d := INF


func _ready() -> void:
	sphere(4.6)
	linger = 0.6
	var mi := MeshInstance3D.new()
	mi.mesh = SkyMeshes.find("mine", "mine")
	_mat = SkyMeshes.rock_material()
	_mat.set_shader_parameter(&"instanced", 0.0)
	_mat.set_shader_parameter(&"vein_power", 0.0)
	_mat.set_shader_parameter(&"rock_col", Color(0.42, 0.20, 0.12))
	_mat.set_shader_parameter(&"dark_col", Color(0.14, 0.07, 0.06))
	_mat.set_shader_parameter(&"glow_a", Color(1.0, 0.30, 0.10))
	_mat.set_shader_parameter(&"pulse", 0.0)
	mi.material_override = _mat
	mi.scale = Vector3.ONE * 1.15
	add_child(mi)
	_flare = SkyMeshes.flare_node(Color(1.0, 0.32, 0.12), 16.0, 1.0)
	add_child(_flare)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(creature.spawn_data.get("seed", 0))
	_spin = Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
	_t = rng.randf() * 10.0


func think(delta: float) -> void:
	var near := prey(creature.global_position, WAKE).filter(func(p: Array) -> bool: return p[1] < WAKE * (0.3 + CloudHazards.noise_of(p[0])))
	var want := Vector3(sin(_t * 0.21), cos(_t * 0.17) * 0.5, sin(_t * 0.13 + 1.0)) * 2.0
	if near.is_empty():
		alarm = move_toward(alarm, 0.0, delta * 0.4)
	else:
		var s: Ship = near[0][0]
		var d: float = near[0][1]
		alarm = move_toward(alarm, clampf(1.15 - d / WAKE, 0.15, 1.0), delta * 1.5)
		want = creature.global_position.direction_to(s.global_position + s.velocity() * clampf(d / 110.0, 0.3, 2.5)) * TOP * alarm
		if d < FUSE and _armed_at < 0.0:
			_armed_at = _t + 0.35
		if _armed_at > 0.0 and d > _last_d + 0.05: # going past: now or never
			_armed_at = _t
		_last_d = d
	creature.motion = creature.motion.lerp(want, 1.0 - exp(-1.1 * delta))
	creature.global_position += creature.motion * delta
	if _armed_at > 0.0 and _t >= _armed_at:
		Entities.damage(creature.entity_id, {amount = 9999.0, source = 0, pos = creature.global_position, type = &"fuse"})


func pose(delta: float) -> void:
	_t += delta
	if Engine.get_physics_frames() % 30 == 0: yield_to_ships()
	rotate_object_local(_spin, delta * (0.25 + alarm * 1.5))
	var rate := lerpf(0.7, 9.0, alarm * alarm)
	var on := pow(0.5 + 0.5 * sin(_t * TAU * rate), 4.0)
	_mat.set_shader_parameter(&"glow_power", 0.4 + on * (2.5 + alarm * 6.0))
	var fm: ShaderMaterial = _flare.material_override
	fm.set_shader_parameter(&"power", 0.15 + on * (0.8 + alarm * 2.2))
	fm.set_shader_parameter(&"extinction", 0.006)


func die() -> void:
	visible = false
	if creature.is_multiplayer_authority():
		Combat.explode(creature.global_position, BLAST, DAMAGE, creature.entity_id, &"mine")
	CloudFx.burst(creature.global_position, Color(1.0, 0.45, 0.15), 34.0)
	Sfx.play_at(&"explosion", creature.global_position, 2.0, randf_range(0.8, 1.0))


func net_write() -> Variant: return snappedf(alarm, 0.05)
func net_read(s: Variant) -> void: alarm = s
