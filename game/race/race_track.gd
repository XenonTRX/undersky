class_name RaceTrack
extends RefCounted
## The road a race is run on, measured every STEP metres: centre line, how far a car may stray to either side, the
## racing line through it, and what that line demands of a driver. Pure data, so it can be built on a worker thread.
## Distances along it are called s. On a circuit s keeps growing lap after lap; everything here wraps it.

const STEP := 4.0
const MARGIN := 1.75                 ## metres a car's middle keeps from the kerb

var closed := false
var n := 0
var step := STEP
var length := 0.0
var centre := PackedVector3Array()   ## corners at junctions are rounded
var side := PackedVector3Array()     ## level unit vector to the right
var half := PackedFloat32Array()     ## half the carriageway
var left := PackedFloat32Array()     ## furthest offset to the left (negative) and right a car can use
var right := PackedFloat32Array()
var offset := PackedFloat32Array()   ## the racing line, as metres right of the centre
var line := PackedVector3Array()
var bend := PackedFloat32Array()     ## curvature of the racing line, 1/m, + = left
var crest := PackedFloat32Array()    ## how sharply the road falls away, 1/m, + = over a brow
var air := PackedByteArray()         ## 1 where the road is missing and has to be jumped
var cap := PackedFloat32Array()      ## speed not to exceed there (just before a jump), 0 = none
var corners: Array[Dictionary] = []  ## {s, from, to, sign (+ left), angle (radians), radius of the road, bend = curvature of the racing line at its tightest}


## pts: rough centre line. halves: half width at each point. gaps: 1 where there is no road under that point.
static func build(pts: PackedVector3Array, halves: PackedFloat32Array, is_loop: bool, gaps := PackedByteArray(), caps := PackedFloat32Array(), polish := 1.0) -> RaceTrack:
	var t := RaceTrack.new()
	t.closed = is_loop
	t._sample(pts, halves, gaps, caps)
	var raw := t.centre.duplicate()
	t._round_corners()
	t._frame()
	t._limits(raw)
	t._solve(polish)
	t._measure()
	return t


func ix(i: int) -> int: return posmod(i, n) if closed else clampi(i, 0, n - 1)


func _sample(pts: PackedVector3Array, halves: PackedFloat32Array, gaps: PackedByteArray, caps: PackedFloat32Array) -> void:
	var count := pts.size() if closed else pts.size() - 1
	for i in count: length += pts[i].distance_to(pts[(i + 1) % pts.size()])
	n = maxi(roundi(length / STEP), 8)
	step = length / n
	if not closed: n += 1
	centre.resize(n); half.resize(n); air.resize(n); cap.resize(n)
	var seg := 0; var acc := 0.0
	var l := pts[0].distance_to(pts[1])
	for i in n:
		var s := i * step
		while acc + l < s and seg < count - 1:
			acc += l; seg += 1
			l = pts[seg].distance_to(pts[(seg + 1) % pts.size()])
		var j := (seg + 1) % pts.size()
		var f := clampf((s - acc) / maxf(l, 0.001), 0.0, 1.0)
		centre[i] = pts[seg].lerp(pts[j], f)
		half[i] = lerpf(halves[seg], halves[j], f)
		if not gaps.is_empty(): air[i] = 1 if gaps[seg] or gaps[j] else 0
		if not caps.is_empty(): cap[i] = maxf(caps[seg], caps[j])


## Junctions arrive as kinks. Pull them into arcs a car could follow, and take the ripple out of the height.
func _round_corners() -> void:
	var p := centre
	for it in 160:
		var worst := 0.0
		for i in range(0 if closed else 1, n if closed else n - 1):
			var a := p[i - 1] if i > 0 else p[n - 1]
			var b := p[i + 1] if i < n - 1 else p[0]
			var m := (a + b) * 0.5 - p[i]
			m.y = 0.0
			var r := maxf(half[i] * 1.15, 8.5)
			var lim := Vector2(a.x - b.x, a.z - b.z).length_squared() / (8.0 * r)
			var l := m.length()
			if l > lim:
				p[i] += m * (0.9 * (1.0 - lim / l))
				worst = maxf(worst, l / lim)
		if worst < 1.06: break
	for pass_ in 2:
		var y := PackedFloat32Array(); y.resize(n)
		for i in n: y[i] = (p[ix(i - 1)].y + p[i].y * 2.0 + p[ix(i + 1)].y) * 0.25
		for i in n: p[i].y = y[i]
	centre = p


