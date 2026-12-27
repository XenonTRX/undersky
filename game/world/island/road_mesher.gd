class_name RoadMesher
extends RefCounted
## Turns a solved RoadNet into geometry: carriageways, kerbs, junctions, decks, rails, tunnels, aprons.
## surf uses the road shader (COLOR.r surface code, COLOR.g marking style, UV metres, UV2 half width + distance to
## the junction). hard uses the prop shader (COLOR.rgb, alpha below 1 = glows). Both are also the collision mesh.

const ASPHALT := 0.0
const PAVEMENT := 0.34
const CONCRETE := 0.67
const DIRT := 1.0
const MARKS := {&"highway": 0.75, &"bridge": 0.6, &"street": 0.5, &"alley": 0.2, &"dirt": 0.0}

var net: RoadNet
var land: IslandLand
var key: Color
var accent: Color
var surf := MeshBuf.new()
var hard := MeshBuf.new()
var far := MeshBuf.new()
var concrete := Color(0.2, 0.2, 0.235)
var metal := Color(0.34, 0.35, 0.4)
var pylons: Array[Transform3D] = [] ## where bridge_pylon models go; the city places them
var jumps: Array = []       ## the plan's jumps
var gaps: Dictionary = {}   ## road id -> Array of [from, to, side]: driveways through the rails


func _init(n: RoadNet, l: IslandLand, k: Color, a: Color) -> void:
	net = n; land = l; key = k; accent = a


static func glow(c: Color, strength: float) -> Color: return Color(c.r, c.g, c.b, 1.0 - clampf(strength, 0.0, 1.0))


func run() -> void:
	for j: Dictionary in jumps: _run_out(j)
	for r in net.roads:
		_ribbon(r)
		_rails(r)
		_far_ribbon(r)
		if r.mode.has(RoadNet.AIR): _supports(r)
		if r.mode.has(RoadNet.BORE): _tunnel(r)
		if r.ghost: _lip(r)
	for nd in net.nodes:
		if nd.arms.size() > 1: _junction(nd)


func _stations(r: RoadNet.Road) -> PackedFloat32Array:
	var out := PackedFloat32Array([r.trim_a])
	var n := r.pts.size(); var end := r.length - r.trim_b; var skipped := false
	for i in range(1, n - 1):
		var s := i * r.step
		if s < r.trim_a + r.step * 0.3 or s > end - r.step * 0.3: continue
		var flat := (r.pts[i - 1] + r.pts[i + 1] - r.pts[i] * 2.0).length_squared() < 0.0004 and absf(r.h[i - 1] + r.h[i + 1] - 2.0 * r.h[i]) < 0.01 \
			and absf(r.bank[i + 1] - r.bank[i - 1]) < 0.0008 and r.mode[i - 1] == r.mode[i + 1]
		if flat and not skipped: skipped = true; continue
		skipped = false
		out.append(s)
	out.append(end)
	return out


func _kerb(r: RoadNet.Road) -> float: return -0.05 if r.kind == &"dirt" else RoadNet.KERB


func _ribbon(r: RoadNet.Road) -> void:
	var hw := r.width * 0.5; var W := r.half(); var kb := _kerb(r)
	var dirt := r.kind == &"dirt"
	var mark: float = r.opts.get("marks", MARKS[r.kind])
	var road_c := Color(DIRT if dirt else ASPHALT, mark, 0.5); var walk_c := Color(DIRT if dirt else (CONCRETE if r.kind in [&"highway", &"bridge"] else PAVEMENT), 0, 0.5)
	var side_c := Color(DIRT if dirt else CONCRETE, 0, 0.2)
	var open_a := 0.0 if net.nodes[r.a].arms.size() > 2 else 200.0
	var open_b := 0.0 if net.nodes[r.b].arms.size() > 2 else 200.0
	var st := _stations(r); var prev := -1
	for q in st.size():
		var s := st[q]
		var c2 := r.at(s); var sd := r.side_at(s); var y := r.height_at(s); var bk := r.height_at(s, 1.0) - y
		var c := Vector3(c2.x, y, c2.y); var rt := Vector3(sd.x, bk, sd.y)
		var f := r.forward(s); var up := rt.cross(f).normalized(); var out := Vector3(sd.x, 0, sd.y)
		var air := r.mode_at(s) == RoadNet.AIR
		var skirt := Vector3.DOWN * (1.9 if air else 1.5); var ku := Vector3.UP * kb
		var t2 := Vector2(hw, minf(s - r.trim_a + open_a, r.length - r.trim_b - s + open_b))
		var i := surf.vert(c - rt * W + skirt, -out, side_c, Vector2(-1.9, s), t2)
		surf.vert(c - rt * W + ku, -out, side_c, Vector2(0, s), t2)
		surf.vert(c - rt * W + ku, up, walk_c, Vector2(-W, s), t2)
		surf.vert(c - rt * (hw + 0.35) + ku, up, walk_c, Vector2(-hw - 0.35, s), t2)
		surf.vert(c - rt * (hw + 0.35) + ku, (up + out * 0.35).normalized(), walk_c, Vector2(-hw - 0.35, s), t2)
		surf.vert(c - rt * hw, (up + out * 0.35).normalized(), walk_c, Vector2(-hw, s), t2)
		surf.vert(c - rt * hw, up, road_c, Vector2(-hw, s), t2)
		for m: float in [-0.5, 0.0, 0.5]: surf.vert(c + rt * hw * m, up, road_c, Vector2(hw * m, s), t2) # narrow strips: a wide quad humps where the bank changes
		surf.vert(c + rt * hw, up, road_c, Vector2(hw, s), t2)
		surf.vert(c + rt * hw, (up - out * 0.35).normalized(), walk_c, Vector2(hw, s), t2)
		surf.vert(c + rt * (hw + 0.35) + ku, (up - out * 0.35).normalized(), walk_c, Vector2(hw + 0.35, s), t2)
		surf.vert(c + rt * (hw + 0.35) + ku, up, walk_c, Vector2(hw + 0.35, s), t2)
		surf.vert(c + rt * W + ku, up, walk_c, Vector2(W, s), t2)
		surf.vert(c + rt * W + ku, out, side_c, Vector2(0, s), t2)
		surf.vert(c + rt * W + skirt, out, side_c, Vector2(1.9, s), t2)
		if air:
			surf.vert(c - rt * W + skirt, Vector3.DOWN, side_c, Vector2(-W, s), t2)
			surf.vert(c + rt * W + skirt, Vector3.DOWN, side_c, Vector2(W, s), t2)
		if prev >= 0:
			for j: int in [0, 2, 4, 6, 7, 8, 9, 11, 13, 15]: surf.quad(i + j, i + j + 1, prev + j + 1, prev + j)
			if air and i - prev == 19: surf.quad(prev + 17, prev + 18, i + 18, i + 17)
		prev = i


