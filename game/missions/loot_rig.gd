class_name LootRig
extends Node3D
## The take, strapped to the roof where everybody can see it. One to four pieces, swaying with the car.
## style: bag | mail | bars | cores | case | keystone

var style: StringName = &"bag"
var _n := 0
var _car: Car
var _bits: Array[Node3D] = []
var _lean := Vector2.ZERO
var _v := Vector3.ZERO
var _glow: OmniLight3D
static var _roofs := {}             ## car id -> metres


func _ready() -> void:
	_car = get_parent() as Car
	var key := StringName(_car.build.get("id", &""))
	if not _roofs.has(key): _roofs[key] = _roof(_car)
	position = Vector3(0, _roofs[key] - 0.03, 0.25)


## Height of the panel over the seats. Spoilers, aerials and scoops all make the bounding box lie.
static func _roof(c: Car) -> float:
	var top := 0.0
	var inv := c.global_transform.affine_inverse()
	for mi in ModelLib.meshes(c.model):
		if mi.mesh == null or not mi.is_visible_in_tree(): continue
		var t := inv * mi.global_transform
		for s in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var p := t * v
				if absf(p.x) < 0.4 and p.z > -0.2 and p.z < 0.7: top = maxf(top, p.y)
	return top if top > 0.6 else 1.35


func fill(n: int) -> void:
	if style in [&"case", &"keystone"]: n = 1
	if n == _n: return
	while _n < n:
		var b := _piece(_n)
		add_child(b)
		_bits.append(b)
		b.scale = Vector3.ONE * 0.01
		create_tween().tween_property(b, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_n += 1
	while _n > n:
		_bits.pop_back().queue_free()
		_n -= 1


func _process(delta: float) -> void:
	var v := _car.velocity()
	var push := (v - _v) / maxf(delta, 0.001) * _car.global_basis
	_v = v
	_lean = _lean.lerp(Vector2(clampf(push.x * 0.012, -0.22, 0.22), clampf(push.z * 0.012, -0.22, 0.22)), 1.0 - exp(-7.0 * delta))
	rotation = Vector3(-_lean.y * 0.5, 0, _lean.x * 0.5)
	if style == &"keystone" and not _bits.is_empty():
		_bits[0].position.y = 0.68 + 0.05 * sin(Time.get_ticks_msec() * 0.003)
		_bits[0].rotate_y(delta * 0.5)
		if _glow: _glow.light_energy = 0.9 + sin(Time.get_ticks_msec() * 0.005) * 0.25


func _piece(k: int) -> Node3D:
	var root := Node3D.new()
	var spot: Vector3 = [Vector3(0.0, 0.2, -0.32), Vector3(0.05, 0.2, 0.16), Vector3(-0.04, 0.19, 0.64), Vector3(0.02, 0.5, -0.06)][k]
	root.position = spot
	root.rotation.y = [0.06, -0.12, 0.1, 0.35][k]
	match style:
		&"cores":
			_add(root, _tube(0.17, 0.62), _solid(Color("1c2433"), 0.35), Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
			_add(root, _tube(0.185, 0.22), _light(Color("4fe3ff"), 5.0), Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
		&"bars":
			for j in 3:
				_add(root, _box(Vector3(0.24, 0.13, 0.62)), _solid(Color("f0b429"), 0.22, 1.0, 0.25), Vector3(0.27 * (j - 1) if j < 2 else -0.13, -0.12 + (0.14 if j == 2 else 0.0), 0), Vector3.ZERO)
		&"case":
			_add(root, _box(Vector3(0.95, 0.34, 0.62)), _solid(Color("2a2f3d"), 0.4, 0.6), Vector3(0.28, -0.02, 0.2), Vector3.ZERO)
			_add(root, _box(Vector3(0.97, 0.05, 0.64)), _light(Color("bfe6ff"), 3.0), Vector3(0.28, 0.02, 0.2), Vector3.ZERO)
		&"keystone":
			root.position = Vector3(0, 0.68, 0.1); root.rotation = Vector3.ZERO
			var m := _light(Color("1fb4e8"), 0.38)
			m.albedo_color = Color("2f8fb8"); m.metallic = 0.35; m.roughness = 0.12; m.rim_enabled = true; m.rim = 0.7
			_add(root, _crystal(0.52, 1.25), m, Vector3.ZERO, Vector3(0.12, 0, 0.1))
			_add(root, _crystal(0.22, 0.7), _light(Color("ff4fc8"), 0.5), Vector3(0.42, -0.22, 0.1), Vector3(0.3, 0, -0.5))
			_glow = OmniLight3D.new()
			_glow.light_color = Color("8ff3ff"); _glow.omni_range = 14.0; _glow.position.y = -0.2
			root.add_child(_glow)
		_:
			var canvas := Color("d9d2c3") if style == &"mail" else [Color("5b3a63"), Color("3b4a66"), Color("6b4630"), Color("3f5a49")][k] as Color
			var c := CapsuleMesh.new()
			c.radius = 0.21; c.height = 0.92; c.radial_segments = 12; c.rings = 4
			_add(root, c, _solid(canvas, 0.85), Vector3.ZERO, Vector3(0, 0, PI * 0.5))
			for x: float in [-0.22, 0.22]:
				_add(root, _tube(0.22, 0.05), _solid(Color("17131c"), 0.6), Vector3(x, 0, 0), Vector3(0, 0, PI * 0.5))
			_add(root, _box(Vector3(0.2, 0.07, 0.02)), _light(UiKit.GOLD, 2.5), Vector3(0, 0.05, 0.21), Vector3.ZERO)
	return root


static func _add(root: Node3D, mesh: Mesh, mat: Material, at: Vector3, turn: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh; mi.material_override = mat; mi.position = at; mi.rotation = turn
	root.add_child(mi)


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new(); b.size = size
	return b


static func _tube(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = h; c.radial_segments = 12; c.rings = 0
	return c


## Six-sided shard, pointed at both ends, flat shaded.
static func _crystal(r: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in 6:
		var a := TAU * i / 6.0; var b := TAU * (i + 1) / 6.0
		var p := Vector3(cos(a) * r, 0, sin(a) * r); var q := Vector3(cos(b) * r, 0, sin(b) * r)
		var up := Vector3.UP * h * 0.22; var tip := Vector3.UP * h * 0.6
		for v: Vector3 in [p + up, tip, q + up, p - up, p + up, q + up, p - up, q + up, q - up, p - up, q - up, -tip]: st.add_vertex(v)
	st.generate_normals()
	return st.commit()


static func _solid(c: Color, rough: float, metal: float = 0.0, glow: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.roughness = rough; m.metallic = metal
	if glow > 0.0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = glow
	return m


static func _light(c: Color, energy: float) -> StandardMaterial3D:
	var m := _solid(c.darkened(0.5), 0.2)
	m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = energy
	return m
