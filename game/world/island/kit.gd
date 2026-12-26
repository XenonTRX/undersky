class_name IslandKit
extends RefCounted
## Pieces shared by all islands: unit shapes for procedural buildings, small props, and the Blender city models
## when they exist. prepare() runs once on the main thread; afterwards everything here is read-only.

const PATH := "res://assets/models/city/%s.glb"
const NAMES := ["tower_a", "tower_b", "tower_c", "midrise_a", "midrise_b", "midrise_c", "lowrise_a", "lowrise_b", "shop_a", "shop_b",
	"warehouse_a", "warehouse_b", "factory_a", "silo", "crane", "gantry", "billboard_a", "billboard_b", "neon_sign_a", "neon_sign_b", "neon_sign_c",
	"street_lamp", "traffic_light", "barrier", "cone", "crate", "container", "bench", "tree_a", "tree_b", "rock_a", "rock_b", "guard_rail",
	"tunnel_arch", "bridge_pylon", "garage_building", "police_station", "vault_building", "terminal_kiosk", "pad_deck", "fortress_wall",
	"fortress_tower", "radar_dish", "stilt_house", "scrap_pile"]

static var shapes := {}    ## name -> ArrayMesh, 1 x 1 x 1, base at y = 0
static var pieces := {}    ## name -> {mesh, size: Vector3, offset: Vector3, model: bool, tris}
static var noise: Texture2D
static var ready := false


static func prepare() -> void:
	if ready: return
	ready = true
	var fn := FastNoiseLite.new(); fn.seed = 4; fn.frequency = 0.022; fn.fractal_octaves = 4
	var a := fn.get_seamless_image(256, 256); fn.seed = 91
	var b := fn.get_seamless_image(256, 256); fn.seed = 17; fn.frequency = 0.05
	var c := fn.get_seamless_image(256, 256)
	var pa := a.get_data(); var pb := b.get_data(); var pc := c.get_data()
	var rgb := PackedByteArray(); rgb.resize(pa.size() * 3)
	for i in pa.size(): rgb[i * 3] = pa[i]; rgb[i * 3 + 1] = pb[i]; rgb[i * 3 + 2] = pc[i]
	var img := Image.create_from_data(256, 256, false, Image.FORMAT_RGB8, rgb)
	img.generate_mipmaps()
	noise = ImageTexture.create_from_image(img)
	_shapes()
	for n: String in NAMES:
		if ResourceLoader.exists(PATH % n): _load_model(StringName(n))
	_fallbacks()


static func has_model(n: StringName) -> bool: return pieces.has(n) and pieces[n].model
static func size(n: StringName) -> Vector3: return pieces[n].size if pieces.has(n) else Vector3.ONE


static func _shapes() -> void:
	var one := Color.WHITE
	var m := MeshBuf.new(); m.box(Transform3D.IDENTITY, Vector3.ONE, one)
	for i in m.uv.size(): m.uv[i] = Vector2.ZERO
	shapes[&"box"] = m.mesh(null)
	m = MeshBuf.new(); m.tube(Vector3.ZERO, 0.5, 0.5, 1.0, 20, one)
	for i in m.uv.size(): m.uv[i] = Vector2.ONE
	shapes[&"round"] = m.mesh(null)
	m = MeshBuf.new(); m.tube(Vector3.ZERO, 0.5, 0.33, 1.0, 20, one)
	for i in m.uv.size(): m.uv[i] = Vector2.ONE
	shapes[&"cone"] = m.mesh(null)
	# chamfered square: keeps the box's window mapping on its long sides
	m = MeshBuf.new(); var p := []; var k := 0.33
	for q: Array in [[0.5, -k], [0.5, k], [k, 0.5], [-k, 0.5], [-0.5, k], [-0.5, -k], [-k, -0.5], [k, -0.5]]: p.append(Vector3(q[0], 0, q[1]))
	var up := Vector3.UP; var ci := m.vert(up, up)
	for i in 8:
		var a: Vector3 = p[i]; var b: Vector3 = p[(i + 1) % 8]
		m.face(b + up, a + up, a, b)
		var t := m.vert(a + up, up); m.vert(b + up, up)
		m.idx.append(ci); m.idx.append(t); m.idx.append(t + 1)
	for i in m.uv.size(): m.uv[i] = Vector2.ZERO
	shapes[&"cut"] = m.mesh(null)
	# gable roof prism, ridge along x
	m = MeshBuf.new()
	var l := Vector3(-0.5, 0, 0); var r := Vector3(0.5, 0, 0); var f := Vector3(0, 0, -0.5); var bk := Vector3(0, 0, 0.5)
	m.face(r + up, l + up, l + f, r + f); m.face(l + up, r + up, r + bk, l + bk)
	for e: Array in [[r, 1.0], [l, -1.0]]:
		var n := Vector3(e[1], 0, 0); var i := m.vert(e[0] + up, n); m.vert(e[0] + f, n); m.vert(e[0] + bk, n)
		if e[1] > 0.0: m.idx.append_array([i, i + 1, i + 2])
		else: m.idx.append_array([i, i + 2, i + 1])
	for i in m.uv.size(): m.uv[i] = Vector2.ZERO
	shapes[&"gable"] = m.mesh(null)
	var quad := QuadMesh.new(); quad.size = Vector2.ONE
	shapes[&"point"] = quad
	m = MeshBuf.new() # light cone, apex down
	for i in 17:
		var d := Vector3(cos(TAU * i / 16), 0, sin(TAU * i / 16))
		m.vert(d * 0.06, d, one, Vector2(i / 16.0, 0)); m.vert(d * 0.5 + up, d, one, Vector2(i / 16.0, 1))
	for i in 16: m.quad(i * 2 + 1, i * 2 + 3, i * 2 + 2, i * 2)
	shapes[&"beam"] = m.mesh(null)


