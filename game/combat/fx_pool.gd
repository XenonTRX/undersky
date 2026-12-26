class_name FxPool
extends MultiMeshInstance3D
## A fixed block of shader-animated instances: one draw call however many are alive. Use it either as a ring
## (put: the oldest is overwritten, dead ones hide themselves by age) or as slots (take/write/release).
## The four vectors are raw data for the shader, not a transform.

var capacity := 0
var _cursor := 0
var _high := 0                      ## instances ever written since the last reset; the rest are not drawn
var _free := PackedInt32Array()
var _mm: MultiMesh
var _rid: RID

const GONE := Color(-1e6, 0.0, 0.0, 0.0) ## a birth time long past: the shader discards it


static func make(mesh: Mesh, shader: String, count: int, priority: int, params: Dictionary = {}) -> FxPool:
	var p := FxPool.new()
	p.capacity = count
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/%s.gdshader" % shader)
	m.render_priority = priority
	for k: StringName in params:
		m.set_shader_parameter(k, params[k])
	p.material_override = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3.ONE * -50000.0, Vector3.ONE * 100000.0)
	p.multimesh = mm
	p._mm = mm
	p._rid = mm.get_rid()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	p.name = shader
	return p


func write(i: int, origin: Vector3, a: Vector3, b: Vector3, c: Vector3, color: Color, custom: Color) -> void:
	RenderingServer.multimesh_instance_set_transform(_rid, i, Transform3D(a, b, c, origin))
	RenderingServer.multimesh_instance_set_color(_rid, i, color)
	RenderingServer.multimesh_instance_set_custom_data(_rid, i, custom)


func put(origin: Vector3, a: Vector3, b: Vector3, c: Vector3, color: Color, custom: Color) -> int:
	var i := _cursor
	_cursor += 1
	if _cursor >= capacity:
		_cursor = 0
	if i >= _high:
		_high = i + 1
		_mm.visible_instance_count = _high
	write(i, origin, a, b, c, color, custom)
	return i


## Slot use: -1 when full, which callers treat as "invisible", never as an error.
func take() -> int:
	var n := _free.size()
	if n > 0:
		var i := _free[n - 1]
		_free.resize(n - 1)
		return i
	if _high >= capacity:
		return -1
	_high += 1
	_mm.visible_instance_count = _high
	_mm.set_instance_custom_data(_high - 1, GONE)
	return _high - 1


func release(i: int) -> void:
	if i >= 0:
		RenderingServer.multimesh_instance_set_custom_data(_rid, i, GONE)
		RenderingServer.multimesh_instance_set_transform(_rid, i, Transform3D(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO))
		_free.append(i)


func in_use() -> int: return _high - _free.size()


func reset() -> void:
	_cursor = 0
	_high = 0
	_free.clear()
	_mm.visible_instance_count = 0
