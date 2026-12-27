class_name RoadNet
extends RefCounted
## Authoring and geometry of one island's roads, in island-local space (Vector2 = x,z).
## Plans describe paths through nodes; this turns them into centre lines that respect the curvature of their
## class, height profiles without kinks, and junctions that are exactly planar, so wheels never find a seam.

## r: tightest centre-line radius. vr: tightest vertical radius. grade: steepest slope. bank: max cross slope.
## walk: pavement or shoulder outside the carriageway. blend: how far the terrain takes to meet the road.
const KINDS := {
	&"highway": {r = 170.0, vr = 620.0, grade = 0.09, bank = 0.075, bank_r = 260.0, walk = 1.8, corner = 11.0, smooth = 90.0, blend = 34.0},
	&"bridge": {r = 120.0, vr = 420.0, grade = 0.12, bank = 0.04, bank_r = 200.0, walk = 1.5, corner = 9.0, smooth = 60.0, blend = 22.0},
	&"street": {r = 46.0, vr = 170.0, grade = 0.15, bank = 0.045, bank_r = 80.0, walk = 3.4, corner = 7.0, smooth = 36.0, blend = 26.0},
	&"alley": {r = 17.0, vr = 75.0, grade = 0.21, bank = 0.0, bank_r = 40.0, walk = 0.9, corner = 4.0, smooth = 20.0, blend = 16.0},
	&"dirt": {r = 23.0, vr = 85.0, grade = 0.23, bank = 0.05, bank_r = 45.0, walk = 2.2, corner = 7.0, smooth = 24.0, blend = 20.0},
}
const GROUND := 0
const AIR := 1   ## carried on a deck: over the void, a canal or another road
const BORE := 2  ## under the hill
const KERB := 0.13
const CELL := 50.0


class RNode:
	var p: Vector2
	var h := NAN
	var fixed := false
	var flat := false
	var g := Vector2.ZERO        ## slope of the junction plane
	var dir := Vector2.ZERO      ## direction of the first road that passes straight through
	var pinned := false
	var arms: Array = []         ## [road index, true if this is the road's b end]
	var rails := false           ## high above its surroundings: rails go round its corners, joining those of the arms

	func plane(at: Vector2) -> float: return h + g.dot(at - p)


class Road:
	var id: int
	var a: int
	var b: int
	var kind: StringName
	var width: float
	var walk: float
	var opts: Dictionary
	var pts: PackedVector2Array
	var side: PackedVector2Array  ## unit vector to the right of travel a->b
	var h: PackedFloat32Array
	var bank: PackedFloat32Array  ## metres of rise per metre to the right
	var mode: PackedByteArray
	var step: float
	var length: float
	var trim_a := 0.0
	var trim_b := 0.0
	var anchors: Array = []       ## [distance, height] the profile has to pass through
	var ghost := false            ## geometry only: jump stubs that lead nowhere on purpose

	func half() -> float: return width * 0.5 + walk

	func at(s: float) -> Vector2:
		var f := clampf(s / step, 0.0, pts.size() - 1.001)
		var i := int(f)
		return pts[i].lerp(pts[i + 1], f - i)

	func side_at(s: float) -> Vector2:
		var f := clampf(s / step, 0.0, pts.size() - 1.001)
		var i := int(f)
		return side[i].lerp(side[i + 1], f - i).normalized()

	func height_at(s: float, u: float = 0.0) -> float:
		var f := clampf(s / step, 0.0, pts.size() - 1.001)
		var i := int(f)
		return lerpf(h[i], h[i + 1], f - i) + u * lerpf(bank[i], bank[i + 1], f - i)

	func mode_at(s: float) -> int: return mode[clampi(roundi(s / step), 0, mode.size() - 1)]

	## Point on (or beside) the surface, u metres right of the centre line.
	func point(s: float, u: float = 0.0, up: float = 0.0) -> Vector3:
		var c := at(s) + side_at(s) * u
		return Vector3(c.x, height_at(s, u) + up, c.y)

	func forward(s: float) -> Vector3:
		return (point(minf(s + 2.0, length)) - point(maxf(s - 2.0, 0.0))).normalized()


