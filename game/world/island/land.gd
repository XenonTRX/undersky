class_name IslandLand
extends RefCounted
## The rock itself: coastlines, a height grid that is carved to meet roads and lots, and the hanging underside.
## Island-local space. The grid is 10 m, so anything finer (kerbs, decks, tunnels) is separate geometry on top.

const CELL := 10.0
const SEGS := 256
const SINK := 0.42 ## the ground passes this far under a road, so it never shows through


class Mass:
	var c: Vector2
	var r: float
	var y: float         ## reference height of the top
	var depth: float
	var tab := PackedFloat32Array()
	var rmax := 0.0

	func radius(a: float) -> float:
		var f := fposmod(a / TAU, 1.0) * SEGS
		var i := int(f)
		return lerpf(tab[i % SEGS], tab[(i + 1) % SEGS], f - i)

	## Metres inside the coastline; negative outside.
	func inside(x: float, z: float) -> float:
		var dx := x - c.x; var dz := z - c.y
		var d := sqrt(dx * dx + dz * dz)
		if d > rmax: return rmax - d
		return radius(atan2(dz, dx)) - d


var masses: Array[Mass] = []
var n := 0
var org := 0.0
var natural: Callable
var H := PackedFloat32Array()     ## finished ground
var E := PackedFloat32Array()     ## metres inside the coast
var D := PackedFloat32Array()     ## metres to the nearest road or lot edge (capped at REACH)
var hole := PackedByteArray()     ## cells removed for tunnel mouths
var tint := PackedColorArray()
const REACH := 46.0


## wobble: coast roughness, 0..1. squash: Vector2 stretch of the outline. shape: optional func(angle) -> factor.
func mass(c: Vector2, r: float, y: float, depth: float, seed_value: int, wobble: float = 1.0, shape: Callable = Callable()) -> Mass:
	var m := Mass.new()
	m.c = c; m.r = r; m.y = y; m.depth = depth
	var nz := FastNoiseLite.new(); nz.seed = seed_value; nz.frequency = 0.9; nz.fractal_octaves = 4
	m.tab.resize(SEGS)
	for i in SEGS:
		var a := TAU * i / SEGS
		var q := 1.0 + wobble * 0.13 * nz.get_noise_2d(cos(a) * 1.3, sin(a) * 1.3) + wobble * 0.035 * nz.get_noise_2d(cos(a) * 9.0, sin(a) * 9.0)
		if shape.is_valid(): q *= float(shape.call(a))
		m.tab[i] = r * q
		m.rmax = maxf(m.rmax, m.tab[i])
	masses.append(m)
	return m


func inside(x: float, z: float) -> float:
	var best := -1e9
	for m in masses: best = maxf(best, m.inside(x, z))
	return best


func mass_at(x: float, z: float) -> Mass:
	var best: Mass = null; var bd := -1e9
	for m in masses:
		var d := m.inside(x, z)
		if d > bd: bd = d; best = m
	return best


func allocate(half: float) -> void:
	n = int(ceilf(half * 2.0 / CELL)) + 1
	org = -half
	H.resize(n * n); E.resize(n * n); D.resize(n * n); D.fill(REACH); hole.resize(n * n); tint.resize(n * n)