## The broken end of a jump: a lit edge to aim for, and faces closing the deck.
func _lip(r: RoadNet.Road) -> void:
	var s := r.length; var W := r.half(); var kb := _kerb(r)
	var a := r.point(s, -W, kb); var b := r.point(s, W, kb); var dn := Vector3.DOWN; var f := r.forward(s) * 0.05
	hard.face(b, a, a + dn * 1.9, b + dn * 1.9, concrete)
	hard.face(b + f, a + f, a + f + dn * 0.5, b + f + dn * 0.5, glow(accent, 0.9))
	for sgn: float in [-1.0, 1.0]:
		for q in 5:
			hard.box(Transform3D(Basis.IDENTITY, r.point(s - 6.0 - q * 9.0, sgn * (W - 0.25), kb)), Vector3(0.18, 1.1 - q * 0.12, 0.18), glow(accent if q % 2 == 0 else key, 0.8))


func _far_ribbon(r: RoadNet.Road) -> void:
	var prev := -1; var hw := r.width * 0.5 + 1.0
	var c := Color(DIRT if r.kind == &"dirt" else ASPHALT, 0, 1)
	for i in range(0, r.pts.size(), 4):
		if r.mode[i] == RoadNet.BORE: prev = -1; continue
		var s := i * r.step
		var q := far.vert(r.point(s, -hw, 0.5), Vector3.UP, c, Vector2(-hw, s), Vector2(hw, 999))
		far.vert(r.point(s, hw, 0.5), Vector3.UP, c, Vector2(hw, s), Vector2(hw, 999))
		if prev >= 0: far.quad(q, q + 1, prev + 1, prev)
		prev = q