var nodes: Array[RNode] = []
var roads: Array[Road] = []
var problems: PackedStringArray = []
var _hash: Dictionary = {} ## Vector2i -> PackedInt32Array of road << 12 | sample


# ------------------------------------------------------------------ authoring
func node(x: float, z: float, h: float = NAN, flat: bool = false) -> int:
	var n := RNode.new()
	n.p = Vector2(x, z); n.h = h; n.fixed = not is_nan(h); n.flat = flat
	nodes.append(n)
	return nodes.size() - 1


## A road through items: node ids, or points to bend through: Vector2(x, z), or Vector3(x, z, height).
## Repeat the first node at the end for a loop. Later paths meet earlier ones at a healthy angle.
func path(items: Array, kind: StringName, width: float, opts: Dictionary = {}) -> Array[Road]:
	var k: Dictionary = KINDS[kind]
	var rmin: float = opts.get("r", k.r)
	var closed: bool = items.size() > 3 and items[0] is int and items[-1] is int and items[0] == items[-1]
	var cp := PackedVector2Array(); var ch := PackedFloat32Array(); var cn := PackedInt32Array(); var hold := PackedByteArray()
	var count := items.size() - (1 if closed else 0)
	for i in count:
		var p := _pos(items[i])
		if not (items[i] is int):
			cp.append(p); cn.append(-1); hold.append(0)
			ch.append((items[i] as Vector3).z if items[i] is Vector3 else NAN)
			continue
		var nd := nodes[items[i]]
		var has_prev := i > 0 or closed
		var has_next := i < count - 1 or closed
		var lead := 0.0
		var t := Vector2.ZERO
		if nd.dir != Vector2.ZERO or opts.has("lead"):
			var prev := _pos(items[posmod(i - 1, count)]) if has_prev else p
			var next := _pos(items[(i + 1) % count]) if has_next else p
			t = _healthy((next - p).normalized() + (p - prev).normalized() if has_prev and has_next else (next - prev).normalized(), nd.dir)
			lead = minf(float(opts.get("lead", 26.0)), 0.3 * maxf(p.distance_to(prev), p.distance_to(next)))
		if lead > 4.0 and has_prev:
			cp.append(p - t * lead); cn.append(-1); hold.append(1); ch.append(NAN)
		cp.append(p); cn.append(items[i]); hold.append(1 if nd.pinned or (not closed and (i == 0 or i == count - 1)) else 0); ch.append(NAN)
		if lead > 4.0 and has_next:
			cp.append(p + t * lead); cn.append(-1); hold.append(1); ch.append(NAN)
	return _trace(cp, ch, cn, hold, closed, kind, width, rmin, opts)


func _pos(it: Variant) -> Vector2:
	if it is int: return nodes[it].p
	if it is Vector3: return Vector2(it.x, it.y)
	return it


## Turns t away from dir until the two cross at 62 degrees or more.
func _healthy(t: Vector2, dir: Vector2) -> Vector2:
	t = t.normalized()
	if dir == Vector2.ZERO: return t
	var c := t.dot(dir)
	if absf(c) <= 0.47: return t
	var perp := Vector2(-dir.y, dir.x)
	var s := 1.0 if t.dot(perp) >= 0.0 else -1.0
	return (dir * 0.47 * signf(c) + perp * s * 0.8827).normalized()