## Fills the grid from the natural surface, then lets roads and level lots push it into place.
## lots: Array of {t: Transform2D-like origin/axes, ...} see IslandSites.Lot
func carve(net: RoadNet, lots: Array) -> void:
	var nn := n * n
	var tw := PackedFloat32Array(); tw.resize(nn)      # summed inverse-distance weight
	var th := PackedFloat32Array(); th.resize(nn)      # weighted road height
	var pull := PackedFloat32Array(); pull.resize(nn)  # 0 natural .. 1 road level
	var cap := PackedFloat32Array(); cap.resize(nn); cap.fill(1e9)
	var floor_h := PackedFloat32Array(); floor_h.resize(nn); floor_h.fill(-1e9)
	for iz in n:
		var z := org + iz * CELL
		for ix in n:
			var x := org + ix * CELL
			var i := iz * n + ix
			var e := inside(x, z)
			E[i] = e
			H[i] = natural.call(x, z) if e > -CELL * 2.5 else 0.0
	for r in net.roads:
		var blend: float = r.opts.get("blend", RoadNet.KINDS[r.kind].blend)
		var half := r.half(); var reach := maxf(half + blend, half + CELL * 1.5)
		for s in range(0, r.pts.size() - 1, 2):
			var a := r.pts[s]; var b := r.pts[s + 2]
			var ab := b - a; var l2 := ab.length_squared(); var rt := Vector2(-ab.y, ab.x) / sqrt(l2)
			var ha := r.h[s]; var hb := r.h[s + 2]; var bk := r.bank[s + 1]
			var md := r.mode[s + 1]
			var x0 := maxi(int((minf(a.x, b.x) - reach - org) / CELL), 0); var x1 := mini(int((maxf(a.x, b.x) + reach - org) / CELL) + 1, n - 1)
			var z0 := maxi(int((minf(a.y, b.y) - reach - org) / CELL), 0); var z1 := mini(int((maxf(a.y, b.y) + reach - org) / CELL) + 1, n - 1)
			for iz in range(z0, z1 + 1):
				var pz := org + iz * CELL - a.y
				for ix in range(x0, x1 + 1):
					var px := org + ix * CELL - a.x
					var t := clampf((px * ab.x + pz * ab.y) / l2, 0.0, 1.0)
					var ox := px - ab.x * t; var oz := pz - ab.y * t
					var d := sqrt(ox * ox + oz * oz) - half
					if d > reach - half: continue
					var i := iz * n + ix
					if d < D[i]: D[i] = d
					var y := ha + (hb - ha) * t + clampf(px * rt.x + pz * rt.y, -half, half) * bk
					if md == RoadNet.GROUND:
						var q := maxf(d, 0.0) + 1.0
						var w := 1.0 / (q * q * q)
						tw[i] += w; th[i] += w * y
						var f := 1.0 - maxf(d - 3.0, 0.0) / (blend - 3.0)
						if f > pull[i]: pull[i] = f
						if d < CELL * 1.45 and y < cap[i]: cap[i] = y
					elif md == RoadNet.AIR:
						if d < CELL and y - 2.6 < cap[i]: cap[i] = y - 2.6
					elif d < CELL * 1.6 and y + 10.6 > floor_h[i]: floor_h[i] = y + 10.6
	for lot: Dictionary in lots:
		var hx: float = lot.w * 0.5; var hz: float = lot.d * 0.5
		var c: Vector2 = lot.c; var rt: Vector2 = lot.right; var bk: Vector2 = lot.back
		var rr := Vector2(hx, hz).length() + 24.0
		for iz in range(maxi(int((c.y - rr - org) / CELL), 0), mini(int((c.y + rr - org) / CELL) + 1, n - 1) + 1):
			for ix in range(maxi(int((c.x - rr - org) / CELL), 0), mini(int((c.x + rr - org) / CELL) + 1, n - 1) + 1):
				var p := Vector2(org + ix * CELL, org + iz * CELL) - c
				var u := absf(p.dot(rt)) - hx; var v := absf(p.dot(bk)) - hz
				var d := maxf(u, v) if u < 0.0 or v < 0.0 else sqrt(u * u + v * v)
				if d > 24.0: continue
				var i := iz * n + ix
				var q := maxf(d, 0.0) + 1.0
				var w := 1.4 / (q * q * q)
				tw[i] += w; th[i] += w * float(lot.h)
				pull[i] = maxf(pull[i], 1.0 - maxf(d - 3.0, 0.0) / 21.0)
				if d < CELL * 1.45: cap[i] = minf(cap[i], maxf(lot.h, float(lot.low)) if d > 0.5 else float(lot.low))
				D[i] = minf(D[i], d)
	for i in nn:
		if E[i] <= -CELL * 2.5: continue
		var h := H[i]
		if tw[i] > 0.0:
			var f := clampf(pull[i], 0.0, 1.0)
			h = lerpf(h, th[i] / tw[i] - SINK, f * f * (3.0 - 2.0 * f))
		if h < floor_h[i]: h = floor_h[i]
		if h > cap[i] - SINK: h = cap[i] - SINK
		H[i] = h
	_open_tunnels(net)