# ------------------------------------------------------------------ junctions
func _junction(nd: RoadNet.RNode) -> void:
	const K := 6
	var arms := nd.arms; var n := arms.size()
	var inner := PackedVector2Array(); var outer := PackedVector2Array(); var kh := PackedFloat32Array(); var solid := PackedByteArray()
	var L := []; var dirt := true
	for arm: Array in arms:
		var r := net.roads[arm[0]]
		var s := r.length - r.trim_b if arm[1] else r.trim_a
		var sd := r.side_at(s) * (-1.0 if arm[1] else 1.0)
		var t := Vector2(sd.y, -sd.x) # outward
		L.append({p = r.at(s), r = sd, t = t, hw = r.width * 0.5, w = r.half(), k = _kerb(r)})
		dirt = dirt and r.kind == &"dirt"
	for i in n:
		var A: Dictionary = L[i]; var B: Dictionary = L[(i + 1) % n]
		inner.append(A.p - A.r * A.hw); outer.append(A.p - A.r * A.w); kh.append(A.k); solid.append(0)
		for pass_i in 2:
			var a: Vector2 = A.p + A.r * (A.hw if pass_i == 0 else A.w); var b: Vector2 = B.p - B.r * (B.hw if pass_i == 0 else B.w)
			var mid := (a + b) * 0.5
			var den: float = (A.t as Vector2).cross(B.t)
			if absf(den) > 0.22:
				var k: float = (b - a).cross(B.t) / den
				var x: Vector2 = a + A.t * k
				if x.distance_to(mid) < a.distance_to(b) * 1.2: mid = x
			for q in K + 1:
				var f := float(q) / K
				var p := a.lerp(mid, f).lerp(mid.lerp(b, f), f)
				if pass_i == 0: inner.append(p); kh.append(lerpf(A.k, B.k, f)); solid.append(1 if q < K else 0)
				else: outer.append(p)
		# the loop appended B's left edge as the curve's last point; the next arm's own left edge repeats it harmlessly
	for i in n:
		var whole := nd.rails and _fenced(arms[i], true) and _fenced(arms[(i + 1) % n], false)
		var line := []
		for q in range(i * (K + 2) + 1, (i + 1) * (K + 2)):
			var d := (outer[q] - inner[q]).normalized(); var at := Vector3(outer[q].x, nd.plane(outer[q]) + kh[q], outer[q].y)
			if whole or _ledge(outer[q], d, at.y): line.append([at, Vector3(d.x, 0, d.y)])
			elif not line.is_empty():
				if line.size() > 1: _rail_line(line)
				line = []
		if whole: _corner_rail(arms[i], arms[(i + 1) % n], line)
		elif line.size() > 1: _rail_line(line)
	var g := nd.g
	var up := Vector3(-g.x, 1.0, -g.y).normalized()
	var road_c := Color(DIRT if dirt else ASPHALT, 0, 0.5); var walk_c := Color(DIRT if dirt else PAVEMENT, 0, 0.5); var side_c := Color(DIRT if dirt else CONCRETE, 0, 0.2)
	var t2 := Vector2(99, 99)
	var ci := surf.vert(Vector3(nd.p.x, nd.h, nd.p.y), up, road_c, nd.p, t2)
	var m := inner.size()
	for i in m: surf.vert(Vector3(inner[i].x, nd.plane(inner[i]), inner[i].y), up, road_c, inner[i], t2)
	for i in m:
		var j := (i + 1) % m
		if inner[i].distance_squared_to(inner[j]) < 1e-6: continue
		surf.idx.append(ci); surf.idx.append(ci + 1 + i); surf.idx.append(ci + 1 + j)
	for i in m:
		if not solid[i]: continue
		var j := i + 1
		var q := []
		for z: int in [i, j]:
			var d := (outer[z] - inner[z]).normalized()
			var kp := inner[z] + d * 0.35
			var ku := Vector3.UP * kh[z]
			q.append([Vector3(inner[z].x, nd.plane(inner[z]), inner[z].y), Vector3(kp.x, nd.plane(kp), kp.y) + ku, Vector3(outer[z].x, nd.plane(outer[z]), outer[z].y) + ku, Vector3(d.x, 0, d.y)])
		var w := outer[i].distance_to(inner[i])
		var v := surf.vert(q[0][0], (up - q[0][3] * 0.35).normalized(), walk_c, Vector2(0, 0), t2)
		surf.vert(q[1][0], (up - q[1][3] * 0.35).normalized(), walk_c, Vector2(0, 1), t2)
		surf.vert(q[1][1], up, walk_c, Vector2(0.35, 1), t2); surf.vert(q[0][1], up, walk_c, Vector2(0.35, 0), t2)
		surf.vert(q[1][2], up, walk_c, Vector2(w, 1), t2); surf.vert(q[0][2], up, walk_c, Vector2(w, 0), t2)
		surf.quad(v, v + 3, v + 2, v + 1); surf.quad(v + 3, v + 5, v + 4, v + 2)
		var o := surf.vert(q[0][2], q[0][3], side_c, Vector2(0, 0), t2)
		surf.vert(q[1][2], q[1][3], side_c, Vector2(0, 1), t2)
		surf.vert(q[1][2] + Vector3.DOWN * 1.6, q[1][3], side_c, Vector2(1.6, 1), t2); surf.vert(q[0][2] + Vector3.DOWN * 1.6, q[0][3], side_c, Vector2(1.6, 0), t2)
		surf.quad(o, o + 3, o + 2, o + 1)


# ------------------------------------------------------------------ rails, decks
func _drops(r: RoadNet.Road, i: int, sgn: float) -> bool:
	if r.mode[i] == RoadNet.AIR: return true
	if r.mode[i] == RoadNet.BORE: return false
	return _ledge(r.pts[i] + r.side[i] * sgn * r.half(), r.side[i] * sgn, r.h[i])


## Beyond this edge the ground is lower than a car can drive back up from.
func _ledge(edge: Vector2, out: Vector2, h: float) -> bool:
	for off: float in [3.0, 6.0, 9.0, 15.0]:
		var p := edge + out * off
		if land.inside(p.x, p.y) < 1.0 or land.height_at(p.x, p.y) < h - 1.4 - off * 0.33: return true
	return false


func _rails(r: RoadNet.Road) -> void:
	var style: StringName = r.opts.get("rail", &"auto")
	if style == &"none": return
	var heavy := r.kind in [&"highway", &"bridge"] and style != &"low"
	var holes: float = r.opts.get("gaps", 0.0); var guard: bool = r.opts.get("guard", false)
	var i0 := ceili(r.trim_a / r.step); var i1 := floori((r.length - r.trim_b) / r.step)
	for sgn: float in [-1.0, 1.0]:
		var from := -1
		for i in range(i0, i1 + 2):
			var on := i <= i1 and (style == &"both" or _drops(r, i, sgn))
			var end := guard and _bridge_end(r, i) # where a bridge meets the land its rails are whole and reach past the edge
			on = on or (end and i <= i1) or (i <= i1 and (sgn == float(r.opts.get("fence", 0.0)) or (guard and _railed_end(r, i))))
			if on and not end and style != &"both" and r.mode[i] != RoadNet.AIR and hash(r.id * 131 + (i / 9) * 7 + int(sgn)) % 100 < int(holes * 100.0): on = false
			if on and gaps.has(r.id):
				for g: Array in gaps[r.id]:
					if g[2] == sgn and i * r.step > g[0] and i * r.step < g[1]: on = false
			if on and from < 0: from = i
			elif not on and from >= 0:
				if i - 1 - from >= 2: _rail_run(r, from, i - 1, sgn, heavy)
				from = -1