func _trace(cp: PackedVector2Array, ch: PackedFloat32Array, cn: PackedInt32Array, hold: PackedByteArray, closed: bool,
		kind: StringName, width: float, rmin: float, opts: Dictionary) -> Array[Road]:
	var n := cp.size()
	var cs := clampf(rmin / 9.0, 2.6, 10.0)
	# centripetal spline through the control points, coarse enough for the relaxation below to converge
	var P := PackedVector2Array(); var fx := PackedByteArray(); var at := PackedInt32Array()
	for j in n if closed else n - 1:
		var p1 := cp[j]; var p2 := cp[(j + 1) % n]
		var p0 := cp[posmod(j - 1, n)] if closed or j > 0 else p1 * 2.0 - p2
		var p3 := cp[(j + 2) % n] if closed or j < n - 2 else p2 * 2.0 - p1
		var t2 := sqrt(p1.distance_to(p2))
		var t0 := -maxf(sqrt(p0.distance_to(p1)), 0.01); var t3 := t2 + maxf(sqrt(p2.distance_to(p3)), 0.01)
		var m := maxi(roundi(p1.distance_to(p2) / cs), 1)
		at.append(P.size())
		for q in m:
			P.append(p1 if q == 0 else p1.cubic_interpolate_in_time(p2, p0, p3, float(q) / m, t2, t0, t3))
			fx.append(hold[j] if q == 0 else (1 if hold[j] and hold[(j + 1) % n] and p1.distance_to(p2) < 30.0 else 0))
	if not closed:
		at.append(P.size()); P.append(cp[n - 1]); fx.append(1)
	_relax(P, fx, closed, rmin)
	# coarse -> fine
	var up := ceili(cs / 2.5)
	var F := PackedVector2Array(); var c := P.size()
	for i in c if closed else c - 1:
		var p1 := P[i]; var p2 := P[(i + 1) % c]
		var p0 := P[posmod(i - 1, c)] if closed or i > 0 else p1 * 2.0 - p2
		var p3 := P[(i + 2) % c] if closed or i < c - 2 else p2 * 2.0 - p1
		F.append(p1)
		for q in range(1, up): F.append(p1.cubic_interpolate(p2, p0, p3, float(q) / up))
	if not closed: F.append(P[c - 1])
	# split at nodes
	var out: Array[Road] = []
	var stops := PackedInt32Array()
	for j in n:
		if cn[j] < 0: continue
		stops.append(j)
		var nd := nodes[cn[j]]
		var fi := at[j] * up
		if not nd.pinned: nd.p = P[at[j]]
		nd.pinned = true
		if nd.dir == Vector2.ZERO and (closed or (j > 0 and j < n - 1)):
			nd.dir = (F[(fi + 1) % F.size()] - F[posmod(fi - 1, F.size())]).normalized()
	for si in stops.size() if closed else stops.size() - 1:
		var j0 := stops[si]; var j1 := stops[(si + 1) % stops.size()]
		var f0 := at[j0] * up; var f1 := at[j1] * up
		if f1 <= f0: f1 += F.size()
		var poly := PackedVector2Array(); poly.resize(f1 - f0 + 1)
		for i in poly.size(): poly[i] = F[(f0 + i) % F.size()]
		var r := _make(poly, cn[j0], cn[j1], kind, width, opts)
		var dist := 0.0; var fi := 0; var j := j0
		while true:
			j = (j + 1) % n
			if j == j1: break
			if is_nan(ch[j]): continue
			var target := at[j] * up - f0
			if target < 0: target += F.size()
			while fi < target: dist += poly[fi].distance_to(poly[fi + 1]); fi += 1
			r.anchors.append([dist, ch[j]])
		out.append(r)
	return out


## Pulls points toward their neighbours' midpoint until no bend is tighter than radius r.
func _relax(P: PackedVector2Array, fx: PackedByteArray, closed: bool, r: float) -> void:
	var n := P.size()
	var k := 1.0 / (8.0 * r * 1.12)
	for it in 700:
		var worst := 0.0
		for i in range(0 if closed else 1, n if closed else n - 1):
			if fx[i]: continue
			var a := P[i - 1] if i > 0 else P[n - 1]
			var b := P[i + 1] if i < n - 1 else P[0]
			var d := (a + b) * 0.5 - P[i]
			var t := (b - a).normalized()
			var along := d.dot(t)
			d -= t * along # uneven spacing is not curvature
			var lim := a.distance_squared_to(b) * k
			var l := d.length()
			if l > lim:
				P[i] += d * (0.95 * (1.0 - lim / l)) + t * (along * 0.5)
				worst = maxf(worst, l / lim)
		if worst < 1.04: return