## Cells whose slope would cut across a tunnel's opening are left out; the portal block covers the gap.
func _open_tunnels(net: RoadNet) -> void:
	for r in net.roads:
		if not r.mode.has(RoadNet.BORE): continue
		for s in r.pts.size():
			if not (r.mode[s] == RoadNet.BORE or r.mode[maxi(s - 3, 0)] == RoadNet.BORE or r.mode[mini(s + 3, r.pts.size() - 1)] == RoadNet.BORE): continue
			var half := r.half() + 1.0
			for q in range(-3, 4):
				var p := r.pts[s] + r.side[s] * half * q / 3.0
				var ix := int((p.x - org) / CELL); var iz := int((p.y - org) / CELL)
				if ix < 0 or iz < 0 or ix >= n - 1 or iz >= n - 1: continue
				var i := iz * n + ix
				var lo := minf(minf(H[i], H[i + 1]), minf(H[i + n], H[i + n + 1])); var hi := maxf(maxf(H[i], H[i + 1]), maxf(H[i + n], H[i + n + 1]))
				if lo < r.h[s] + 9.0 and hi > r.h[s] + 0.2: hole[i] = 1


## Turns the steep far bank below a jump into a ramp, from distance a0 to a1 beyond the lip, so that a car which falls
## short lands in front of a slope it can drive up.
func bank(lip: Vector3, dir: Vector2, a0: float, a1: float) -> void:
	const W := 13.0
	var o := Vector2(lip.x, lip.z); var foot := o + dir * a0; var head := o + dir * a1
	var y0 := height_at(foot.x, foot.y); var y1 := height_at(head.x, head.y)
	for iz in n:
		for ix in n:
			var p := Vector2(org + ix * CELL, org + iz * CELL) - o
			var a := p.dot(dir); var off := maxf(absf(p.dot(dir.orthogonal())) - W, 0.0)
			if a < a0 or a > a1 + CELL or off > 24.0: continue
			H[iz * n + ix] = maxf(H[iz * n + ix], lerpf(y0, y1, minf((a - a0) / (a1 - a0), 1.0)) - off * 0.7)


## True where the ground was taken away for a tunnel.
func is_open(x: float, z: float) -> bool:
	var ix := int((x - org) / CELL); var iz := int((z - org) / CELL)
	return ix >= 0 and iz >= 0 and ix < n - 1 and iz < n - 1 and hole[iz * n + ix] == 1


func height_at(x: float, z: float) -> float:
	var fx := clampf((x - org) / CELL, 0.0, n - 1.001); var fz := clampf((z - org) / CELL, 0.0, n - 1.001)
	var ix := int(fx); var iz := int(fz); fx -= ix; fz -= iz
	var i := iz * n + ix
	# same split as the mesh: diagonal from +x to +z
	if fx + fz <= 1.0: return H[i] + (H[i + 1] - H[i]) * fx + (H[i + n] - H[i]) * fz
	return H[i + n + 1] + (H[i + n] - H[i + n + 1]) * (1.0 - fx) + (H[i + 1] - H[i + n + 1]) * (1.0 - fz)


func clear_at(x: float, z: float) -> float:
	var ix := clampi(roundi((x - org) / CELL), 0, n - 1); var iz := clampi(roundi((z - org) / CELL), 0, n - 1)
	return D[iz * n + ix]


func slope_at(x: float, z: float) -> float:
	return Vector2(height_at(x + 6, z) - height_at(x - 6, z), height_at(x, z + 6) - height_at(x, z - 6)).length() / 12.0


## step 1 = playable surface, larger = distant version. color: func(x, z, h, slope, road_distance) -> Color
func surface(step: int, color: Callable) -> MeshBuf:
	var b := MeshBuf.new()
	var map := PackedInt32Array(); map.resize(n * n); map.fill(-1)
	for iz in range(0, n - step, step):
		for ix in range(0, n - step, step):
			var i := iz * n + ix
			var k := [i, i + step, i + step * n + step, i + step * n]
			if E[k[0]] <= 0.0 and E[k[1]] <= 0.0 and E[k[2]] <= 0.0 and E[k[3]] <= 0.0: continue
			if step == 1 and hole[i]: continue
			for q: int in k:
				if map[q] < 0: map[q] = _corner(b, q, step, color)
			b.idx.append(map[k[0]]); b.idx.append(map[k[1]]); b.idx.append(map[k[3]])
			b.idx.append(map[k[1]]); b.idx.append(map[k[2]]); b.idx.append(map[k[3]])
	return b


