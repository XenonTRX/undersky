class_name MeshBuf
extends RefCounted
## Grows one indexed surface. Pure data, so islands can be assembled on worker threads.

var v := PackedVector3Array()
var n := PackedVector3Array()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var c := PackedColorArray()
var idx := PackedInt32Array()


func vert(p: Vector3, nn: Vector3, col: Color = Color.WHITE, t: Vector2 = Vector2.ZERO, t2: Vector2 = Vector2.ZERO) -> int:
	v.append(p); n.append(nn); c.append(col); uv.append(t); uv2.append(t2)
	return v.size() - 1


## Godot's front faces wind clockwise; a,b,c,d run clockwise seen from the front.
func quad(a: int, b: int, cc: int, d: int) -> void:
	idx.append(a); idx.append(b); idx.append(cc); idx.append(a); idx.append(cc); idx.append(d)


## Flat face from corners listed clockwise as seen from outside.
func face(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, col: Color = Color.WHITE, t2: Vector2 = Vector2.ZERO) -> void:
	var nn := (cc - a).cross(b - a).normalized() if (cc - a).cross(b - a).length_squared() > 1e-8 else (d - a).cross(cc - a).normalized()
	var w := a.distance_to(b); var h := b.distance_to(cc)
	var i := vert(a, nn, col, Vector2(0, h), t2)
	vert(b, nn, col, Vector2(w, h), t2); vert(cc, nn, col, Vector2(w, 0), t2); vert(d, nn, col, Vector2(0, 0), t2)
	quad(i, i + 1, i + 2, i + 3)


## Box with its base centred on t.origin: size x,z around it, y upward.
func box(t: Transform3D, size: Vector3, col: Color = Color.WHITE, t2: Vector2 = Vector2.ZERO, bottom: bool = false) -> void:
	var x := t.basis.x * size.x * 0.5; var y := t.basis.y * size.y; var z := t.basis.z * size.z * 0.5; var o := t.origin
	var a := o - x + z; var b := o + x + z; var cc := o + x - z; var d := o - x - z
	face(a + y, b + y, b, a, col, t2); face(b + y, cc + y, cc, b, col, t2)
	face(cc + y, d + y, d, cc, col, t2); face(d + y, a + y, a, d, col, t2)
	face(d + y, cc + y, b + y, a + y, col, t2)
	if bottom: face(a, b, cc, d, col, t2)


## Upright prism or cone frustum with `sides` sides.
func tube(o: Vector3, r0: float, r1: float, h: float, sides: int, col: Color = Color.WHITE, cap: bool = true, smooth: bool = true, t2: Vector2 = Vector2.ZERO) -> void:
	var base := v.size(); var slope := (r0 - r1) / maxf(h, 0.01)
	if smooth:
		for i in sides + 1:
			var d := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides)); var nn := (d + Vector3.UP * slope).normalized()
			vert(o + d * r0, nn, col, Vector2(float(i) / sides * TAU * r0, 0), t2); vert(o + d * r1 + Vector3.UP * h, nn, col, Vector2(float(i) / sides * TAU * r0, h), t2)
		for i in sides:
			var q := base + i * 2
			quad(q + 3, q + 1, q, q + 2)
	else:
		for i in sides:
			var d := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides)); var e := Vector3(cos(TAU * (i + 1) / sides), 0, sin(TAU * (i + 1) / sides))
			face(o + e * r1 + Vector3.UP * h, o + d * r1 + Vector3.UP * h, o + d * r0, o + e * r0, col, t2)
	if cap and r1 > 0.05:
		var ci := vert(o + Vector3.UP * h, Vector3.UP, col, Vector2.ZERO, t2)
		for i in sides + 1:
			vert(o + Vector3(cos(TAU * i / sides) * r1, h, sin(TAU * i / sides) * r1), Vector3.UP, col, Vector2.ZERO, t2)
		for i in sides:
			idx.append(ci); idx.append(ci + 1 + i); idx.append(ci + 2 + i)


## Square beam between two points.
func beam(a: Vector3, b: Vector3, w: float, h: float, col: Color = Color.WHITE, t2: Vector2 = Vector2.ZERO) -> void:
	var f := (b - a); var l := f.length()
	if l < 0.01: return
	f /= l
	var r := f.cross(Vector3.UP).normalized() if absf(f.y) < 0.98 else Vector3.RIGHT
	box(Transform3D(Basis(r, f, r.cross(f)), a), Vector3(w, l, h), col, t2, true)


## The drivable part again, shifted sideways and 3 cm down. A wheel ray that lands exactly on the edge between two
## triangles slips through both; with this underneath, it finds road instead of the terrain half a metre below.
func underlay(shift: Vector3, wanted: Callable) -> PackedVector3Array:
	var f := PackedVector3Array(); f.resize(idx.size()); var k := 0
	for i in range(0, idx.size(), 3):
		if not wanted.call(c[idx[i]]): continue
		f[k] = v[idx[i]] + shift; f[k + 1] = v[idx[i + 1]] + shift; f[k + 2] = v[idx[i + 2]] + shift; k += 3
	f.resize(k)
	return f


func faces() -> PackedVector3Array:
	var f := PackedVector3Array(); f.resize(idx.size())
	for i in idx.size(): f[i] = v[idx[i]]
	return f


func add_to(m: ArrayMesh, mat: Material) -> ArrayMesh:
	if idx.is_empty(): return m
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(m.get_surface_count() - 1, mat)
	return m


func mesh(mat: Material) -> ArrayMesh: return add_to(ArrayMesh.new(), mat)
func tris() -> int: return idx.size() / 3