func _make(poly: PackedVector2Array, a: int, b: int, kind: StringName, width: float, opts: Dictionary) -> Road:
	var r := Road.new()
	r.id = roads.size(); r.a = a; r.b = b; r.kind = kind; r.width = width; r.opts = opts
	r.walk = opts.get("walk", KINDS[kind].walk); r.ghost = opts.get("ghost", false)
	var total := 0.0
	for i in poly.size() - 1: total += poly[i].distance_to(poly[i + 1])
	# an even number of ~5 m samples: every second one becomes a RoadGraph point
	var m := maxi(roundi(total / 10.0), 1) * 2
	r.length = total; r.step = total / m
	r.pts.resize(m + 1); r.side.resize(m + 1)
	var seg := 0; var acc := 0.0; var sl := poly[0].distance_to(poly[1])
	for i in m + 1:
		var s := minf(i * r.step, total)
		while acc + sl < s and seg < poly.size() - 2:
			acc += sl; seg += 1; sl = poly[seg].distance_to(poly[seg + 1])
		r.pts[i] = poly[seg].lerp(poly[seg + 1], clampf((s - acc) / maxf(sl, 0.001), 0.0, 1.0))
	for i in m + 1:
		var t := (r.pts[mini(i + 1, m)] - r.pts[maxi(i - 1, 0)]).normalized()
		r.side[i] = Vector2(-t.y, t.x)
	roads.append(r)
	nodes[a].arms.append([r.id, false])
	nodes[b].arms.append([r.id, true])
	return r


# ------------------------------------------------------------------ junction layout
func _arm_dir(arm: Array) -> Vector2:
	var r := roads[arm[0]]
	var s := minf(16.0, r.length * 0.3)
	var p := r.at(r.length - s) if arm[1] else r.at(s)
	return (p - (r.pts[r.pts.size() - 1] if arm[1] else r.pts[0])).normalized()


## Sorts arms and works out how far each road must stop short of its junction.
func layout_junctions() -> void:
	for ni in nodes.size():
		var nd := nodes[ni]
		if nd.arms.is_empty(): continue
		var arms: Array = nd.arms.map(func(a: Array) -> Array: return [a[0], a[1], _arm_dir(a).angle()])
		arms.sort_custom(func(x: Array, y: Array) -> bool: return x[2] < y[2])
		nd.arms = arms
		var n := arms.size()
		var trim := PackedFloat32Array(); trim.resize(n); trim.fill(6.0 if n > 1 else 0.0)
		if n > 1:
			for i in n:
				var j := (i + 1) % n
				var th := fposmod(arms[j][2] - arms[i][2], TAU)
				if th >= PI - 0.12: continue
				if th < deg_to_rad(38.0): problems.append("node %d at %v: arms only %d deg apart" % [ni, nd.p.round(), rad_to_deg(th)])
				var ri := roads[arms[i][0]]; var rj := roads[arms[j][0]]
				var wi := ri.half(); var wj := rj.half()
				var rc := minf(KINDS[ri.kind].corner, KINDS[rj.kind].corner)
				trim[i] = maxf(trim[i], (wj + wi * cos(th)) / sin(th) + rc)
				trim[j] = maxf(trim[j], (wi + wj * cos(th)) / sin(th) + rc)
		for i in n:
			var r := roads[arms[i][0]]
			if trim[i] > r.length * 0.46:
				problems.append("%s road %d (%.0f m, node %d) too short for a %.0f m junction" % [r.kind, r.id, r.length, ni, trim[i]])
				trim[i] = r.length * 0.46
			if arms[i][1]: r.trim_b = trim[i]
			else: r.trim_a = trim[i]