func _corner(b: MeshBuf, i: int, step: int, color: Callable) -> int:
	var ix := i % n; var iz := i / n
	var x := org + ix * CELL; var z := org + iz * CELL
	var h := H[i]
	var xa := H[iz * n + maxi(ix - step, 0)]; var xb := H[iz * n + mini(ix + step, n - 1)]
	var za := H[maxi(iz - step, 0) * n + ix]; var zb := H[mini(iz + step, n - 1) * n + ix]
	var nn := Vector3(xa - xb, 2.0 * step * CELL, za - zb).normalized()
	if E[i] < 0.0: # pull the ragged grid edge onto the coastline
		var m := mass_at(x, z)
		var v := Vector2(x, z) - m.c
		v = v.normalized() * m.radius(v.angle())
		x = m.c.x + v.x; z = m.c.y + v.y
		nn = Vector3.UP
		h = _coast_height(x, z, h)
	return b.vert(Vector3(x, h, z), nn, color.call(x, z, h, 1.0 - nn.y, D[i]), Vector2(x, z), Vector2(E[i], 0))


func _coast_height(x: float, z: float, fallback: float) -> float:
	var ix := clampi(int((x - org) / CELL), 0, n - 2); var iz := clampi(int((z - org) / CELL), 0, n - 2)
	var i := iz * n + ix
	var sum := 0.0; var w := 0.0
	for k: int in [i, i + 1, i + n, i + n + 1]:
		if E[k] > -CELL * 2.5: sum += H[k]; w += 1.0
	return sum / w if w > 0.0 else fallback


## Cliff, overhang and a hanging root of rock below each land mass. UV2.x = 0 at the rim .. 1 at the tip.
func underside(b: MeshBuf, m: Mass, seed_value: int, segs: int = 96, rings: int = 18, cap: bool = false) -> void:
	var nz := FastNoiseLite.new(); nz.seed = seed_value; nz.frequency = 0.0062 * clampf(500.0 / m.r, 0.6, 5.0); nz.fractal_octaves = 3
	var first := b.v.size()
	for q in rings + 1:
		var t := float(q) / rings
		for s in segs + 1:
			var a := TAU * (s % segs) / segs
			var dir := Vector2.from_angle(a)
			var rim := m.radius(a)
			var top := m.y
			if not cap:
				var e := m.c + dir * (rim - 5.0)
				top = height_at(e.x, e.y)
			var rr: float; var y: float
			if q == 0: rr = rim - 6.0; y = top - 0.7
			elif q == 1: rr = rim + 1.5; y = top - 0.9
			elif q == 2: rr = rim + 5.0; y = top - minf(9.0, m.depth * 0.05)
			else:
				var k := float(q - 2) / (rings - 2)
				# a cliff band, then steps that narrow to a few hanging roots
				rr = rim * (1.0 - 0.16 * k - 0.84 * pow(k, 1.7)) + 5.0 * (1.0 - k)
				y = lerpf(top - 9.0, m.y - m.depth, pow(k, 0.82))
				var p := Vector3(dir.x * rr, y * 1.3, dir.y * rr)
				var w := nz.get_noise_3dv(p + Vector3(m.c.x, 0, m.c.y))
				rr *= 1.0 + 0.42 * w * smoothstep(0.0, 0.3, k)
				y += m.depth * 0.34 * nz.get_noise_2d(cos(a) * m.r * 0.6 + m.c.x, sin(a) * m.r * 0.6 + 900.0) * k * (1.0 - 0.3 * k)
			b.vert(Vector3(m.c.x + dir.x * rr, y, m.c.y + dir.y * rr), Vector3(dir.x, -0.5, dir.y).normalized(), Color(1, 1, 1), Vector2(a * m.r, y), Vector2(t, 0))
	for q in rings:
		for s in segs:
			var i := first + q * (segs + 1) + s
			b.quad(i + 1, i, i + segs + 1, i + segs + 2)
	if cap: # a stray rock: close the top with a low dome
		var o := b.v.size()
		b.vert(Vector3(m.c.x, m.y + m.r * 0.16, m.c.y), Vector3.UP, Color(0, 1, 1))
		for q in [0.55, 1.0]:
			for s in segs + 1:
				var a := TAU * (s % segs) / segs
				var rr: float = m.radius(a) * q
				var y := m.y + (m.r * (0.1 + 0.05 * nz.get_noise_2d(cos(a) * 300.0, sin(a) * 300.0)) if q < 1.0 else -0.3)
				b.vert(Vector3(m.c.x + cos(a) * rr, y, m.c.y + sin(a) * rr), Vector3.UP, Color(0, 1, 1))
		for s in segs:
			b.idx.append(o); b.idx.append(o + 1 + s); b.idx.append(o + 2 + s)
			b.quad(o + 1 + s, o + segs + 2 + s, o + segs + 3 + s, o + 2 + s)
