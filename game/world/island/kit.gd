class_name IslandKit
extends RefCounted
## Pieces shared by all islands: unit shapes for procedural buildings, and the Blender city models baked down to
## one surface each. prepare() runs once on the main thread; afterwards everything here is read-only.

const DIR := "res://assets/models/city/"
const KINDS := {Wall = 0, Wall2 = 1, Trim = 2, Metal = 3, Windows = 4, Glass = 5, Neon = 6, LampGlow = 7, Foliage = 8, Rock = 9} ## see island_model.gdshader

static var shapes := {}    ## name -> ArrayMesh, 1 x 1 x 1, base at y = 0
static var pieces := {}    ## name -> {mesh, size: Vector3, offset: Vector3 (centre of the footprint), tint: Color it was painted in, tris}
static var noise: Texture2D
static var atlases := {}   ## shader parameter -> Texture2D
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
	for f in ResourceLoader.list_directory(DIR):
		if f.ends_with(".glb"): _bake(StringName(f.get_basename()))
	for t: String in ["windows_color", "windows_glow", "shops_color", "shops_glow"]:
		var im := (load(DIR + t + ".png") as Texture2D).get_image()
		if im.is_compressed(): im.decompress()
		im.generate_mipmaps() # imported without them, and lit windows shimmer from the air
		atlases[StringName(t)] = ImageTexture.create_from_image(im)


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
## Folds a model's materials into one surface: colour and material kind go into CUSTOM0.
static func _bake(n: StringName) -> void:
	var root: Node3D = (load(DIR + n + ".glb") as PackedScene).instantiate()
	var v := PackedVector3Array(); var nn := PackedVector3Array(); var uv := PackedVector2Array(); var cu := PackedByteArray(); var ix := PackedInt32Array()
	var tint := Color(0.3, 0.3, 0.33); var tintable := -1
	for mi in ModelLib.meshes(root):
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s); var m := mi.mesh.surface_get_material(s) as BaseMaterial3D
			var kind: int = KINDS[m.resource_name.get_slice(".", 0)]
			if kind == 5 and m.albedo_texture == null: kind = 10
			var own := (m.emission if kind in [6, 7] else m.albedo_color).srgb_to_linear()
			if kind in [0, 8, 9]:
				if kind > tintable: tint = own; tintable = kind
				own = Color.WHITE # these take the instance's colour
			elif kind == 6: own = Color.WHITE
			var vc: PackedColorArray = a[Mesh.ARRAY_COLOR]; var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var base := v.size()
			v.append_array(pv); nn.append_array(a[Mesh.ARRAY_NORMAL]); uv.append_array(a[Mesh.ARRAY_TEX_UV])
			for i in pv.size():
				var c := (own * vc[i]).linear_to_srgb()
				cu.append(roundi(clampf(c.r, 0, 1) * 255.0)); cu.append(roundi(clampf(c.g, 0, 1) * 255.0)); cu.append(roundi(clampf(c.b, 0, 1) * 255.0)); cu.append(kind * 17)
			for i: int in a[Mesh.ARRAY_INDEX]: ix.append(base + i)
	root.free()
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nn; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_CUSTOM0] = cu; arr[Mesh.ARRAY_INDEX] = ix
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var bb := out.get_aabb(); tint.a = 1.0
	pieces[n] = {mesh = out, size = bb.size, offset = bb.position + bb.size * 0.5 * Vector3(1, 0, 1), tint = tint, tris = ix.size() / 3}