## Within reach of a junction with rails round its corners.
func _railed_end(r: RoadNet.Road, i: int) -> bool:
	return (net.nodes[r.a].rails and i * r.step < r.trim_a + 70.0) or (net.nodes[r.b].rails and r.length - i * r.step < r.trim_b + 70.0)


## A side whose rail is whole up to the junction.
func _fenced(arm: Array, right: bool) -> bool:
	var o := net.roads[arm[0]].opts
	return o.get("guard", false) or float(o.get("fence", 0.0)) == (1.0 if right != bool(arm[1]) else -1.0)


## The rail round one corner, from the last post of one arm's rail to the first of the next. `line` is the pavement's
## outer edge as [place, direction away from the road].
func _corner_rail(A: Array, B: Array, line: Array) -> void:
	var ends := []
	for arm: Array in [A, B]:
		var r := net.roads[arm[0]]; var sgn := (-1.0 if arm[1] else 1.0) * (1.0 if ends.is_empty() else -1.0)
		ends.append(_rail_end(r, (floorf((r.length - r.trim_b) / r.step) if arm[1] else ceilf(r.trim_a / r.step)) * r.step, sgn))
	_rail_line([ends[0]] + line + [ends[1]])


func _rail_end(r: RoadNet.Road, s: float, sgn: float) -> Array:
	var sd := r.side_at(s) * sgn
	return [r.point(s, r.half() * sgn, _kerb(r)), Vector3(sd.x, 0, sd.y)]


## A light rail along [place, direction away from the cars].
func _rail_line(line: Array) -> void:
	var fine := [line[0]] # a post every few metres
	for i in range(1, line.size()):
		var a: Array = line[i - 1]; var b: Array = line[i]; var len: float = (a[0] as Vector3).distance_to(b[0])
		if len < 0.2: continue
		var n := ceili(len / 6.0)
		for q in range(1, n + 1): fine.append([(a[0] as Vector3).lerp(b[0], float(q) / n), b[1] if q == n else ((a[1] + b[1]) as Vector3).normalized()])
	var strip := metal.lightened(0.1); var cols := [metal, strip, strip, metal]; var prev := []
	for i in fine.size():
		var o: Vector3 = fine[i][1]; var c: Vector3 = fine[i][0] - o * 0.45; var inn := c - o * 0.08; var out := c + o * 0.08
		var cur := [inn + Vector3.UP * 0.32, inn + Vector3.UP * 0.68, inn + Vector3.UP * 0.8, out + Vector3.UP * 0.8, out + Vector3.UP * 0.32]
		if i > 0:
			var left := ((cur[0] - prev[0]) as Vector3).cross(Vector3.UP).dot(o) < 0.0 # the cars are on the right of the way we walk
			for j in 4:
				if left: hard.face(prev[j + 1], cur[j + 1], cur[j], prev[j], cols[j])
				else: hard.face(cur[j + 1], prev[j + 1], prev[j], cur[j], cols[j])
		hard.box(Transform3D(Basis.IDENTITY, c + o * 0.12 + Vector3.DOWN * 0.1), Vector3(0.14, 0.85, 0.14), metal.darkened(0.3))
		prev = cur


## Where a lot opens a road's fence, the fence goes round the lot instead.
func _lot_rail(lot: Dictionary, loop: PackedVector3Array) -> void:
	var r: RoadNet.Road = lot.road; var line := []
	for p in loop:
		var v := Vector2(p.x, p.z) - (lot.front as Vector2); var u: float = v.dot(lot.right); var o := Vector2.ZERO
		if absf(u) > lot.w * 0.5 - 0.3: o += lot.right * signf(u)
		if v.dot(lot.back) > lot.d - 0.3: o += lot.back
		line.append([p, Vector3(o.x, 0, o.y).normalized()])
	var s0: float = floorf((lot.s - lot.w * 0.5 - 1.0) / r.step) * r.step; var s1: float = ceilf((lot.s + lot.w * 0.5 + 1.0) / r.step) * r.step
	var first: bool = (loop[0] - r.point(s0, 0.0)).length() < (loop[0] - r.point(s1, 0.0)).length()
	_rail_line([_rail_end(r, s0 if first else s1, lot.sgn)] + line + [_rail_end(r, s1 if first else s0, lot.sgn)])


func _bridge_end(r: RoadNet.Road, i: int) -> bool:
	var reach := ceili(30.0 / r.step); var n := r.pts.size(); var air := false; var ground := false
	for k in range(maxi(i - reach, 0), mini(i + reach, n - 1) + 1):
		if r.mode[k] == RoadNet.AIR: air = true
		else: ground = true
	return air and ground