func _frame() -> void:
	side.resize(n)
	for i in n:
		var d := centre[ix(i + 1)] - centre[ix(i - 1)]
		side[i] = Vector3(-d.z, 0.0, d.x).normalized()


## Straight road: half the carriageway. Where a junction was rounded off, feel for the real kerb instead.
func _limits(raw: PackedVector3Array) -> void:
	left.resize(n); right.resize(n)
	for i in n:
		var w := maxf(half[i] - MARGIN, 0.8)
		left[i] = -w; right[i] = w
		if air[i] or Vector2(raw[i].x - centre[i].x, raw[i].z - centre[i].z).length_squared() < 0.09: continue
		for sgn: float in [-1.0, 1.0]:
			var reach := 0.0
			while reach < w * 1.6:
				var q := centre[i] + side[i] * sgn * (reach + 0.7)
				var best := 1e9
				for k in range(-7, 7):
					var a := raw[ix(i + k)]; var b := raw[ix(i + k + 1)]
					best = minf(best, Geometry2D.get_closest_point_to_segment(Vector2(q.x, q.z), Vector2(a.x, a.z), Vector2(b.x, b.z)).distance_squared_to(Vector2(q.x, q.z)))
				if best > w * w: break
				reach += 0.7
			if sgn < 0.0: left[i] = -maxf(reach, 0.5)
			else: right[i] = maxf(reach, 0.5)


## Bends the line as little as possible inside the limits: out, in, out. Coarse first, or long corners never settle.
func _solve(polish: float) -> void:
	offset.resize(n)
	for level: Array in [[4, 90], [2, 60], [1, 34]]:
		var k: int = level[0]
		var idx := PackedInt32Array()
		for i in range(0, n, k): idx.append(i)
		if not closed and idx[-1] != n - 1: idx.append(n - 1)
		var m := idx.size()
		if m < 6: continue
		var px := PackedFloat32Array(); var pz := PackedFloat32Array()
		var cx := PackedFloat32Array(); var cz := PackedFloat32Array()
		var nx := PackedFloat32Array(); var nz := PackedFloat32Array()
		var lo := PackedFloat32Array(); var hi := PackedFloat32Array(); var o := PackedFloat32Array()
		for a: PackedFloat32Array in [px, pz, cx, cz, nx, nz, lo, hi, o]: a.resize(m)
		for j in m:
			var i := idx[j]
			cx[j] = centre[i].x - centre[0].x; cz[j] = centre[i].z - centre[0].z
			nx[j] = side[i].x; nz[j] = side[i].z
			lo[j] = left[i]; hi[j] = right[i]; o[j] = offset[i]
			px[j] = cx[j] + nx[j] * o[j]; pz[j] = cz[j] + nz[j] * o[j]
		var from := 0 if closed else 2
		var to := m if closed else m - 2
		for it in int(level[1] * polish):
			for j in range(from, to):
				var a := j - 2; var b := j - 1; var c := j + 1; var d := j + 2
				if closed:
					if a < 0: a += m
					if b < 0: b += m
					if c >= m: c -= m
					if d >= m: d -= m
				# mostly "no change of curvature", a little "shortest way"
				var qx := (4.0 * (px[b] + px[c]) - px[a] - px[d]) * 0.1467 + (px[b] + px[c]) * 0.06
				var qz := (4.0 * (pz[b] + pz[c]) - pz[a] - pz[d]) * 0.1467 + (pz[b] + pz[c]) * 0.06
				var v := clampf((qx - cx[j]) * nx[j] + (qz - cz[j]) * nz[j], lo[j], hi[j])
				o[j] = v
				px[j] = cx[j] + nx[j] * v; pz[j] = cz[j] + nz[j] * v
		for j in m:
			var i := idx[j]
			offset[i] = o[j]
			var j2 := (j + 1) % m
			if j2 == 0 and not closed: continue
			var gap := posmod(idx[j2] - i, n)
			for q in range(1, gap):
				offset[(i + q) % n] = clampf(lerpf(o[j], o[j2], float(q) / gap), left[(i + q) % n], right[(i + q) % n])


