class_name IslandSites
extends RefCounted
## Level lots beside roads for landing pads and every gameplay place. A plan asks for a kind near a spot;
## this finds the closest stretch of road where the lot fits, so layouts can change without breaking places.

## w along the road, d away from it, focus = distance from the road's edge to the point of interest.
const LOTS := {
	&"pad": {w = 54.0, d = 84.0, focus = 56.0, slope = 0.035},
	&"garage": {w = 26.0, d = 27.0, focus = 8.0, slope = 0.06},
	&"jobs": {w = 22.0, d = 24.0, focus = 7.0, slope = 0.07},
	&"race_start": {w = 18.0, d = 11.0, focus = 5.0, slope = 0.07},
	&"hideout": {w = 24.0, d = 26.0, focus = 14.0, slope = 0.09},
	&"police": {w = 44.0, d = 38.0, focus = 9.0, slope = 0.06},
	&"vault": {w = 38.0, d = 38.0, focus = 10.0, slope = 0.06},
	&"terminal": {w = 12.0, d = 11.0, focus = 5.0, slope = 0.09},
	&"stash": {w = 13.0, d = 15.0, focus = 8.0, slope = 0.1},
	&"truck_depot": {w = 56.0, d = 46.0, focus = 14.0, slope = 0.05},
	&"plaza": {w = 40.0, d = 34.0, focus = 17.0, slope = 0.07},
}

var net: RoadNet
var land: IslandLand
var lots: Array[Dictionary] = []
var keep_clear: Array[Dictionary] = [] ## landing strips and landmark ground no lot may take
var missing: PackedStringArray = []


func _init(n: RoadNet, l: IslandLand) -> void:
	net = n; land = l


## opts: kinds (road kinds), reach, out (true = must face off the island), slope, w, d
func place(kind: StringName, near: Vector2, opts: Dictionary = {}) -> Dictionary:
	var L: Dictionary = LOTS[kind]
	var w: float = opts.get("w", L.w); var d: float = opts.get("d", L.d)
	var kinds: Array = opts.get("kinds", [&"street", &"alley", &"dirt", &"highway"])
	var reach: float = opts.get("reach", 320.0); var slope: float = opts.get("slope", L.slope)
	var cands := []
	for r in net.roads:
		if r.ghost or not (r.kind in kinds): continue
		var lo := r.trim_a + w * 0.5 + 3.0; var hi := r.length - r.trim_b - w * 0.5 - 3.0
		var s := lo
		while s <= hi:
			var dd := r.at(s).distance_to(near)
			if dd < reach: cands.append([dd, r.id, s])
			s += 11.0
	cands.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else (a[1] < b[1] if a[1] != b[1] else a[2] < b[2]))
	for c: Array in cands:
		var r := net.roads[c[1]]; var s: float = c[2]
		if absf(r.height_at(s + w * 0.5) - r.height_at(s - w * 0.5)) > slope * w: continue
		if r.mode_at(s - w * 0.5) != RoadNet.GROUND or r.mode_at(s) != RoadNet.GROUND or r.mode_at(s + w * 0.5) != RoadNet.GROUND: continue
		var prefer := signf((near - r.at(s)).dot(r.side_at(s)))
		if prefer == 0.0: prefer = 1.0
		for sgn: float in [prefer, -prefer]:
			var lot := _try(r, s, sgn, w, d, kind, opts)
			if lot.is_empty(): continue
			lot.focus = opts.get("focus", L.focus)
			lots.append(lot)
			if lot.has("clear"): keep_clear.append(lot.clear)
			return lot
	missing.append("%s near %s" % [kind, near])
	return {}


func _try(r: RoadNet.Road, s: float, sgn: float, w: float, d: float, kind: StringName, opts: Dictionary) -> Dictionary:
	var side := r.side_at(s) * sgn; var right := Vector2(side.y, -side.x)
	var front := r.at(s) + side * r.half(); var c := front + side * d * 0.5
	var pad := kind == &"pad"
	if opts.get("out", pad):
		# clear air ahead of the nose: the coast has to come soon and nothing may rise beyond it
		if side.dot(front - land.mass_at(front.x, front.y).c) <= 0.0: return {}
		var tip := front + side * (d + 25.0)
		if land.inside(tip.x, tip.y) > 60.0: return {}
		for q in range(1, 6):
			var p := front + side * (d + 60.0 * q)
			if land.inside(p.x, p.y) > 0.0: return {}
	# the edge of a curving road pulls away from a straight lot front; refuse when it bows too far
	for e: float in [-0.5, 0.5]:
		if absf((r.at(s + e * w) - r.at(s)).dot(side)) > 3.6: return {}
	for v: float in [0.12, 0.4, 0.7, 1.0]:
		for u: float in [-0.5, -0.17, 0.17, 0.5]:
			var p := front + side * d * v + right * w * u
			if land.inside(p.x, p.y) < (-1e9 if pad and v > 0.35 else 9.0): return {}
			var need := 3.0 if v > 0.2 else -1.0
			if net.clearance(p) < need: return {}
	var lot := {kind = kind, road = r, s = s, sgn = sgn, w = w, d = d, c = c, front = front, right = right, back = side}
	for o in lots:
		if overlap(lot, o, 3.0): return {}
	for o in keep_clear:
		if overlap(lot, o, 1.0): return {}
	if opts.get("out", pad): # the glide path over what is left of the shore
		lot.clear = {c = front + side * (d + 55.0), right = right, back = side, w = w - 8.0, d = 110.0}
		for o in lots:
			if overlap(lot.clear, o, 1.0): return {}
	lot.h = r.height_at(s, sgn * r.half()) + RoadNet.KERB
	lot.low = minf(lot.h, minf(r.height_at(s - w * 0.5, sgn * r.half()), r.height_at(s + w * 0.5, sgn * r.half())))
	return lot


## Separating-axis test between two rectangles given as {c, right, back, w, d}.
static func overlap(a: Dictionary, b: Dictionary, gap: float = 0.0) -> bool:
	var dv: Vector2 = b.c - a.c
	var ra := Vector2(a.w, a.d).length() * 0.5; var rb := Vector2(b.w, b.d).length() * 0.5
	if dv.length() > ra + rb + gap: return false
	for ax: Vector2 in [a.right, a.back, b.right, b.back]:
		var ea: float = absf(ax.dot(a.right)) * a.w * 0.5 + absf(ax.dot(a.back)) * a.d * 0.5
		var eb: float = absf(ax.dot(b.right)) * b.w * 0.5 + absf(ax.dot(b.back)) * b.d * 0.5
		if absf(dv.dot(ax)) >= ea + eb + gap: return false
	return true


## Transform at the lot's focus (or at v metres from the road), -Z facing the road.
static func xform(lot: Dictionary, v: float = -1.0, u: float = 0.0) -> Transform3D:
	var p: Vector2 = lot.front + lot.back * (lot.focus if v < 0.0 else v) + lot.right * u
	var z := Vector3(lot.back.x, 0, lot.back.y)
	return Transform3D(Basis(Vector3.UP.cross(z), Vector3.UP, z), Vector3(p.x, lot.h, p.y))
