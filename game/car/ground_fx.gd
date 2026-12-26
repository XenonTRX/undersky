class_name GroundFx
extends Node3D
## Tyre marks, smoke and sparks for every car, each in one draw call. Cars push into it; nobody owns particles.
## Skid marks are a ring buffer of stretched quads in a MultiMesh: adding a piece writes one instance, fading is in the shader.

const SKIDS := 3000
const SKID_LIFE := 28.0
static var _it: GroundFx
var _mm: MultiMesh
var _next := 0
var _skid_mat: ShaderMaterial
var _smoke: GPUParticles3D
var _sparks: GPUParticles3D
var _clock := 0.0


static func of(car: Node3D) -> GroundFx:
	if _it == null or not is_instance_valid(_it) or not _it.is_inside_tree():
		_it = GroundFx.new()
		_it.name = "GroundFx"
		car.get_parent().add_child(_it)
	return _it


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	var q := PlaneMesh.new(); q.size = Vector2.ONE
	_mm.mesh = q
	_mm.instance_count = SKIDS
	var off := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3.DOWN * 9000.0)
	for i in SKIDS:
		_mm.set_instance_transform(i, off)
		_mm.set_instance_custom_data(i, Color(-1000.0, 0, 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.custom_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_skid_mat = ShaderMaterial.new(); _skid_mat.shader = preload("res://game/car/skid.gdshader")
	_skid_mat.set_shader_parameter(&"life", SKID_LIFE)
	mi.material_override = _skid_mat
	add_child(mi)
	_smoke = _emitter(1400, 1.5, "res://game/car/smoke.gdshader", 0.0)
	_sparks = _emitter(500, 0.55, "res://game/car/sparks.gdshader", 1.0)


func _emitter(amount: int, life: float, draw: String, spark: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount; p.lifetime = life
	p.local_coords = false; p.fixed_fps = 60
	p.emitting = false
	p.visibility_aabb = AABB(Vector3.ONE * -20000.0, Vector3.ONE * 40000.0)
	var pm := ShaderMaterial.new(); pm.shader = preload("res://game/car/puff_process.gdshader")
	pm.set_shader_parameter(&"spark", spark)
	p.process_material = pm
	var quad := QuadMesh.new()
	var m := ShaderMaterial.new(); m.shader = load(draw)
	quad.material = m
	p.draw_pass_1 = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func _process(delta: float) -> void:
	_clock += delta
	_skid_mat.set_shader_parameter(&"clock", _clock)


## One piece of tyre mark from a to b on a surface with normal n. strength 0..1.
func skid(a: Vector3, b: Vector3, n: Vector3, width: float, strength: float) -> void:
	var along := b - a
	var l := along.length()
	if l < 0.02 or l > 4.0:
		return
	along /= l
	var side := along.cross(n).normalized()
	_mm.set_instance_transform(_next, Transform3D(Basis(side * width, side.cross(along).normalized(), -along * (l + 0.012)), (a + b) * 0.5 + n * 0.028))
	_mm.set_instance_custom_data(_next, Color(_clock, strength, 0, 0))
	_next = (_next + 1) % SKIDS


## tint.a is the density. size in metres at birth; it grows about five times.
func smoke(at: Vector3, vel: Vector3, tint: Color, size: float = 0.45) -> void:
	_smoke.emit_particle(Transform3D(Basis.IDENTITY, at), vel, tint, Color(randf(), 0.0, size, 1.0),
		GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY | GPUParticles3D.EMIT_FLAG_COLOR | GPUParticles3D.EMIT_FLAG_CUSTOM)


func sparks(at: Vector3, dir: Vector3, count: int, power: float = 1.0, tint := Color(1.0, 0.62, 0.25)) -> void:
	for i in count:
		var v := (dir + Vector3(randf() - 0.5, randf() * 0.7, randf() - 0.5) * 0.9) * power * (3.0 + randf() * 9.0)
		_sparks.emit_particle(Transform3D(Basis.IDENTITY, at), v, tint, Color(randf(), 0.0, 0.03 + randf() * 0.03, 1.0),
			GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_VELOCITY | GPUParticles3D.EMIT_FLAG_COLOR | GPUParticles3D.EMIT_FLAG_CUSTOM)