# ------------------------------------------------------------------ heights
## nat(x, z) -> natural ground height. land(x, z) -> metres inside the coast (negative over the void).
func solve_heights(nat: Callable, land: Callable) -> void:
	for nd in nodes:
		if is_nan(nd.h): nd.h = nat.call(nd.p.x, nd.p.y)
	for it in 200:
		var moved := false
		for r in roads:
			if not r.anchors.is_empty(): continue
			var A := nodes[r.a]; var B := nodes[r.b]
			var g: float = r.opts.get("grade", KINDS[r.kind].grade); var vr: float = r.opts.get("vr", KINDS[r.kind].vr)
			var lim := g * 0.8 * maxf(r.length - (r.trim_a + r.trim_b) * 0.9 - g * vr * 1.3, 6.0) # what is left after rounding both ends
			var over := absf(B.h - A.h) - lim
			if over <= 0.02 or (A.fixed and B.fixed): continue
			over *= signf(B.h - A.h); moved = true
			if A.fixed: B.h -= over
			elif B.fixed: A.h += over
			else: A.h += over * 0.5; B.h -= over * 0.5
		if not moved: break
	for nd in nodes: _tilt(nd)
	for r in roads:
		_profile(r, nat)
		_bank(r)
		_classify(r, nat, land)
	for r in roads:
		for i in r.pts.size() - 1:
			var c := Vector2i((r.pts[i] / CELL).floor())
			if not _hash.has(c): _hash[c] = PackedInt32Array()
			_hash[c].append(r.id << 12 | i)
	for r in roads:
		if r.opts.get("over", false): _span_crossings(r)


## Where this road passes well above another one it needs a deck, even if the hill itself is at its height.
func _span_crossings(r: Road) -> void:
	for i in r.pts.size():
		var c := Vector2i((r.pts[i] / CELL).floor())
		for x in range(c.x - 1, c.x + 2):
			for z in range(c.y - 1, c.y + 2):
				for key: int in _hash.get(Vector2i(x, z), PackedInt32Array()):
					var o := roads[key >> 12]
					if o == r: continue
					var q := key & 4095
					if r.h[i] - o.h[q] > 5.0 and r.pts[i].distance_to(o.pts[q]) < o.half() + 9.0: r.mode[i] = AIR


## Least-squares plane through the slopes the arms want, so a climbing road does not flatten at every crossing.
func _tilt(nd: RNode) -> void:
	if nd.flat or nd.arms.size() < 2: return
	var xx := 0.6; var zz := 0.6; var xz := 0.0; var bx := 0.0; var bz := 0.0
	for arm: Array in nd.arms:
		var r := roads[arm[0]]
		var far_h := nodes[r.a if arm[1] else r.b].h; var run := r.length
		if not r.anchors.is_empty():
			var an: Array = r.anchors[-1] if arm[1] else r.anchors[0]
			far_h = an[1]; run = maxf(r.length - an[0] if arm[1] else an[0], 10.0)
		var t := Vector2.from_angle(arm[2]); var w := r.width * 0.1
		var s := clampf((far_h - nd.h) / run, -0.1, 0.1)
		xx += w * t.x * t.x; zz += w * t.y * t.y; xz += w * t.x * t.y
		bx += w * s * t.x; bz += w * s * t.y
	var det := xx * zz - xz * xz
	nd.g = Vector2((bx * zz - bz * xz) / det, (bz * xx - bx * xz) / det).limit_length(0.075)