## A jump that crosses an elevated road: cars come down on its deck, so its parapets open where they cross, and a
## slab reaches from under the lip to the deck to catch whoever arrives too slowly.
func _run_out(j: Dictionary) -> void:
	var lip: Vector3 = j.lip; var d := Vector2(j.dir.x, j.dir.z).normalized(); var o := Vector2(lip.x, lip.z)
	var w: float = (j.road as RoadNet.Road).half() + 7.0
	for r in net.roads:
		if r.ghost: continue
		var s0 := INF; var s1 := -INF
		for i in r.pts.size():
			var v := r.pts[i] - o; var a := v.dot(d)
			if r.mode[i] == RoadNet.AIR and a > 0.0 and a < float(j.gap) and absf(v.dot(d.orthogonal())) < w + r.step and r.h[i] < lip.y and r.h[i] > lip.y - 9.0:
				s0 = minf(s0, i * r.step); s1 = maxf(s1, i * r.step)
		if s1 <= s0: continue
		if not gaps.has(r.id): gaps[r.id] = []
		for sgn: float in [-1.0, 1.0]: gaps[r.id].append([s0 - r.step, s1 + r.step, sgn])
		var near := 1.0 if r.side_at((s0 + s1) * 0.5).dot(d) < 0.0 else -1.0
		var kb := _kerb(r); var y := r.height_at((s0 + s1) * 0.5, near * r.half()) + kb
		var fwd := 1.0 if r.at(s1).dot(d.orthogonal()) > r.at(s0).dot(d.orthogonal()) else -1.0
		const N := 6
		var grid := []
		for q in N + 1:
			var f := float(q) / N; var u := lerpf(-w, w, f); var back := o - d * 1.5 + d.orthogonal() * u
			grid.append([Vector3(back.x, y, back.y), r.point(lerpf(s0, s1, f if fwd > 0.0 else 1.0 - f), near * (r.half() - 0.05), kb)])
		var dn := Vector3.DOWN * 1.9; var c := Color(CONCRETE, 0, 0.5); var t2 := Vector2(99, 99)
		for q in N:
			var A: Vector3 = grid[q][0]; var B: Vector3 = grid[q + 1][0]; var C: Vector3 = grid[q + 1][1]; var D: Vector3 = grid[q][1]
			var i := surf.vert(A, Vector3.UP, c, Vector2(A.x, A.z), t2)
			for x: Vector3 in [B, C, D]: surf.vert(x, Vector3.UP, c, Vector2(x.x, x.z), t2)
			if (B - A).cross(C - A).y > 0.0: surf.quad(i + 3, i + 2, i + 1, i)
			else: surf.quad(i, i + 1, i + 2, i + 3)
			_plate([A, B], dn, -Vector3(d.x, 0, d.y)); _under([A, B, C, D], dn)
		for q: int in [0, N]: _plate([grid[q][0], grid[q][1]], dn, Vector3(d.orthogonal().x, 0, d.orthogonal().y) * (-1.0 if q == 0 else 1.0))
		for k: float in [0.3, 0.75]: # legs
			var x: Vector3 = (grid[N / 2][0] as Vector3).lerp(grid[N / 2][1], k); var g := land.height_at(x.x, x.z)
			if net.clearance(Vector2(x.x, x.z)) > 3.0: hard.box(Transform3D(Basis.IDENTITY, Vector3(x.x, g - 2.0, x.z)), Vector3(2.2, y - 1.8 - g + 2.0, 2.2), concrete)


func _plate(top: Array, dn: Vector3, out: Vector3) -> void: # side of a slab, with a lit line along its edge
	var a: Vector3 = top[0]; var b: Vector3 = top[1]
	if (b - a).cross(Vector3.UP).dot(out) > 0.0: var t := a; a = b; b = t
	hard.face(b, a, a + dn, b + dn, concrete)
	var f := out.normalized() * 0.05; hard.face(b + f, a + f, a + f + dn * 0.2, b + f + dn * 0.2, glow(accent, 0.7))


func _under(q: Array, dn: Vector3) -> void:
	if ((q[1] - q[0]) as Vector3).cross(q[2] - q[0]).y > 0.0: hard.face(q[0] + dn, q[1] + dn, q[2] + dn, q[3] + dn, concrete.darkened(0.3))
	else: hard.face(q[3] + dn, q[2] + dn, q[1] + dn, q[0] + dn, concrete.darkened(0.3))


func _rail_run(r: RoadNet.Road, i0: int, i1: int, sgn: float, heavy: bool) -> void:
	var u := (r.half() - 0.45) * sgn
	var top := 0.95 if heavy else 0.8; var th := 0.42 if heavy else 0.16
	var body := concrete.lightened(0.12) if heavy else metal
	var strip := glow(key if sgn > 0.0 else accent, 0.42) if heavy else metal.lightened(0.1)
	var prev := []; var kb := _kerb(r)
	for i in range(i0, i1 + 1):
		var s := i * r.step
		var inn := r.point(s, u - sgn * th * 0.5, kb); var out := r.point(s, u + sgn * th * 0.5, kb)
		var y0 := Vector3.UP * (0.0 if heavy else 0.32); var y1 := Vector3.UP * (top - 0.12); var y2 := Vector3.UP * top
		var cur := [inn + y0, inn + y1, inn + y2, out + y2, out + y0]
		if not prev.is_empty():
			var cols := [body, strip, strip, body]
			for j in 4:
				if sgn > 0.0: hard.face(cur[j + 1], prev[j + 1], prev[j], cur[j], cols[j])
				else: hard.face(prev[j + 1], cur[j + 1], cur[j], prev[j], cols[j])
		prev = cur
		if not heavy and i % 2 == 0:
			hard.box(Transform3D(Basis.IDENTITY, r.point(s, u + sgn * 0.12, kb - 0.1)), Vector3(0.14, 0.85, 0.14), metal.darkened(0.3))


