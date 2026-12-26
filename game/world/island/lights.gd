class_name IslandLights
extends Node3D
## A dozen real lights that hop to the street lamps nearest the camera, so cars and walls are lit as they pass
## under them, plus the island's sweeping searchlights. Everything else that glows is painted by shaders.

const COUNT := 10
const CELL := 70.0
const NEAR := 46.0
const FAR := 88.0

var _grid := {}
var _pos: PackedVector3Array
var _col: PackedColorArray
var _lights: Array[OmniLight3D] = []
var _held := PackedInt32Array()
var _spin: Array = []
var _t := 0.0
var _radius := 1000.0


func setup(b: IslandBuilder, mats: Dictionary) -> void:
	_pos = b.city.lamps; _col = b.city.lamp_cols; _radius = float(b.def.radius)
	for i in _pos.size():
		var c := Vector2i(floori(_pos[i].x / CELL), floori(_pos[i].z / CELL))
		if not _grid.has(c): _grid[c] = PackedInt32Array()
		_grid[c].append(i)
	for i in COUNT:
		var l := OmniLight3D.new()
		l.omni_range = 26.0; l.omni_attenuation = 1.3; l.light_specular = 0.8; l.visible = false
		l.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(l); _lights.append(l); _held.append(-1)
	for bm: Array in b.city.beams:
		var mi := MeshInstance3D.new()
		mi.mesh = IslandKit.shapes[&"beam"]
		var m := (mats.beam as ShaderMaterial).duplicate() as ShaderMaterial
		m.shader = preload("res://assets/shaders/island_searchlight.gdshader"); m.set_shader_parameter(&"tint", bm[1])
		mi.material_override = m; mi.transform = bm[0]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(mi)
		_spin.append([mi, deg_to_rad(bm[2])])


func _process(delta: float) -> void:
	for s: Array in _spin: (s[0] as Node3D).rotate_y(s[1] * delta)
	_t -= delta
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var p := cam.global_position - global_position
	var here := Vector2(p.x, p.z).length() < _radius + 100.0 and absf(p.y) < 420.0
	if _t <= 0.0:
		_t = 0.12
		if here: _assign(p)
		else:
			for i in COUNT: _held[i] = -1; _lights[i].visible = false
	if not here: return
	for i in COUNT:
		if _held[i] >= 0:
			_lights[i].light_energy = 5.0 * (1.0 - smoothstep(NEAR, FAR, _lights[i].position.distance_to(p)))


func _assign(p: Vector3) -> void:
	var found: Array = []
	var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	for x in range(c.x - 1, c.x + 2):
		for z in range(c.y - 1, c.y + 2):
			for i: int in _grid.get(Vector2i(x, z), PackedInt32Array()):
				var d := _pos[i].distance_to(p)
				if d < FAR: found.append([d, i])
	found.sort()
	var want := {}
	for k in mini(found.size(), COUNT): want[found[k][1]] = true
	for i in COUNT:
		if _held[i] >= 0 and not want.has(_held[i]): _held[i] = -1; _lights[i].visible = false
		elif _held[i] >= 0: want.erase(_held[i])
	for id: int in want:
		var i := _held.find(-1)
		if i < 0: break
		_held[i] = id
		_lights[i].position = _pos[id]; _lights[i].light_color = _col[id]; _lights[i].light_energy = 0.0; _lights[i].visible = true