func _smooth(v: PackedFloat32Array, half: int, passes: int) -> PackedFloat32Array:
	var n := v.size()
	if half < 1: return v
	for q in passes:
		var pre := PackedFloat64Array(); pre.resize(n + 1)
		for i in n: pre[i + 1] = pre[i] + v[i]
		var o := PackedFloat32Array(); o.resize(n)
		for i in n:
			var w := mini(half, mini(i, n - 1 - i)) # shrink symmetrically so the ends stay put
			o[i] = (pre[i + w + 1] - pre[i - w]) / (2 * w + 1)
		v = o
	return v


func _profile(r: Road, nat: Callable) -> void:
	var k: Dictionary = KINDS[r.kind]
	var A := nodes[r.a]; var B := nodes[r.b]
	var n := r.pts.size()
	var y := PackedFloat32Array(); y.resize(n)
	if not r.anchors.is_empty() or r.opts.get("direct", false):
		var an: Array = [[0.0, A.h]]; an.append_array(r.anchors); an.append([r.length, B.h])
		var j := 0
		for i in n:
			var s := i * r.step
			while j < an.size() - 2 and s > an[j + 1][0]: j += 1
			y[i] = lerpf(an[j][1], an[j + 1][1], clampf((s - an[j][0]) / maxf(an[j + 1][0] - an[j][0], 0.1), 0.0, 1.0))
	else:
		for i in n: y[i] = nat.call(r.pts[i].x, r.pts[i].y)
	y = _smooth(y, int(float(r.opts.get("smooth", k.smooth)) / r.step * 0.5), 3)
	var da := A.h - y[0]; var db := B.h - y[n - 1]
	var blend := clampf((r.length - r.trim_a - r.trim_b) * 0.45, 8.0, 70.0)
	var sa := r.trim_a + r.step; var sb := r.trim_b + r.step
	var fx := PackedByteArray(); fx.resize(n)
	for i in n:
		var s := i * r.step
		y[i] += lerpf(da, db, s / r.length)
		y[i] = lerpf(y[i], A.plane(r.pts[i]), 1.0 - smoothstep(sa, sa + blend, s))
		y[i] = lerpf(y[i], B.plane(r.pts[i]), 1.0 - smoothstep(sb, sb + blend, r.length - s))
		fx[i] = 1 if s <= sa or r.length - s <= sb else 0
	if r.ghost: # a stub's far end is a launch lip, not a junction
		for i in n:
			var s := i * r.step
			fx[i] = 1 if s <= sa else 0
			y[i] = lerpf(A.plane(r.pts[i]), B.h, pow(clampf((s - sa) / maxf(r.length - sa, 1.0), 0.0, 1.0), float(r.opts.get("curl", 1.0))))
			if s <= sa: y[i] = A.plane(r.pts[i])
	var vr: float = r.opts.get("vr", k.vr)
	if not r.ghost: y = _climb(y, fx, float(r.opts.get("grade", k.grade)) * r.step, ceili(float(r.opts.get("grade", k.grade)) * vr / r.step))
	var lim: float = r.step * r.step / (2.0 * vr)
	# Bend limit as constraints on three neighbours at a time, shared by whichever of them may move. Junction
	# samples may not, so a road leaves each junction along its own slope.
	for it in 700:
		var worst := 0.0
		for q in range(1, n - 1):
			var i := q if it % 2 == 0 else n - 1 - q
			var d := (y[i - 1] + y[i + 1]) * 0.5 - y[i]
			if absf(d) <= lim: continue
			var w0 := 0.5 * (1 - fx[i - 1]); var w1 := 1.0 - fx[i]; var w2 := 0.5 * (1 - fx[i + 1])
			var sum := w0 * 0.5 + w1 + w2 * 0.5
			if sum <= 0.0: continue
			var k2 := (d - signf(d) * lim) / sum * 1.3
			y[i - 1] -= w0 * k2; y[i] += w1 * k2; y[i + 1] -= w2 * k2
			worst = maxf(worst, absf(d))
		if worst < lim * 1.1: break
	r.h = y