# ------------------------------------------------------------------ Blender models
static func _load_model(n: StringName) -> void:
	var root: Node3D = (load(PATH % n) as PackedScene).instantiate()
	var tools := {}; var mats := {}; var order := []
	for mi in ModelLib.meshes(root):
		var t := mi.transform; var p := mi.get_parent()
		while p and p != root and p is Node3D: t = (p as Node3D).transform * t; p = p.get_parent()
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			var key := mat.resource_name if mat else ""
			if not tools.has(key): tools[key] = SurfaceTool.new(); tools[key].begin(Mesh.PRIMITIVE_TRIANGLES); mats[key] = mat; order.append(key)
			(tools[key] as SurfaceTool).append_from(mi.mesh, s, t)
	root.free()
	if order.is_empty(): return
	var out := ArrayMesh.new(); var tris := 0
	for key: String in order:
		var st: SurfaceTool = tools[key]
		st.set_material(_material(key, mats[key]))
		out = st.commit(out)
		tris += out.surface_get_array_index_len(out.get_surface_count() - 1) / 3
	var bb := out.get_aabb()
	pieces[n] = {mesh = out, size = bb.size, offset = bb.position + bb.size * 0.5 * Vector3(1, 0, 1), model = true, tris = tris}


static func _material(mat_name: String, original: Material) -> Material:
	var base := mat_name.get_slice(".", 0)
	if base in ["Neon", "Glow", "Windows"]:
		var m := ShaderMaterial.new()
		m.shader = preload("res://assets/shaders/island_model_light.gdshader")
		m.set_shader_parameter(&"windows", base == "Windows")
		return m
	if base in ["Paint", "Paint2"] and original is BaseMaterial3D:
		var p: BaseMaterial3D = original.duplicate()
		p.vertex_color_use_as_albedo = true # instance colour
		p.albedo_color = Color.WHITE
		return p
	return original


# ------------------------------------------------------------------ stand-ins
static func _add(n: StringName, m: MeshBuf) -> void:
	if pieces.has(n): return
	var mesh := m.mesh(null); var bb := mesh.get_aabb()
	pieces[n] = {mesh = mesh, size = bb.size, offset = bb.position + bb.size * 0.5 * Vector3(1, 0, 1), model = false, tris = m.tris()}


static func _at(x: float, y: float, z: float, yaw: float = 0.0, pitch: float = 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0)), Vector3(x, y, z))