func _measure() -> void:
	line.resize(n); bend.resize(n); crest.resize(n)
	for i in n: line[i] = centre[i] + side[i] * offset[i]
	var k := PackedFloat32Array(); k.resize(n)
	for i in n:
		var a := line[ix(i - 2)]; var b := line[i]; var c := line[ix(i + 2)]
		var ab := Vector2(b.x - a.x, b.z - a.z); var bc := Vector2(c.x - b.x, c.z - b.z); var ac := ab + bc
		var area := ab.x * bc.y - ab.y * bc.x
		k[i] = -2.0 * area / maxf(ab.length() * bc.length() * ac.length(), 0.01)
		var h := centre[ix(i - 3)].y - centre[i].y * 2.0 + centre[ix(i + 3)].y
		crest[i] = -h / (9.0 * step * step)
	for i in n: bend[i] = (k[ix(i - 1)] + k[i] * 2.0 + k[ix(i + 1)]) * 0.25
	_find_corners()


## Corners as a driver would count them, from the road itself rather than the racing line.
func _find_corners() -> void:
	corners.clear()
	var turn := PackedFloat32Array(); turn.resize(n)
	for i in n: turn[i] = side[ix(i - 1)].signed_angle_to(side[ix(i + 1)], Vector3.UP) / (2.0 * step)
	var i := 0
	while i < n:
		if absf(turn[i]) < 1.0 / 95.0:
			i += 1
			continue
		var sgn := signf(turn[i]); var j := i; var sum := 0.0; var peak := 0.0; var quiet := 0
		while j < n and quiet < 3:
			if turn[j] * sgn > 1.0 / 95.0: quiet = 0
			else: quiet += 1
			sum += turn[j] * step
			peak = maxf(peak, absf(turn[j]))
			j += 1
		if absf(sum) > 0.35:
			var hard := 0.0
			for q in range(i, j - quiet + 1): hard = maxf(hard, absf(bend[ix(q)]))
			corners.append({s = (i + j - quiet) * 0.5 * step, from = i * step, to = (j - quiet) * step, sign = sgn, angle = absf(sum), radius = 1.0 / peak, bend = hard})
		i = j


# ------------------------------------------------------------------ reading it
func _pick(a: PackedVector3Array, s: float) -> Vector3:
	var f := s / step
	if closed: f = fposmod(f, n)
	else: f = clampf(f, 0.0, n - 1.001)
	var i := int(f)
	if i >= n: i = 0
	return a[i].lerp(a[(i + 1) % n], f - i)


func _num(a: PackedFloat32Array, s: float) -> float:
	var f := s / step
	if closed: f = fposmod(f, n)
	else: f = clampf(f, 0.0, n - 1.001)
	var i := int(f)
	if i >= n: i = 0
	return lerpf(a[i], a[(i + 1) % n], f - i)


func index(s: float) -> int: return posmod(roundi(s / step), n) if closed else clampi(roundi(s / step), 0, n - 1)
func centre_at(s: float) -> Vector3: return _pick(centre, s)
func line_at(s: float) -> Vector3: return _pick(line, s)
func right_at(s: float) -> Vector3: return _pick(side, s).normalized()
func offset_at(s: float) -> float: return _num(offset, s)
func half_at(s: float) -> float: return _num(half, s)
func point(s: float, across: float = 0.0) -> Vector3: return _pick(centre, s) + right_at(s) * across


func forward(s: float) -> Vector3:
	var d := centre_at(s + 3.0) - centre_at(s - 3.0)
	return d.normalized() if d.length_squared() > 0.01 else Vector3.FORWARD