## Closest profile to y that never climbs more than `up` metres per sample between its fixed ends, corners rounded.
func _climb(y: PackedFloat32Array, fx: PackedByteArray, up: float, soft: int) -> PackedFloat32Array:
	var a := 0; var b := y.size() - 1
	while a < b and fx[a + 1]: a += 1
	while b > a and fx[b - 1]: b -= 1
	if b - a < 3: return y
	up = maxf(up * 0.94, absf(y[b] - y[a]) / (b - a) * 1.04) # when the ends are too far apart, spread it evenly
	var lo := y.duplicate(); var hi := y.duplicate()
	for i in range(a, b + 1):
		var v := clampf(y[i], maxf(y[a] - up * (i - a), y[b] - up * (b - i)), minf(y[a] + up * (i - a), y[b] + up * (b - i)))
		lo[i] = v; hi[i] = v
	for i in range(a + 1, b + 1): lo[i] = minf(lo[i], lo[i - 1] + up); hi[i] = maxf(hi[i], hi[i - 1] - up)
	for i in range(b - 1, a - 1, -1): lo[i] = minf(lo[i], lo[i + 1] + up); hi[i] = maxf(hi[i], hi[i + 1] - up)
	var mid := PackedFloat32Array(); mid.resize(b - a + 1)
	for i in mid.size(): mid[i] = (lo[a + i] + hi[a + i]) * 0.5
	mid = _smooth(mid, soft, 2)
	for i in mid.size(): y[a + i] = mid[i]
	return y


func _bank(r: Road) -> void:
	var k: Dictionary = KINDS[r.kind]
	var n := r.pts.size()
	var e := PackedFloat32Array(); e.resize(n)
	var emax: float = r.opts.get("bank", k.bank); var rr: float = r.opts.get("bank_r", k.bank_r)
	for i in range(1, n - 1):
		var c := (r.pts[i - 1] + r.pts[i + 1] - r.pts[i] * 2.0) / (r.step * r.step)
		e[i] = -emax * clampf(c.dot(r.side[i]) * rr, -1.0, 1.0)
	var fast := r.kind in [&"highway", &"bridge"]
	e = _smooth(e, maxi(int((34.0 if fast else 16.0) / r.step), 1), 3)
	var ga := nodes[r.a].g; var gb := nodes[r.b].g
	var sa := r.trim_a + r.step; var sb := r.trim_b + r.step
	var blend := clampf((r.length - sa - sb) * 0.45, 5.0, 75.0 if fast else 34.0)
	for i in n:
		var s := i * r.step
		e[i] = lerpf(e[i], ga.dot(r.side[i]), 1.0 - smoothstep(sa, sa + blend, s))
		if not r.ghost: e[i] = lerpf(e[i], gb.dot(r.side[i]), 1.0 - smoothstep(sb, sb + blend, r.length - s))
	var fx := PackedByteArray(); fx.resize(n)
	for i in n: fx[i] = 1 if i * r.step <= sa or (r.length - i * r.step <= sb and not r.ghost) else 0
	r.bank = _climb(e, fx, (0.0011 if fast else 0.0026) * r.step, 3) # roll into a bank gently: the edges swing the most


func _classify(r: Road, nat: Callable, land: Callable) -> void:
	var n := r.pts.size()
	r.mode.resize(n)
	var lift: float = r.opts.get("lift", 9.0)
	for i in n:
		var p := r.pts[i]
		var over := r.h[i] - float(nat.call(p.x, p.y))
		if float(land.call(p.x, p.y)) < 5.0 or over > lift: r.mode[i] = AIR
		elif r.opts.get("tunnel", false) and over < -13.0: r.mode[i] = BORE
	_drop_runs(r.mode, BORE, 7)
	_drop_runs(r.mode, AIR, 2)