static func _fallbacks() -> void:
	var dark := Color(0.09, 0.09, 0.11); var steel := Color(0.3, 0.31, 0.35); var conc := Color(0.24, 0.24, 0.27)
	var lamp := Color(1.0, 0.8, 0.55, 0.0); var white := Color(1, 1, 1)
	var m := MeshBuf.new() # arm reaches toward -Z, over the road
	m.tube(Vector3.ZERO, 0.13, 0.08, 7.8, 6, dark, false); m.box(_at(0, 0, 0), Vector3(0.45, 0.6, 0.45), dark)
	m.beam(Vector3(0, 7.7, 0.1), Vector3(0, 8.25, -2.3), 0.12, 0.12, dark); m.box(_at(0, 8.12, -2.5), Vector3(0.4, 0.14, 1.1), dark); m.box(_at(0, 8.04, -2.5), Vector3(0.3, 0.09, 0.95), lamp, Vector2.ZERO, true)
	_add(&"street_lamp", m)
	m = MeshBuf.new()
	m.tube(Vector3.ZERO, 0.14, 0.1, 6.4, 6, dark, false); m.beam(Vector3(0, 6.2, 0), Vector3(0, 6.4, -4.4), 0.14, 0.14, dark)
	for z: float in [-4.3, -2.2]:
		m.box(_at(0, 5.5, z), Vector3(0.36, 1.15, 0.42), dark)
		for i in 3:
			for sx: float in [-0.19, 0.19]: m.box(_at(sx, 5.58 + i * 0.36, z), Vector3(0.05, 0.25, 0.26), [Color(0.1, 1, 0.45, 0.15), Color(1, 0.7, 0.1, 0.8), Color(1, 0.1, 0.1, 0.55)][i])
	_add(&"traffic_light", m)
	m = MeshBuf.new()
	for i in 6: m.box(_at(-1.25 + i * 0.5, 0.0, 0), Vector3(0.5, 0.95, 0.5 - 0.0), Color(0.85, 0.85, 0.85) if i % 2 else Color(0.75, 0.16, 0.1))
	m.box(_at(0, 0, 0), Vector3(3.0, 0.28, 0.8), conc)
	_add(&"barrier", m)
	m = MeshBuf.new(); m.box(_at(0, 0, 0), Vector3(0.44, 0.05, 0.44), dark); m.tube(Vector3(0, 0.05, 0), 0.17, 0.1, 0.32, 8, Color(1, 0.35, 0.06)); m.tube(Vector3(0, 0.37, 0), 0.1, 0.04, 0.32, 8, Color(0.95, 0.95, 0.95))
	_add(&"cone", m)
	m = MeshBuf.new(); m.box(_at(0, 0, 0), Vector3(1.2, 1.1, 1.2), Color(0.34, 0.23, 0.13))
	for x: float in [-0.56, 0.56]:
		for z: float in [-0.56, 0.56]: m.box(_at(x, 0, z), Vector3(0.16, 1.16, 0.16), Color(0.22, 0.15, 0.09))
	_add(&"crate", m)
	m = MeshBuf.new(); m.box(_at(0, 0.12, 0), Vector3(2.44, 2.5, 6.1), white)
	for i in 9:
		for x: float in [-1.24, 1.24]: m.box(_at(x, 0.25, -2.6 + i * 0.65), Vector3(0.07, 2.2, 0.28), Color(0.8, 0.8, 0.8))
	for x: float in [-1.15, 1.15]:
		for z: float in [-2.95, 2.95]: m.box(_at(x, 0, z), Vector3(0.22, 2.68, 0.22), Color(0.6, 0.6, 0.6))
	_add(&"container", m)
	m = MeshBuf.new(); m.box(_at(0, 0.42, 0), Vector3(2.0, 0.08, 0.5), Color(0.3, 0.2, 0.12)); m.box(_at(0, 0.5, 0.24), Vector3(2.0, 0.45, 0.07), Color(0.3, 0.2, 0.12)); m.box(_at(-0.8, 0, 0), Vector3(0.1, 0.42, 0.45), dark); m.box(_at(0.8, 0, 0), Vector3(0.1, 0.42, 0.45), dark)
	_add(&"bench", m)
	m = MeshBuf.new(); m.tube(Vector3.ZERO, 0.26, 0.14, 2.2, 6, Color(0.2, 0.15, 0.13), false)
	for q: Array in [[1.6, 2.3, 1.1, 2.9], [3.5, 1.8, 0.7, 2.6], [5.4, 1.25, 0.02, 3.0]]: m.tube(Vector3(0, q[0], 0), q[1], q[2], q[3], 7, white, true, false)
	_add(&"tree_a", m)
	m = MeshBuf.new(); m.tube(Vector3.ZERO, 0.24, 0.15, 3.0, 6, Color(0.24, 0.18, 0.17), false)
	for q: Array in [[0, 2.6, 0, 2.3], [1.3, 3.4, 0.5, 1.6], [-1.1, 3.1, -0.8, 1.7], [0.2, 4.1, 0.3, 1.8]]:
		m.tube(Vector3(q[0], q[1], q[2]), q[3] * 0.72, q[3], q[3] * 0.55, 7, Color(0.8, 0.8, 0.8), false, false); m.tube(Vector3(q[0], q[1] + q[3] * 0.55, q[2]), q[3], q[3] * 0.45, q[3] * 0.75, 7, white, true, false)
	_add(&"tree_b", m)
	for k in 2:
		m = MeshBuf.new()
		if k == 0: m.tube(Vector3(0, -0.6, 0), 1.7, 1.9, 1.3, 6, white, false, false); m.tube(Vector3(0, 0.7, 0), 1.9, 0.9, 1.1, 6, white, true, false)
		else: m.tube(Vector3(0, -0.6, 0), 1.5, 1.2, 2.6, 5, white, false, false); m.tube(Vector3(0, 2.0, 0), 1.2, 0.3, 2.2, 5, white, true, false)
		_add([&"rock_a", &"rock_b"][k], m)
	# ship-to-shore crane, boom toward -Z
	m = MeshBuf.new(); var y := Color(0.85, 0.42, 0.1)
	for x: float in [-9.0, 9.0]:
		for z: float in [-8.0, 8.0]: m.box(_at(x, 0, z), Vector3(1.6, 34, 1.6), y)
		m.beam(Vector3(x, 14, -8), Vector3(x, 14, 8), 1.2, 1.2, y); m.beam(Vector3(x, 1.5, -8), Vector3(x, 1.5, 8), 1.8, 2.0, dark); m.beam(Vector3(x, 14, -8), Vector3(x, 33, 8), 0.8, 0.8, y)
		m.beam(Vector3(x * 0.35, 35, 20), Vector3(x * 0.35, 35, -44), 1.3, 1.8, y); m.beam(Vector3(x * 0.35, 52, 0), Vector3(x * 0.35, 36, -40), 0.35, 0.35, dark); m.beam(Vector3(x * 0.35, 52, 0), Vector3(x * 0.35, 36, 18), 0.35, 0.35, dark)
		m.beam(Vector3(x * 0.35, 34, 6), Vector3(x * 0.35, 52, 0), 1.0, 1.0, y); m.beam(Vector3(x * 0.35, 34, -6), Vector3(x * 0.35, 52, 0), 1.0, 1.0, y)
		m.box(_at(x * 0.35, 33.8, -43.5), Vector3(0.9, 0.9, 0.9), Color(1, 0.15, 0.1, 0.1))
	m.beam(Vector3(-9, 33, -8), Vector3(9, 33, -8), 1.4, 1.6, y); m.beam(Vector3(-9, 33, 8), Vector3(9, 33, 8), 1.4, 1.6, y); m.box(_at(0, 36, 14), Vector3(9, 5, 9), Color(0.7, 0.7, 0.72)); m.box(_at(0, 31.5, -20), Vector3(3, 2.6, 3), Color(0.8, 0.9, 1.0, 0.75))
	_add(&"crane", m)
	m = MeshBuf.new(); m.tube(Vector3(0, 3.0, 0), 4.2, 4.2, 19.0, 18, Color(0.62, 0.62, 0.66)); m.tube(Vector3(0, 22, 0), 4.2, 0.6, 2.6, 18, Color(0.5, 0.5, 0.55)); m.tube(Vector3(0, 0, 0), 1.6, 4.2, 3.0, 18, Color(0.4, 0.4, 0.44), false)
	for i in 6: var d := Vector3(cos(TAU * i / 6), 0, sin(TAU * i / 6)) * 4.0; m.box(Transform3D(Basis.IDENTITY, d), Vector3(0.5, 6, 0.5), dark)
	for h: float in [8.0, 14.0, 20.0]: m.tube(Vector3(0, h, 0), 4.35, 4.35, 0.4, 18, dark, false)
	m.tube(Vector3(0, 21.2, 0), 4.3, 4.3, 0.3, 18, Color(1.0, 0.6, 0.2, 0.55), false)
	_add(&"silo", m)
	m = MeshBuf.new(); m.box(_at(0, 0, 0), Vector3(1.5, 0.25, 1.1), dark); m.box(_at(0, 0.25, 0.1), Vector3(1.1, 2.2, 0.6), Color(0.16, 0.17, 0.2)); m.box(_at(0, 1.1, -0.24, 0, -0.2), Vector3(0.86, 0.75, 0.08), Color(0.3, 0.95, 1.0, 0.25)); m.box(_at(0, 2.45, 0.1), Vector3(1.3, 0.14, 0.8), Color(0.3, 0.95, 1.0, 0.1)); m.tube(Vector3(0.4, 2.5, 0.2), 0.03, 0.02, 1.6, 5, steel)
	_add(&"terminal_kiosk", m)
	m = MeshBuf.new(); m.tube(Vector3.ZERO, 3.4, 2.0, 7.0, 8, conc, true, false); m.box(_at(0, 7, 0), Vector3(2.6, 3.4, 3.0), steel); m.beam(Vector3(0, 9.5, 0), Vector3(0, 12.4, -3.0), 1.2, 1.2, steel)
	for i in 14:
		for q: Array in [[0.0, 0.0, 4.6, -1.3], [4.6, -1.3, 8.0, -4.0]]:
			var a := TAU * i / 14; var b := TAU * (i + 1) / 14; var o := Vector3(0, 12.6, -3.2); var bs := Basis(Vector3.RIGHT, 0.5)
			var pt := func(an: float, rr: float, zz: float) -> Vector3: return o + bs * Vector3(cos(an) * rr, sin(an) * rr, zz)
			m.face(pt.call(a, q[2], q[3]), pt.call(b, q[2], q[3]), pt.call(b, q[0] + 0.01, q[1]), pt.call(a, q[0] + 0.01, q[1]), Color(0.72, 0.74, 0.8)); m.face(pt.call(b, q[2], q[3]), pt.call(a, q[2], q[3]), pt.call(a, q[0] + 0.01, q[1]), pt.call(b, q[0] + 0.01, q[1]), Color(0.72, 0.74, 0.8))
	m.beam(Vector3(0, 12.6, -3.2), Vector3(0, 15.4, -8.6), 0.3, 0.3, dark); m.box(_at(0, 15.2, -8.8), Vector3(0.9, 0.9, 0.9), Color(1, 0.2, 0.15, 0.2))
	_add(&"radar_dish", m)
	m = MeshBuf.new(); var rg := RandomNumberGenerator.new(); rg.seed = 5
	for i in 34:
		var a := rg.randf() * TAU; var rr := sqrt(rg.randf()) * 4.4; var hh := (4.4 - rr) * 0.62
		var c: Color = [Color(0.34, 0.2, 0.12), Color(0.22, 0.23, 0.26), Color(0.4, 0.28, 0.12), Color(0.18, 0.26, 0.28), Color(0.45, 0.4, 0.36)][rg.randi() % 5]
		m.box(Transform3D(Basis.from_euler(Vector3(rg.randf_range(-0.6, 0.6), rg.randf() * TAU, rg.randf_range(-0.5, 0.5))), Vector3(cos(a) * rr, hh * rg.randf() - 0.4, sin(a) * rr)), Vector3(rg.randf_range(0.5, 2.8), rg.randf_range(0.3, 1.5), rg.randf_range(0.4, 2.2)), c)
	_add(&"scrap_pile", m)
	m = MeshBuf.new(); var wood := Color(0.27, 0.2, 0.17)
	for x: float in [-3.0, 3.0]:
		for z: float in [-3.0, 3.0]: m.beam(Vector3(x * 1.15, -4, z * 1.15), Vector3(x, 3.4, z), 0.35, 0.35, wood)
	m.box(_at(0, 3.2, 0), Vector3(8.4, 0.35, 8.4), wood); m.box(_at(0, 3.5, 0.4), Vector3(6.2, 3.1, 6.0), Color(0.36, 0.3, 0.28)); m.box(_at(0, 6.6, 0.4, 0, 0.12), Vector3(7.6, 0.3, 7.6), Color(0.3, 0.18, 0.13))
	for x: float in [-1.7, 1.5]: m.box(_at(x, 4.4, -2.65), Vector3(1.3, 1.2, 0.12), Color(1.0, 0.7, 0.36, 0.35))
	m.box(_at(3.15, 4.4, 0.6), Vector3(0.12, 1.1, 1.6), Color(1.0, 0.7, 0.36, 0.45)); m.beam(Vector3(-4, 4.4, -4.1), Vector3(4, 4.4, -4.1), 0.1, 0.1, wood); m.tube(Vector3(2.0, 6.6, 2.0), 0.3, 0.3, 1.8, 6, dark)
	_add(&"stilt_house", m)