func _supports(r: RoadNet.Road) -> void:
	var i := 0; var n := r.pts.size()
	while i < n:
		if r.mode[i] != RoadNet.AIR: i += 1; continue
		var j := i; var off_land := 0
		while j < n and r.mode[j] == RoadNet.AIR:
			if land.inside(r.pts[j].x, r.pts[j].y) < 0.0: off_land += 1
			j += 1
		var span := (j - 1 - i) * r.step
		if off_land * r.step > 70.0 and r.opts.get("suspended", true): _suspension(r, i * r.step, (j - 1) * r.step)
		else:
			var s := i * r.step + 16.0
			while s < i * r.step + span - 8.0:
				_pillar(r, s)
				s += 34.0
		# light line under the deck edge, so a bridge reads from the air
		for sgn: float in [-1.0, 1.0]:
			var u := (r.half() + 0.06) * sgn
			for q in range(i, j - 1):
				var a := r.point(q * r.step, u, -0.75); var b := r.point((q + 1) * r.step, u, -0.75)
				if sgn > 0.0: hard.face(b + Vector3.UP * 0.22, a + Vector3.UP * 0.22, a, b, glow(accent, 0.5))
				else: hard.face(a + Vector3.UP * 0.22, b + Vector3.UP * 0.22, b, a, glow(accent, 0.5))
		i = j


func _pillar(r: RoadNet.Road, s: float) -> void:
	var c := r.at(s)
	if land.inside(c.x, c.y) < 6.0: return
	var top := r.height_at(s) - 1.8; var ground := land.height_at(c.x, c.y)
	if top - ground < 2.5: return
	for o in net.roads: # never stand in somebody else's lane
		if o == r or o.ghost: continue
		for i in range(0, o.pts.size(), 2):
			if o.pts[i].distance_squared_to(c) < (o.half() + 5.5) * (o.half() + 5.5) and o.h[i] < top - 2.0: return
	var sd := r.side_at(s)
	var b := Basis(Vector3(sd.x, 0, sd.y), Vector3.UP, Vector3(-sd.y, 0, sd.x))
	hard.box(Transform3D(b, Vector3(c.x, ground - 3.0, c.y)), Vector3(3.0, top - ground + 1.6, 2.2), concrete)
	hard.box(Transform3D(b, Vector3(c.x, top - 1.7, c.y)), Vector3(r.width * 0.86, 1.8, 2.6), concrete.lightened(0.06), Vector2.ZERO, true)


func _suspension(r: RoadNet.Road, s0: float, s1: float) -> void:
	var l := s1 - s0; var hgt := clampf(l * 0.16, 14.0, 46.0)
	var towers := [s0 + l * 0.2, s0 + l * 0.8] if l > 110.0 else [s0 + l * 0.5]
	var u := r.half() + 0.9
	for ts: float in towers:
		var sd := r.side_at(ts); var b := Basis(Vector3(sd.x, 0, sd.y), Vector3.UP, Vector3(-sd.y, 0, sd.x)); var p := r.point(ts, 0.0); p.y = r.height_at(ts)
		var k := Vector3((u + 1.4) / 13.4, (hgt + 1.0) / 46.0, 1.0) # the model's road passes through at its base
		pylons.append(Transform3D(b.scaled_local(k), p + Vector3.DOWN * 0.4))
		for sgn: float in [-1.0, 1.0]: hard.box(Transform3D(b, r.point(ts, (u + 1.4) * sgn, -24.0)), Vector3(2.6, 24.0, 3.4), concrete)
		hard.box(Transform3D(b, p + Vector3.DOWN * 4.2), Vector3(u * 2.0 + 2.0, 2.2, 2.6), concrete, Vector2.ZERO, true)
	# cables sag from tower to tower and run out to the banks
	var stops := [s0]; stops.append_array(towers); stops.append(s1)
	for sgn: float in [-1.0, 1.0]:
		for q in stops.size() - 1:
			var a: float = stops[q]; var b: float = stops[q + 1]
			var ya := hgt if q > 0 else 1.0; var yb := hgt if q < stops.size() - 2 else 1.0
			var m := maxi(roundi((b - a) / 11.0), 2); var prev := Vector3.INF
			for k in m + 1:
				var f := float(k) / m
				var sag := 4.0 * f * (1.0 - f) * (hgt - 2.0) * (0.96 if ya == yb else 0.18)
				var s := lerpf(a, b, f)
				var p := r.point(s, u * sgn, maxf(lerpf(ya, yb, f) - sag, 0.9))
				if prev != Vector3.INF: hard.beam(prev, p, 0.32, 0.32, metal)
				if k > 0 and k < m:
					hard.beam(r.point(s, u * sgn, 0.0), p, 0.1, 0.1, metal.darkened(0.2))
					hard.box(Transform3D(Basis.IDENTITY, p), Vector3(0.45, 0.45, 0.45), glow(accent, 0.85))
				prev = p


# ------------------------------------------------------------------ tunnels
func _arch(half: float) -> Array: # [u, y] from the left foot over the crown to the right foot
	var out := [[-half, -0.4], [-half, 4.3], [-half, 4.9]]
	for q in range(1, 8):
		var a := PI - PI * q / 8.0
		out.append([cos(a) * half, 4.9 + sin(a) * 3.6])
	out.append_array([[half, 4.9], [half, 4.3], [half, -0.4]])
	return out