func _drop_runs(m: PackedByteArray, v: int, least: int) -> void:
	var i := 0
	while i < m.size():
		var j := i
		while j < m.size() and m[j] == v: j += 1
		if j > i and j - i < least:
			for q in range(i, j): m[q] = GROUND
		i = maxi(j, i + 1)


# ------------------------------------------------------------------ queries
## Metres from p to the outside edge of the nearest road (pavement included); negative on a road.
func clearance(p: Vector2, reach: float = 45.0) -> float:
	var best := reach
	var c := Vector2i((p / CELL).floor())
	for x in range(c.x - 1, c.x + 2):
		for z in range(c.y - 1, c.y + 2):
			for key: int in _hash.get(Vector2i(x, z), PackedInt32Array()):
				var r := roads[key >> 12]; var i := key & 4095
				var q := Geometry2D.get_closest_point_to_segment(p, r.pts[i], r.pts[i + 1])
				best = minf(best, q.distance_to(p) - r.half())
	return best


## Like nearest(), but only looks within about 60 m, which makes it cheap enough to call per building.
func beside(p: Vector2) -> Dictionary:
	var c := Vector2i((p / CELL).floor())
	var best := 1e9; var br := -1; var bi := 0; var bq := Vector2.ZERO
	for x in range(c.x - 1, c.x + 2):
		for z in range(c.y - 1, c.y + 2):
			for key: int in _hash.get(Vector2i(x, z), PackedInt32Array()):
				var r := roads[key >> 12]
				if r.ghost: continue
				var i := key & 4095
				var q := Geometry2D.get_closest_point_to_segment(p, r.pts[i], r.pts[i + 1])
				var d := q.distance_squared_to(p)
				if d < best: best = d; br = key >> 12; bi = i; bq = q
	if br < 0: return {}
	var r := roads[br]
	return {road = r, s = bi * r.step + bq.distance_to(r.pts[bi]), d = sqrt(best), u = (p - bq).dot(r.side[bi])}


## Closest place on the network: {road, s, d (centre line), u (signed offset, right positive)} or {}.
func nearest(p: Vector2, reach: float = 300.0, kinds: Array = []) -> Dictionary:
	var best := reach; var out := {}
	for r in roads:
		if r.ghost or (not kinds.is_empty() and not (r.kind in kinds)): continue
		for i in range(0, r.pts.size() - 1):
			if r.pts[i].distance_squared_to(p) > (best + 8.0) * (best + 8.0): continue
			var q := Geometry2D.get_closest_point_to_segment(p, r.pts[i], r.pts[i + 1])
			var d := q.distance_to(p)
			if d < best:
				best = d
				out = {road = r, s = i * r.step + q.distance_to(r.pts[i]), d = d, u = (p - q).dot(r.side[i])}
	return out


# ------------------------------------------------------------------ RoadGraph
func fill(g: RoadGraph, origin: Vector3) -> void:
	var map := {}
	for i in nodes.size():
		if nodes[i].arms.any(func(a: Array) -> bool: return not roads[a[0]].ghost):
			map[i] = g.add_node(origin + Vector3(nodes[i].p.x, nodes[i].h, nodes[i].p.y))
	var taken := {}
	for r in roads:
		if r.ghost: continue
		var pts := PackedVector3Array(); pts.resize(r.pts.size() / 2 + 1)
		for i in pts.size(): pts[i] = origin + Vector3(r.pts[i * 2].x, r.h[i * 2], r.pts[i * 2].y)
		var pair := Vector2i(mini(r.a, r.b), maxi(r.a, r.b))
		if taken.has(pair): # a second road between the same junctions gets a node halfway, so the pair stays unique
			var m := pts.size() / 2; var mid := g.add_node(pts[m])
			g.add_edge(map[r.a], mid, pts.slice(0, m + 1), r.width, r.kind); g.add_edge(mid, map[r.b], pts.slice(m), r.width, r.kind)
		else: g.add_edge(map[r.a], map[r.b], pts, r.width, r.kind)
		taken[pair] = true
