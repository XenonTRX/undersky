class_name FxMeshes
## Meshes for the effect pools. Most hold no positions at all, only UVs: the shader builds the quad.
## UV.x runs 0..1 along, UV.y -1..1 across; UV2 is (part, index).


static func _quads(count: int, segments: int, parts: Callable) -> ArrayMesh:
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var idx := PackedInt32Array()
	for q in count:
		var tag: Vector2 = parts.call(q)
		var base := v.size()
		for s in segments + 1:
			for side: float in [-1.0, 1.0]:
				v.append(Vector3(float(s) / segments - 0.5, side * 0.5, 0.0))
				uv.append(Vector2(float(s) / segments, side))
				uv2.append(tag)
		for s in segments:
			var a := base + s * 2
			idx.append_array(PackedInt32Array([a, a + 1, a + 2, a + 1, a + 3, a + 2]))
	return _mesh(v, uv, uv2, idx)


static func _mesh(v: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, idx: PackedInt32Array, n: PackedVector3Array = PackedVector3Array()) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	if not n.is_empty(): a[Mesh.ARRAY_NORMAL] = n
	if not uv.is_empty(): a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	if not idx.is_empty(): a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func shot() -> ArrayMesh: return _quads(2, 1, func(q: int) -> Vector2: return Vector2(q, 0))
static func sprite() -> ArrayMesh: return _quads(1, 1, func(_q: int) -> Vector2: return Vector2.ZERO)
static func swarm(n: int) -> ArrayMesh: return _quads(n, 1, func(q: int) -> Vector2: return Vector2(0, q))
static func strip(segments: int) -> ArrayMesh: return _quads(1, segments, func(_q: int) -> Vector2: return Vector2.ZERO)
static func lightning() -> ArrayMesh: return _quads(4, 28, func(q: int) -> Vector2: return Vector2(q, 0))


## Flat-shaded triangles; band is what the body and debris shaders colour by.
class Solid:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv2 := PackedVector2Array()

	func tri(a: Vector3, b: Vector3, c: Vector3, band_a: float, band_b: float = -1.0, band_c: float = -1.0) -> void:
		var normal := (c - a).cross(b - a).normalized()
		v.append_array(PackedVector3Array([a, b, c]))
		n.append_array(PackedVector3Array([normal, normal, normal]))
		uv2.append(Vector2(band_a, 0)); uv2.append(Vector2(band_a if band_b < 0.0 else band_b, 0)); uv2.append(Vector2(band_a if band_c < 0.0 else band_c, 0))

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, band: float) -> void:
		tri(a, b, c, band); tri(a, c, d, band)

	func box(centre: Vector3, half: Vector3, band: float, warp: Callable = Callable()) -> void:
		var p: Array[Vector3] = []
		for i in 8:
			var c := Vector3(1.0 if i & 1 else -1.0, 1.0 if i & 2 else -1.0, 1.0 if i & 4 else -1.0) * half + centre
			p.append(warp.call(c) if warp.is_valid() else c)
		quad(p[0], p[1], p[3], p[2], band); quad(p[5], p[4], p[6], p[7], band)
		quad(p[4], p[0], p[2], p[6], band); quad(p[1], p[5], p[7], p[3], band)
		quad(p[2], p[3], p[7], p[6], band); quad(p[4], p[5], p[1], p[0], band)

	func done() -> ArrayMesh: return FxMeshes._mesh(v, PackedVector2Array(), uv2, PackedInt32Array(), n)


## Unit missile, nose at -Z, about 1 long: tapered nose, accent collar, four fins.
static func missile() -> ArrayMesh:
	var s := Solid.new()
	var rings := [[-0.5, 0.0], [-0.42, 0.045], [-0.3, 0.075], [-0.12, 0.08], [-0.05, 0.08], [0.36, 0.08], [0.44, 0.06], [0.5, 0.045]]
	var bands := [0.5, 0.0, 0.0, 0.95, 0.0, 0.5, 0.0]
	for r in rings.size() - 1:
		for k in 8:
			var a := TAU * k / 8.0; var b := TAU * (k + 1) / 8.0
			var z0: float = rings[r][0]; var z1: float = rings[r + 1][0]; var r0: float = rings[r][1]; var r1: float = rings[r + 1][1]
			s.quad(Vector3(cos(a) * r0, sin(a) * r0, z0), Vector3(cos(a) * r1, sin(a) * r1, z1), Vector3(cos(b) * r1, sin(b) * r1, z1), Vector3(cos(b) * r0, sin(b) * r0, z0), bands[r])
	for k in 4:
		var d := Vector3(cos(TAU * k / 4.0 + PI / 4.0), sin(TAU * k / 4.0 + PI / 4.0), 0)
		var t := Vector3(-d.y, d.x, 0) * 0.012
		var p := [d * 0.07 + Vector3(0, 0, 0.16), d * 0.24 + Vector3(0, 0, 0.36), d * 0.24 + Vector3(0, 0, 0.5), d * 0.07 + Vector3(0, 0, 0.44)]
		s.quad(p[0] + t, p[1] + t, p[2] + t, p[3] + t, 0.5); s.quad(p[3] - t, p[2] - t, p[1] - t, p[0] - t, 0.5)
	return s.done()