func _tunnel(r: RoadNet.Road) -> void:
	var n := r.pts.size(); var i := 0
	while i < n:
		if r.mode[i] != RoadNet.BORE: i += 1; continue
		var j := i
		while j < n and r.mode[j] == RoadNet.BORE: j += 1
		var s0 := maxf((i - 1.5) * r.step, r.trim_a); var s1 := minf((j + 0.5) * r.step, r.length - r.trim_b)
		var arch := _arch(r.half()); var prev := []
		var m := roundi((s1 - s0) / r.step)
		for q in m + 1:
			var s := lerpf(s0, s1, float(q) / m); var cur := []
			for a: Array in arch: cur.append(r.point(s, a[0], a[1]))
			if not prev.is_empty():
				for k in cur.size() - 1:
					var c := glow(concrete.lerp(Color(0.5, 0.42, 0.36), 0.4), 0.07) # stands in for bounced light
					if k == 1: c = glow(key, 0.6)
					elif k == cur.size() - 3: c = glow(accent, 0.6)
					elif q % 4 == 0: c = c.darkened(0.45); c.a = 0.97 # ribs, so that speed shows in here
					hard.face(prev[k], prev[k + 1], cur[k + 1], cur[k], c)
				if q % 3 == 1:
					for u: float in [-r.width * 0.25, r.width * 0.25]:
						var t := Transform3D(Basis.looking_at(r.forward(s)), r.point(s, u, 7.4))
						hard.box(t, Vector3(0.9, 0.2, 3.4), glow(Color(1.0, 0.86, 0.66), 0.8), Vector2.ZERO, true)
			prev = cur
		_portal(r, s0, -1.0); _portal(r, s1, 1.0)
		i = j


## A monumental concrete mouth, wide enough to hide where the hillside was cut away.
func _portal(r: RoadNet.Road, s: float, out: float) -> void:
	var W := r.half() + 15.0; var T := 14.0
	var arch := _arch(r.half()); var col := concrete.lightened(0.05)
	var f := func(at: float, u: float, y: float) -> Vector3: return r.point(at, u, 0.0) + Vector3.UP * y
	var F := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, cc: Color) -> void:
		if out < 0.0: hard.face(a, b, c, d, cc)   # listed for someone driving in along +s
		else: hard.face(b, a, d, c, cc)
	var h := r.half()
	F.call(f.call(s, -W, T), f.call(s, -h, T), f.call(s, -h, -4.0), f.call(s, -W, -4.0), col)
	F.call(f.call(s, h, T), f.call(s, W, T), f.call(s, W, -4.0), f.call(s, h, -4.0), col)
	for k in range(1, arch.size() - 2):
		var a: Array = arch[k]; var b: Array = arch[k + 1]
		if absf(a[0] - b[0]) > 0.01: F.call(f.call(s, a[0], T), f.call(s, b[0], T), f.call(s, b[0], b[1]), f.call(s, a[0], a[1]), col)
	for k in arch.size() - 1: # neon hoop standing just proud of the face
		var a: Array = arch[k]; var b: Array = arch[k + 1]
		var ga := 1.0 + 0.7 / h; var so := s + out * 0.25
		F.call(f.call(so, a[0] * ga, a[1] + (0.6 if a[1] > 4.5 else 0.0)), f.call(so, b[0] * ga, b[1] + (0.6 if b[1] > 4.5 else 0.0)), f.call(so, b[0], b[1]), f.call(so, a[0], a[1]), glow(key, 0.8))
	for q in 5: # ribs
		for sgn: float in [-1.0, 1.0]:
			var u := sgn * (h + 2.6 + q * 2.8)
			var t := Transform3D(Basis.looking_at(r.forward(s)), f.call(s + out * 0.5, u, -3.0))
			hard.box(t, Vector3(0.9, T + 3.6, 1.6), col.lightened(0.04))
	var prev := []
	# As deep as the hill was opened up: a gentle slope takes a long roof. Past the mouth it lies just over the ground.
	var deep := 6
	for q in range(6, 40):
		var at := s - out * (q - 1) * 5.6
		if at < r.trim_a or at > r.length - r.trim_b: break
		for k in 9:
			var p: Vector3 = f.call(at, lerpf(-h - 3.0, h + 3.0, k / 8.0), 0.0)
			if land.is_open(p.x, p.z): deep = q + 2; break
	for q in deep:
		var at := s - out * q * 5.6; var top := T
		if q > 5:
			top = 9.2
			for k in 5:
				var p: Vector3 = f.call(at, lerpf(-W, W, k / 4.0), 0.0)
				top = clampf(land.height_at(p.x, p.z) - p.y + 0.3, top, T)
		var cur := [f.call(at, -W, -4.0), f.call(at, -W, top), f.call(at, W, top), f.call(at, W, -4.0)]
		if not prev.is_empty():
			for k in 3: F.call(cur[k], cur[k + 1], prev[k + 1], prev[k], col.darkened(0.15))
		prev = cur


