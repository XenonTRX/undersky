class_name CloudShapes
## Silhouettes of the danger clouds, mirrored line for line from assets/shaders/sky/cloud_shapes.gdshaderinc.
## q is relative to the cloud's heart, in units of its radius. Negative is inside.

const MAW_AXIS := Vector3(-0.3799, 0.0, -0.9250)
const INDEX := {&"weeping_choir": 0, &"rust_veil": 1, &"pale_maw": 2, &"blackglass": 3}


static func sdf(id: StringName, q: Vector3) -> float:
	match id:
		&"weeping_choir":
			var d := _ell(q - Vector3(0.0, 0.42, 0.0), Vector3(1.0, 0.17, 1.0))
			d = _smin(d, _ell(q - Vector3(0.0, 0.05, 0.0), Vector3(0.60, 0.46, 0.60)), 0.22)
			return _smin(d, _ell(q - Vector3(0.05, -0.48, 0.0), Vector3(0.46, 0.50, 0.46)), 0.12)
		&"rust_veil":
			var yz := _rot(Vector2(q.y, q.z), 0.24)
			q = Vector3(q.x, yz.x, yz.y)
			var d := _ell(q, Vector3(1.02, 0.20, 1.02))
			d = _smin(d, _ell(q - Vector3(0.06, 0.10, 0.0), Vector3(0.48, 0.36, 0.48)), 0.20)
			return _smin(d, _ell(q - Vector3(-0.42, -0.16, 0.30), Vector3(0.34, 0.26, 0.34)), 0.15)
		&"pale_maw":
			var z := q.dot(MAW_AXIS)
			var r := (q - MAW_AXIS * z).length()
			var d := _ell(Vector3(r, 0.0, z + 0.16), Vector3(0.84, 1.0, 0.60))
			d = _smin(d, Vector2(r - 0.62, z - 0.32).length() - 0.25, 0.16)
			var throat := Vector2(r, maxf(0.30 - z, 0.0)).length() - 0.36 # open at the front, ends just behind the heart
			return -_smin(-d, throat, 0.10)
		_:
			var xy := _rot(Vector2(q.x, q.y), 0.16)
			var d := _oct(Vector3(xy.x, xy.y, q.z), Vector3(0.52, 1.02, 0.46))
			var b := q - Vector3(0.34, -0.10, 0.16)
			xy = _rot(Vector2(b.x, b.y), 0.72)
			d = minf(d, _oct(Vector3(xy.x, xy.y, b.z), Vector3(0.30, 0.84, 0.30)))
			var c := q - Vector3(-0.34, -0.06, -0.20)
			xy = _rot(Vector2(c.x, c.y), -0.62)
			var yz := _rot(Vector2(xy.y, c.z), 0.40)
			d = minf(d, _oct(Vector3(xy.x, yz.x, yz.y), Vector3(0.30, 0.80, 0.30)))
			return _smin(d, _ell(q - Vector3(0.0, -0.16, 0.0), Vector3(0.80, 0.24, 0.74)), 0.12)


## The Maw's open mouth: no cloud there, but the air is thick and dark. 0..1.
static func throat(q: Vector3) -> float:
	var z := q.dot(MAW_AXIS)
	var r := (q - MAW_AXIS * z).length()
	return smoothstep(0.44, 0.24, r) * smoothstep(-0.25, 0.0, z) * smoothstep(0.75, 0.30, z)


static func _ell(q: Vector3, r: Vector3) -> float:
	var k0 := (q / r).length()
	var k1 := (q / (r * r)).length()
	return k0 * (k0 - 1.0) / maxf(k1, 0.0001)


static func _smin(a: float, b: float, k: float) -> float:
	var h := maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25


static func _rot(v: Vector2, a: float) -> Vector2: return Vector2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a))
static func _oct(q: Vector3, r: Vector3) -> float: return (q.abs().dot(Vector3.ONE / r) - 1.0) * minf(r.x, minf(r.y, r.z)) * 0.75