## A car's pose on the road: origin on the surface, nose along the route.
func pose(s: float, across: float = 0.0, up: float = 0.0) -> Transform3D:
	var f := forward(s)
	return Transform3D(Basis.looking_at(f), point(s, across) + Vector3.UP * up)


## Nearest place to pos, looking only between from and to. Returns Vector3(s, metres right of centre, height above it).
func locate(pos: Vector3, from: float, to: float) -> Vector3:
	var i0 := floori(from / step); var i1 := ceili(to / step)
	if not closed: i0 = maxi(i0, 0); i1 = mini(i1, n - 1)
	var best := 1e12; var bs := from; var bi := 0
	var p := Vector2(pos.x, pos.z)
	for i in range(i0, maxi(i1, i0 + 1)):
		var a := centre[posmod(i, n)]; var b := centre[posmod(i + 1, n)] if closed else centre[mini(i + 1, n - 1)]
		var a2 := Vector2(a.x, a.z); var ab := Vector2(b.x - a.x, b.z - a.z)
		var f := clampf((p - a2).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		var dy := pos.y - lerpf(a.y, b.y, f)
		var d := (a2 + ab * f).distance_squared_to(p) + dy * dy * 1.5
		if d < best:
			best = d; bs = (i + f) * step; bi = i
	var c := centre_at(bs)
	return Vector3(bs, (pos - c).dot(side[posmod(bi, n) if closed else clampi(bi, 0, n - 1)]), pos.y - c.y)


# ------------------------------------------------------------------ what it takes to drive it
## Fastest speed at every step for a car with this much sideways grip (m/s^2), extra grip per (m/s)^2 and braking.
func speeds(grip: float, wing: float, brake: float, top: float) -> PackedFloat32Array:
	var v := PackedFloat32Array(); v.resize(n)
	for i in n:
		var k := absf(bend[i])
		# Over a brow the tyres carry less, or nothing. Only matters if there is steering to do there or just after.
		var soon := k
		if crest[i] > 0.0004:
			for q in range(1, 9): soon = maxf(soon, absf(bend[ix(i + q)]))
		var brow := maxf(crest[i], 0.0) * clampf(soon * 160.0, 0.0, 1.0)
		var need := k + grip / Tuning.CAR_GRAVITY * brow - wing
		v[i] = minf(sqrt(grip / need), top) if need > 0.00001 else top
		if cap[i] > 0.0: v[i] = minf(v[i], cap[i])
	for i in range((2 * n if closed else n) - 2, -1, -1):
		var next := v[(i + 1) % n]
		var a := i % n
		if air[a]: continue # no brakes up there
		# Tyres that are busy turning, or light over a brow, brake less.
		var busy := clampf(next * next * absf(bend[a]) / (grip + wing * next * next), 0.0, 1.0)
		var light := clampf(1.0 - maxf(crest[a], 0.0) * next * next / Tuning.CAR_GRAVITY, 0.1, 1.0)
		v[a] = minf(v[a], sqrt(next * next + 2.0 * brake * (1.0 - 0.45 * busy * busy) * light * step))
	return v


## Seconds to get from s0 to s1 for a car with these Db stats, driven at `nerve` of what its tyres allow.
func par_time(stats: Dictionary, s0: float, s1: float, nerve: float, rolling: float = 0.0) -> float:
	var v := speeds(float(stats.grip) * Tuning.CAR_GRAVITY * nerve, Car.DOWNFORCE * nerve, float(stats.brake) * 0.8, 200.0)
	var sp := rolling; var t := 0.0; var s := s0
	while s < s1:
		sp = minf(sp, v[index(s)])
		var r := sp / float(stats.top)
		var a := float(stats.accel) * maxf(1.0 - r * r, 0.0)
		var next := minf(sqrt(sp * sp + 2.0 * a * step), v[index(s + step)])
		t += step / maxf((sp + next) * 0.5, 2.0)
		sp = next; s += step
	return t