# ------------------------------------------------------------------ level lots beside the road
## Paved patch from the road's edge to a flat pad. rows run away from the road.
func apron(lot: Dictionary) -> void:
	var r: RoadNet.Road = lot.road; var sgn: float = lot.sgn; var hw: float = lot.w * 0.5
	var code: float = lot.get("code", PAVEMENT); var col := Color(code, lot.get("marks", 0.0), 0.5)
	var cols := maxi(int(lot.w / 6.0), 3); var depths := [0.0, minf(5.0, lot.d * 0.25), minf(10.0, lot.d * 0.5), lot.d]
	var grid := []
	for v: float in depths:
		var row := []
		for i in cols + 1:
			var u := lerpf(-hw, hw, float(i) / cols)
			var flat2: Vector2 = lot.front + lot.right * u + lot.back * v
			var flat := Vector3(flat2.x, lot.h, flat2.y)
			# lot.right runs along the road, with its direction on the right-hand side and against it on the left
			var s: float = lot.s + sgn * u
			var edge := r.point(s, sgn * (r.half() - 0.02), _kerb(r)); var sd := r.side_at(s) * sgn
			var k := smoothstep(0.0, float(depths[2]), v)
			row.append((edge + Vector3(sd.x, 0, sd.y) * v).lerp(flat, k))
		grid.append(row)
	for j in grid.size() - 1:
		for i in cols:
			var a: Vector3 = grid[j + 1][i]; var b: Vector3 = grid[j + 1][i + 1]; var c: Vector3 = grid[j][i + 1]; var d: Vector3 = grid[j][i]
			var nn := (c - a).cross(b - a).normalized()
			if nn.y < 0.0: nn = -nn
			# UV is metres from the lot's focus, so the shader can paint a landing circle or parking bays there
			var u0 := lerpf(-hw, hw, float(i) / cols); var u1 := lerpf(-hw, hw, float(i + 1) / cols); var v0: float = depths[j] - lot.focus; var v1: float = depths[j + 1] - lot.focus
			var q := surf.vert(a, nn, col, Vector2(u0, v1), Vector2(99, 99)); surf.vert(b, nn, col, Vector2(u1, v1), Vector2(99, 99))
			surf.vert(c, nn, col, Vector2(u1, v0), Vector2(99, 99)); surf.vert(d, nn, col, Vector2(u0, v0), Vector2(99, 99))
			if (c - a).cross(b - a).y > 0.0: surf.quad(q, q + 1, q + 2, q + 3)
			else: surf.quad(q + 1, q, q + 3, q + 2)
	var skirt: float = lot.get("skirt", 1.8); var last: Array = grid[grid.size() - 1]
	var loop := PackedVector3Array()
	for row: Array in grid: loop.append(row[0])
	for i in range(1, cols + 1): loop.append(last[i])
	for j in range(grid.size() - 2, -1, -1): loop.append(grid[j][cols])
	if float(r.opts.get("fence", 0.0)) == sgn: _lot_rail(lot, loop)
	for i in loop.size() - 1:
		var a := loop[i]; var b := loop[i + 1]; var dn := Vector3.DOWN * skirt
		var c := Vector3(lot.c.x, 0, lot.c.y)
		var nn := (b - a).cross(Vector3.UP)
		if nn.dot(Vector3(a.x, 0, a.z) - c) > 0.0: surf.face(a, b, b + dn, a + dn, Color(CONCRETE, 0, 0.2), Vector2(99, 99))
		else: surf.face(b, a, a + dn, b + dn, Color(CONCRETE, 0, 0.2), Vector2(99, 99))


## The outer part of a landing pad hangs over the edge: close it from below and brace it against the cliff.
func overhang(lot: Dictionary, down: float) -> void:
	var hw: float = lot.w * 0.5
	var at := func(u: float, v: float, y: float) -> Vector3:
		var p: Vector2 = lot.front + lot.right * u + lot.back * v
		return Vector3(p.x, lot.h + y, p.y)
	hard.face(at.call(-hw, 12.0, -down), at.call(hw, 12.0, -down), at.call(hw, lot.d, -down), at.call(-hw, lot.d, -down), concrete.darkened(0.2))
	for q in 5:
		var u := lerpf(-hw + 3.0, hw - 3.0, q / 4.0)
		hard.beam(at.call(u, lot.d - 2.0, -down), at.call(u * 0.7, lot.d - 44.0, -down - 34.0), 1.6, 1.6, metal)
		hard.beam(at.call(u, lot.d - 20.0, -down), at.call(u * 0.7, lot.d - 44.0, -down - 34.0), 1.1, 1.1, metal)
	for sgn: float in [-1.0, 1.0]:
		hard.beam(at.call(hw * sgn, 14.0, -down - 0.4), at.call(hw * sgn, lot.d, -down - 0.4), 0.9, 0.9, glow(key, 0.7))
	hard.beam(at.call(-hw, lot.d, -down - 0.4), at.call(hw, lot.d, -down - 0.4), 0.9, 0.9, glow(key, 0.7))


## Launch ramp: `w` wide, curved up to `h` over `l` metres. t faces the jump (-Z).
func ramp(t: Transform3D, w: float, l: float, h: float) -> void:
	var prev := []; const N := 7
	for i in N + 1:
		var f := float(i) / N; var y := h * f * f * (0.55 + 0.45 * f)
		var c := t.origin - t.basis.z * (l * f) + Vector3.UP * (y + 0.04)
		var cur := [c - t.basis.x * w * 0.5, c + t.basis.x * w * 0.5]
		if i > 0:
			var stripe := i % 2 == 0
			hard.face(cur[0], cur[1], prev[1], prev[0], glow(accent, 0.45) if stripe else Color(0.09, 0.09, 0.11))
			for sd in 2:
				var a: Vector3 = prev[sd]; var b: Vector3 = cur[sd]; var ga := Vector3(a.x, t.origin.y - 2.0, a.z); var gb := Vector3(b.x, t.origin.y - 2.0, b.z)
				if sd == 0: hard.face(b, a, ga, gb, concrete)
				else: hard.face(a, b, gb, ga, concrete)
		prev = cur
	var e0: Vector3 = prev[0]; var e1: Vector3 = prev[1]
	hard.face(e1, e0, Vector3(e0.x, t.origin.y - 2.0, e0.z), Vector3(e1.x, t.origin.y - 2.0, e1.z), concrete)
