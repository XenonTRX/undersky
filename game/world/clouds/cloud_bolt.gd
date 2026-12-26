class_name CloudBolt
extends Node3D
## One lightning strike. A hanging spark and a hair-thin leader show where it will land; after TELL seconds
## the bolt follows. Being anywhere else by then is enough.

const TELL := 1.35
const REACH := 40.0                 ## metres from the channel that still hurts
const DAMAGE := 105.0
const AFTER := 0.55

var cloud: StringName
var at := Vector3.ZERO
var _path := PackedVector3Array()
var _branches: Array[PackedVector3Array] = []
var _t := 0.0
var _struck := false
var _mesh: MeshInstance3D
var _im := ImmediateMesh.new()
var _mat: StandardMaterial3D
var _spark: MeshInstance3D
var _light: OmniLight3D
var _rng := RandomNumberGenerator.new()


func setup(cloud_id: StringName, pos: Vector3, seed_value: int) -> void:
	cloud = cloud_id
	at = pos
	_rng.seed = seed_value
	var lean := Vector3(_rng.randfn(), 0, _rng.randfn()) * 90.0
	_path = _jag(at + lean + Vector3.UP * _rng.randf_range(230.0, 340.0), at - lean * 0.6 - Vector3.UP * _rng.randf_range(160.0, 260.0), 22, 19.0)
	for i in 5:
		var k := _rng.randi_range(3, 18)
		_branches.append(_jag(_path[k], _path[k] + Vector3(_rng.randfn(), -0.6, _rng.randfn()).normalized() * _rng.randf_range(60.0, 150.0), 8, 9.0))


func _jag(a: Vector3, b: Vector3, n: int, wild: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in n + 1:
		var k := float(i) / n
		out.append(a.lerp(b, k) + Vector3(_rng.randfn(), _rng.randfn() * 0.5, _rng.randfn()) * wild * sin(k * PI))
	return out


## Distance from p to the main channel.
func distance_to_channel(p: Vector3) -> float:
	var best := INF
	for i in _path.size() - 1:
		best = minf(best, p.distance_to(Geometry3D.get_closest_point_to_segment(p, _path[i], _path[i + 1])))
	return best


func _ready() -> void:
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.disable_fog = true
	_mat.vertex_color_use_as_albedo = true
	_mesh = MeshInstance3D.new()
	_mesh.mesh = _im
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	_spark = SkyMeshes.flare_node(Color(0.72, 0.66, 1.0), 20.0, 0.0)
	add_child(_spark)
	_spark.global_position = at
	_light = OmniLight3D.new()
	_light.light_color = Color(0.74, 0.70, 1.0)
	_light.omni_range = 260.0
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	add_child(_light)
	_light.global_position = at
	Sfx.play_at(&"lift_strain", at, -6.0, 1.8)


func _process(delta: float) -> void:
	_t += delta
	var pow_mat: ShaderMaterial = _spark.material_override
	if _t < TELL:
		var k := _t / TELL
		var buzz := 0.6 + 0.4 * sin(_t * 90.0) * sin(_t * 37.0)
		pow_mat.set_shader_parameter(&"power", k * k * 3.0 * buzz)
		pow_mat.set_shader_parameter(&"size", 14.0 + 22.0 * k)
		_light.light_energy = k * k * 5.0 * buzz
		_draw(0.35 + 0.5 * k, Color(0.55, 0.45, 1.0) * (0.10 + 0.55 * k * k) * buzz, false)
		return
	if not _struck:
		_strike()
	var f := clampf((_t - TELL) / AFTER, 0.0, 1.0)
	var flick := (1.0 - f) * (1.0 - f) * (0.55 + 0.45 * absf(sin(_t * 61.0)))
	pow_mat.set_shader_parameter(&"power", 9.0 * flick)
	pow_mat.set_shader_parameter(&"size", 60.0)
	_light.light_energy = 46.0 * flick
	_draw(2.6 * (1.0 - f * 0.6), Color(1.6, 1.45, 2.6) * 3.2 * flick, true)
	if f >= 1.0:
		queue_free()


func _strike() -> void:
	_struck = true
	if DangerClouds.current:
		(DangerClouds.current.clouds[cloud] as DangerCloud).flash_at(at, 2.6, 0.7)
	CloudFx.shake(at, 0.8, 420.0)
	Sfx.play_at(&"thunder", at, 6.0, _rng.randf_range(0.85, 1.1))
	for s: Node3D in Entities.all_of(&"ship"):
		if s.is_multiplayer_authority() and s.state == Ship.State.FLYING:
			var d := distance_to_channel(s.global_position)
			if d < REACH:
				Entities.damage(s.entity_id, {amount = DAMAGE * lerpf(1.0, 0.35, d / REACH), source = 0, pos = s.global_position, type = &"lightning", dir = Vector3.DOWN})


## Camera-facing ribbons along the channel.
func _draw(width: float, color: Color, branches: bool) -> void:
	_im.clear_surfaces()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_ribbon(_path, width, color, cam.global_position)
	if branches:
		for b in _branches:
			_ribbon(b, width * 0.45, color * 0.6, cam.global_position)


func _ribbon(pts: PackedVector3Array, width: float, color: Color, eye: Vector3) -> void:
	for pass_i in 2: # a hot core inside a soft sheath
		var w := width if pass_i == 0 else width * 5.0
		var c := color if pass_i == 0 else color * 0.10
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in pts.size():
			var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var far := eye.distance_to(pts[i])
			var side := d.cross(eye - pts[i]).normalized() * maxf(w, far * 0.0012)
			var fade := exp(-far * 0.0024)
			_im.surface_set_color(Color(c.r * fade, c.g * fade, c.b * fade, 1.0))
			_im.surface_add_vertex(pts[i] + side)
			_im.surface_set_color(Color(c.r * fade, c.g * fade, c.b * fade, 1.0))
			_im.surface_add_vertex(pts[i] - side)
		_im.surface_end()