## Stormseed: a burr of crystal spikes with light leaking out between them.
static func seed_burr() -> ArrayMesh:
	var s := Solid.new()
	var ico := IcosphereData.vertices()
	var faces := IcosphereData.FACES
	for f in faces.size() / 3:
		var a := ico[faces[f * 3]] * 0.42; var b := ico[faces[f * 3 + 1]] * 0.42; var c := ico[faces[f * 3 + 2]] * 0.42
		var tip := (a + b + c).normalized() * (1.0 if f % 3 == 0 else (0.72 if f % 3 == 1 else 0.58))
		var q := tip + Vector3(sin(f * 1.7), cos(f * 2.3), sin(f * 3.1)) * 0.07
		s.tri(a, b, q, 1.0, 1.0, 0.0); s.tri(b, c, q, 1.0, 1.0, 0.0); s.tri(c, a, q, 1.0, 1.0, 0.0)
	return s.done()


## Wreckage pieces, roughly 1 across: torn plate, girder, jagged lump.
static func debris(kind: int) -> ArrayMesh:
	var s := Solid.new()
	match kind:
		0:
			var warp := func(p: Vector3) -> Vector3: return p + Vector3(p.z * 0.35, sin(p.x * 3.0) * 0.14 + p.z * p.x * 0.3, p.x * 0.22)
			s.box(Vector3(-0.25, 0, 0), Vector3(0.25, 0.035, 0.34), 0.0, warp)
			s.box(Vector3(0.18, 0, 0.06), Vector3(0.18, 0.035, 0.22), 0.0, warp)
			s.box(Vector3(-0.1, -0.06, 0.0), Vector3(0.3, 0.03, 0.05), 1.0, warp)
			s.box(Vector3(-0.2, -0.06, 0.2), Vector3(0.05, 0.03, 0.2), 1.0, warp)
		1:
			var bend := func(p: Vector3) -> Vector3: return p + Vector3(0, p.x * p.x * 0.5, 0)
			for o: Vector3 in [Vector3(-0.3, 0, 0), Vector3(0.0, 0, 0), Vector3(0.3, 0, 0)]:
				s.box(o + Vector3(0, 0.07, 0.07), Vector3(0.15, 0.022, 0.022), 1.0, bend)
				s.box(o + Vector3(0, -0.07, -0.07), Vector3(0.15, 0.022, 0.022), 1.0, bend)
				s.box(o, Vector3(0.02, 0.09, 0.09), 1.0, bend)
			s.box(Vector3(0.1, 0.1, 0.0), Vector3(0.22, 0.014, 0.13), 0.0, bend)
		2:
			var crush := func(p: Vector3) -> Vector3: return p * (1.0 + 0.4 * sin(p.x * 9.0 + p.y * 5.0)) + Vector3(p.y * 0.3, 0, p.x * 0.2)
			s.box(Vector3.ZERO, Vector3(0.24, 0.15, 0.3), 0.0, crush)
			s.box(Vector3(0.1, 0.14, -0.1), Vector3(0.14, 0.1, 0.12), 1.0, crush)
			s.box(Vector3(-0.12, -0.12, 0.2), Vector3(0.1, 0.1, 0.2), 1.0, crush)
	return s.done()


class IcosphereData:
	const FACES: Array[int] = [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]

	static func vertices() -> PackedVector3Array:
		var t := (1.0 + sqrt(5.0)) / 2.0
		var out := PackedVector3Array()
		for p: Vector3 in [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
				Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]:
			out.append(p.normalized())
		return out
