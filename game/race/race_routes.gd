class_name RaceRoutes
extends RefCounted
## Finds roads worth racing on. Throws a few hundred loops and dashes at an island's RoadGraph, throws the dull ones
## away and hands each event in RaceBook the one that suits it best. Deterministic, and it only reads, so it runs on a
## worker thread. Nothing here knows any island by name.

const RUNUP := 44.0            ## road kept behind a sprint's start line for the grid
const RUNOFF := 90.0           ## ... and past its finish for the brakes
const JUMP_REACH := 330.0      ## furthest a jump's landing can be from its run-up
const RAMP := 60.0             ## a jump point sits this far before the lip ...
const RAMP_UP := 4.0           ## ... which is about this much higher
const RAMP_PITCH := 0.15


## One direction of one road (or a jump, which has only one).
class Way:
	var id: int
	var back := -1             ## the same road the other way
	var from: int
	var to: int
	var pts: PackedVector3Array
	var width: float
	var kind: StringName
	var length := 0.0
	var head: Vector2          ## heading leaving `from`
	var tail: Vector2          ## heading arriving at `to`
	var turn := 0.0            ## total heading change along it, radians
	var tight := 0.0           ## metres of it bending harder than 60 m radius
	var lip := -1              ## jumps: index of the last point with road under it
	var fly := 0.0             ## jumps: speed that carries a car to the middle of the far side
	var next: Array[Way] = []
	var angle: PackedFloat32Array = [] ## turn onto each of next, + = left


var graph: RoadGraph
var def: Dictionary
var origin := Vector3.ZERO
var poi: Dictionary
var ways: Array[Way] = []
var from_node: Dictionary = {}
var rng := RandomNumberGenerator.new()
var spots: Array = []          ## [position, kind] of everything worth driving past
var tried := 0
var kept := 0
var cancelled := false         ## set from the main thread: give up at the next opportunity


## Copies what it needs from the island on the main thread; choose() may then run anywhere.
func _init(isl: Island) -> void:
	graph = isl.roads; def = isl.def; origin = isl.position; poi = isl.poi.duplicate(true)
	for kind: StringName in poi:
		if kind in [&"race_start", &"stash", &"terminal"]: continue
		for t: Transform3D in poi[kind]: spots.append([t.origin, kind])
	for p in isl.pads: spots.append([origin + p.position, &"pad"])


func _survey() -> void:
	for e in graph.edges:
		if e.points.size() < 2 or e.length < 8.0: continue
		var a := _way(e.a, e.b, e.points, e.width, e.kind)
		var rev := e.points.duplicate(); rev.reverse()
		var b := _way(e.b, e.a, rev, e.width, e.kind)
		a.back = b.id; b.back = a.id
	_add_jumps()
	for w in ways:
		for o: Way in from_node.get(w.to, []):
			if o.id == w.back: continue
			var a := w.tail.angle_to(o.head)
			if absf(a) > 2.1: continue
			w.next.append(o); w.angle.append(-a) # Vector2 is x,z: clockwise seen from above is positive there


func _way(a: int, b: int, pts: PackedVector3Array, width: float, kind: StringName) -> Way:
	var w := Way.new()
	w.id = ways.size(); w.from = a; w.to = b; w.pts = pts; w.width = width; w.kind = kind
	for i in pts.size() - 1: w.length += pts[i].distance_to(pts[i + 1])
	var m := mini(2, pts.size() - 1)
	w.head = _flat(pts[m] - pts[0]).normalized(); w.tail = _flat(pts[-1] - pts[-1 - m]).normalized()
	for i in range(1, pts.size() - 1):
		var p := _flat(pts[i] - pts[i - 1]); var q := _flat(pts[i + 1] - pts[i])
		var d := absf(p.angle_to(q))
		w.turn += d
		if d / maxf(q.length(), 1.0) > 1.0 / 60.0: w.tight += q.length()
	ways.append(w)
	if not from_node.has(a): from_node[a] = []
	from_node[a].append(w)
	return w


static func _flat(v: Vector3) -> Vector2: return Vector2(v.x, v.z)


## Jumps are left out of the road graph. When one points at another piece of road, racers may use it.
func _add_jumps() -> void:
	for t: Transform3D in poi.get(&"jump", []):
		var dir := _flat(-t.basis.z).normalized(); var at := _flat(t.origin)
		var start := -1; var ds := 1e9; var land := -1; var dl := JUMP_REACH
		for i in graph.nodes.size():
			var to := _flat(graph.nodes[i]) - at
			var along := to.dot(dir); var off := absf(to.cross(dir))
			if along <= 25.0 and off < 14.0 and to.length() < 260.0 and to.length() < ds: start = i; ds = to.length()
			if along > 60.0 and off < along * 0.12 and to.length() < dl and absf(graph.nodes[i].y - t.origin.y) < 60.0: land = i; dl = to.length()
		if start < 0 or land < 0 or start == land: continue
		var a := graph.nodes[start]; var b := graph.nodes[land]
		var lip := t.origin + Vector3(dir.x, 0, dir.y) * RAMP + Vector3.UP * RAMP_UP
		if _flat(b - lip).length() < 50.0: continue
		var pts := PackedVector3Array([a])
		for leg: Array in [[a, t.origin], [t.origin, lip], [lip, b]]:
			var from: Vector3 = leg[0]; var to: Vector3 = leg[1]
			var count := maxi(int(from.distance_to(to) / 10.0), 1)
			if from.distance_to(to) > 3.0: for i in range(1, count + 1): pts.append(from.lerp(to, float(i) / count))
		var w := _way(start, land, pts, 10.0, &"jump")
		for i in pts.size(): if pts[i].is_equal_approx(lip): w.lip = i
		# Nobody tells us where the far side begins, so aim for halfway to where it joins its road.
		var d := _flat(b - lip).length() * 0.55
		var fall := maxf(d * RAMP_PITCH + (lip.y - lerpf(lip.y, b.y, 0.55)), 3.0)
		w.fly = sqrt(Tuning.CAR_GRAVITY * d * d * (1.0 + RAMP_PITCH * RAMP_PITCH) / (2.0 * fall))


# ------------------------------------------------------------------ searching
## Cheapest chain of ways from `start` (included) that ends by arriving at node `goal`; [] if there is none.
## cost holds a multiplier per way, below zero = closed. shut holds nodes that may not be passed through.
func _path(start: Way, goal: int, cost: PackedFloat32Array, shut: Dictionary, last: Way = null) -> Array[Way]:
	var out: Array[Way] = []
	var dist := {start.id: 0.0}; var came := {}; var done := {}
	var heap: Array = [[0.0, start.id]]
	while not heap.is_empty():
		var top: Array = heap[0]
		var tail: Array = heap.pop_back()
		if not heap.is_empty():
			var i := 0; var size := heap.size()
			while true:
				var c := i * 2 + 1
				if c >= size: break
				if c + 1 < size and heap[c + 1][0] < heap[c][0]: c += 1
				if heap[c][0] >= tail[0]: break
				heap[i] = heap[c]; i = c
			heap[i] = tail
		var id: int = top[1]
		if done.has(id): continue
		done[id] = true
		var w := ways[id]
		if w.to == goal and (last == null or w.next.has(last)):
			while true:
				out.append(ways[id])
				if not came.has(id): break
				id = came[id]
			out.reverse()
			return out
		if id != start.id and shut.has(w.to): continue
		for k in w.next.size():
			var o := w.next[k]
			var m := cost[o.id]
			if m < 0.0 or done.has(o.id): continue
			var d: float = top[0] + o.length * m + 40.0 * maxf(absf(w.angle[k]) - 1.2, 0.0)
			if d < dist.get(o.id, 1e12):
				dist[o.id] = d; came[o.id] = id
				var i := heap.size(); heap.append(null)
				while i > 0 and heap[(i - 1) >> 1][0] > d:
					heap[i] = heap[(i - 1) >> 1]; i = (i - 1) >> 1
				heap[i] = [d, o.id]
	return out


func _node_near(p: Vector2, shut: Dictionary) -> int:
	var best := -1; var bd := 1e12
	for i: int in from_node:
		if shut.has(i): continue
		var d := _flat(graph.nodes[i]).distance_squared_to(p)
		if d < bd: bd = d; best = i
	return best


func _random_cost(spec: Dictionary) -> PackedFloat32Array:
	var like: Dictionary = spec.get("like", {})
	var out := PackedFloat32Array(); out.resize(ways.size())
	for w in ways:
		var m := rng.randf_range(0.5, 1.9)
		if w.kind == &"jump":
			out[w.id] = 0.4 if like.has(&"jumps") else -1.0
			continue
		if w.width < 10.0: m *= 1.5
		if like.has(w.kind): m *= clampf(1.0 - float(like[w.kind]) * 0.25, 0.3, 3.0)
		out[w.id] = m
	return out


## A ring thrown over the map and pulled tight onto the roads, starting along `first`.
func _loop(first: Way, spec: Dictionary) -> Array[Way]:
	var none: Array[Way] = []
	var want := rng.randf_range(spec.len[0], spec.len[1])
	var rad := want / TAU * rng.randf_range(0.7, 1.05)
	var p0 := _flat(first.pts[-1]); var hand := 1.0 if rng.randf() < 0.5 else -1.0
	var mid := p0 + Vector2(-first.tail.y, first.tail.x) * hand * rad
	var cost := _random_cost(spec)
	var path: Array[Way] = [first]
	var shut := {first.from: true, first.to: true}
	var stops := 2 if rng.randf() < 0.6 else 1
	for i in stops + 1:
		var home := i == stops
		var ang := hand * TAU * (i + 1) / (stops + 1) + rng.randf_range(-0.4, 0.4)
		var goal := first.from if home else _node_near(mid + (p0 - mid).rotated(ang) * rng.randf_range(0.75, 1.25), shut)
		if goal < 0: return none
		var walls := shut.duplicate(); walls.erase(goal)
		var leg := _path(path[-1], goal, cost, walls, first if home else null)
		if leg.size() < 2: return none
		for k in range(1, leg.size()):
			path.append(leg[k]); shut[leg[k].to] = true
	return path


## Across town by way of somewhere interesting, never crossing itself.
func _dash(first: Way, spec: Dictionary) -> Array[Way]:
	var none: Array[Way] = []
	var want := rng.randf_range(spec.len[0], spec.len[1])
	var p0 := _flat(first.pts[-1])
	var cost := _random_cost(spec)
	var dir := rng.randf() * TAU
	var far := p0 + Vector2.from_angle(dir) * want * rng.randf_range(0.35, 0.8)
	var via := p0.lerp(far, rng.randf_range(0.3, 0.7)) + Vector2.from_angle(dir + PI * 0.5) * want * rng.randf_range(-0.35, 0.35)
	var shut := {first.from: true, first.to: true}
	var path: Array[Way] = [first]
	for p: Vector2 in ([via, far] if rng.randf() < 0.7 else [far]):
		var goal := _node_near(p, shut)
		if goal < 0: return none
		var walls := shut.duplicate(); walls.erase(goal)
		var leg := _path(path[-1], goal, cost, walls)
		if leg.size() < 2: return none
		for k in range(1, leg.size()):
			path.append(leg[k]); shut[leg[k].to] = true
	return path


# ------------------------------------------------------------------ judging
## How good a race would this be? -INF = not one at all. s0 = metres along the first way where the start line is.
func _judge(path: Array[Way], s0: float, spec: Dictionary, used: Dictionary) -> float:
	var loop: bool = spec.loop
	var like: Dictionary = spec.get("like", {})
	var run := 0.0; var wide := 0.0; var bends := 0.0; var tight := 0.0
	var low := INF; var high := -INF; var straight := 0.0; var longest := 0.0
	var corners := 0; var sharp := 0; var again := 0.0; var jumps := 0; var score_off := 0.0
	var climb := 0.0
	var kinds := {}
	var seen := {}
	for i in path.size():
		var w := path[i]
		var l := w.length - (s0 if i == 0 and not loop else 0.0)
		climb += ((w.pts[0].y + w.pts[-1].y) * 0.5 - origin.y) * l
		run += l; wide += w.width * l; bends += w.turn; tight += w.tight
		kinds[w.kind] = float(kinds.get(w.kind, 0.0)) + l
		again += l * float(used.get(mini(w.id, w.back) if w.back >= 0 else w.id, 0.0))
		if w.kind == &"jump":
			jumps += 1
			# cars need road to stop on once they are down again
			var o2 := path[(i + 1) % path.size()] if loop or i < path.size() - 1 else null
			if o2 == null or absf(w.tail.angle_to(o2.head)) > 0.5: return -INF
			if o2.length < 70.0: score_off += 1.5
		low = minf(low, minf(w.pts[0].y, w.pts[-1].y)); high = maxf(high, maxf(w.pts[0].y, w.pts[-1].y))
		if w.turn / maxf(w.length, 1.0) > 1.0 / 260.0: straight = 0.0
		else: straight += l
		longest = maxf(longest, straight)
		var o := path[(i + 1) % path.size()] if loop or i < path.size() - 1 else null
		if o:
			var a := absf(w.tail.angle_to(o.head))
			if a > 0.6: corners += 1; straight = 0.0; bends += a
			if a > 1.85: sharp += 1
		var stride := maxi(int(35.0 / 10.0), 1)
		for k in range(0, w.pts.size(), stride):
			for q in spots.size():
				if not seen.has(q) and (spots[q][0] as Vector3).distance_squared_to(w.pts[k]) < 48.0 * 48.0: seen[q] = true
	var want: Array = spec.len
	if path[-1].kind == &"jump" or path[0].kind == &"jump": return -INF
	if run < want[0] * 0.8 or run > want[1] * 1.25: return -INF
	var km := run / 1000.0
	var score := -score_off
	score -= maxf(want[0] - run, 0.0) / want[0] * 5.0 + maxf(run - want[1], 0.0) / want[1] * 5.0
	# flow: enough bends to steer all the time, few of them right angles, hardly any that double back
	var winding := bends / km
	var ideal: float = spec.get("winding", 5.0)
	if winding < ideal * 0.22: return -INF     # a ruler, not a race
	score -= absf(log(winding / ideal)) * 1.6
	score -= maxf(corners / km - float(spec.get("corners", 4.0)), 0.0) * 0.5
	score -= sharp * 0.9
	score -= maxf(longest / run - 0.22, 0.0) * 4.0
	# variety: fast sweepers next to tight stuff
	var share := clampf(tight / run, 0.0, 1.0)
	score += 1.2 * (1.0 - absf(share - 0.3) / 0.7)
	score += minf(kinds.size() - 1, 3) * 0.35
	score += minf((high - low) / 35.0, 1.5) * 0.8
	score += minf(seen.size(), 7) * 0.16
	score += clampf((wide / run - 11.0) * 0.12, -0.8, 0.6)
	score -= again / run * (0.8 if spec.get("share", false) else 4.5)
	for k: Variant in like:
		match k:
			&"drop": score += float(like[k]) * clampf((path[0].pts[0].y - path[-1].pts[-1].y) / 60.0, -2.0, 4.0)
			&"jumps": score += float(like[k]) * minf(jumps, 2)
			&"outer": score += float(like[k]) * _outer(path)
			&"inner": score -= float(like[k]) * _outer(path)
			&"high": score += float(like[k]) * clampf(climb / run / 40.0, -1.0, 2.0)
			&"low": score -= float(like[k]) * clampf(climb / run / 25.0, -1.5, 1.5)
			&"twist": score += float(like[k]) * share * 2.0
			_:
				if spots.any(func(x: Array) -> bool: return x[1] == k):
					for q: int in seen: score += float(like[k]) * (0.5 if spots[q][1] == k else 0.0)
				else: score += float(like[k]) * float(kinds.get(k, 0.0)) / run * 2.0
	return score


## 0 in the middle of the island .. 1 along its rim.
func _outer(path: Array[Way]) -> float:
	var o := _flat(origin); var sum := 0.0; var l := 0.0
	for w in path:
		sum += (_flat(w.pts[w.pts.size() / 2]) - o).length() * w.length; l += w.length
	return clampf(sum / l / float(def.radius), 0.0, 1.0)


# ------------------------------------------------------------------ choosing
## Gives every spec a place to start and a route: [{spec, start: Transform3D or null, path, s0, score}]
func choose(specs: Array) -> Array[Dictionary]:
	_survey()
	rng.seed = int(def.seed) * 7919 + 5
	var starts: Array = poi.get(&"race_start", []).duplicate()
	var out: Array[Dictionary] = []
	var used := {}
	# An island short of start lots still gets all its races: they begin at some other bit of road.
	while starts.size() < specs.size() and not graph.edges.is_empty():
		var p := graph.random_point(rng, [&"street", &"highway", &"bridge"])
		var side := Vector3(-p.dir.z, 0, p.dir.x).normalized()
		starts.append(Transform3D(Basis.looking_at(-side), p.pos + side * (float(p.edge.width) * 0.5 + 5.0)))
	for spec: Dictionary in specs:
		var best := {}
		for si in starts.size():
			var t: Transform3D = starts[si]
			var near := graph.nearest(t.origin, 80.0)
			if near.is_empty(): continue
			for dir in 2:
				var w := _way_on(near.edge, dir == 0)
				if w == null: continue
				var s0 := _along(w, near.pos)
				# the grid needs straight road behind the line
				if not spec.loop: s0 = clampf(s0, minf(RUNUP + 4.0, w.length * 0.6), maxf(w.length - 25.0, w.length * 0.6))
				for attempt in int(spec.get("tries", 28)):
					if cancelled: return out
					var path := _loop(w, spec) if spec.loop else _dash(w, spec)
					tried += 1
					if path.size() < 2: continue
					var score := _judge(path, s0, spec, used)
					if score == -INF: continue
					kept += 1
					if best.is_empty() or score > best.score: best = {spec = spec, start = t, si = si, path = path, s0 = s0, score = score}
		if best.is_empty(): continue
		starts.remove_at(best.si)
		for w: Way in best.path:
			var key := mini(w.id, w.back) if w.back >= 0 else w.id
			used[key] = float(used.get(key, 0.0)) + 0.5
		out.append(best)
	return out


func _way_on(e: RoadGraph.Edge, forward: bool) -> Way:
	for w: Way in from_node.get(e.a if forward else e.b, []):
		if w.to == (e.b if forward else e.a) and w.kind == e.kind and absf(w.length - e.length) < 0.5: return w
	return null


static func _along(w: Way, pos: Vector3) -> float:
	var s := 0.0; var best := 1e12; var at := 0.0
	for i in w.pts.size() - 1:
		var q := Geometry3D.get_closest_point_to_segment(pos, w.pts[i], w.pts[i + 1])
		if q.distance_squared_to(pos) < best:
			best = q.distance_squared_to(pos); at = s + q.distance_to(w.pts[i])
		s += w.pts[i].distance_to(w.pts[i + 1])
	return at


# ------------------------------------------------------------------ from a chosen path to coordinates
## {points, halves, gaps, caps, start_s, finish_s}. A loop is turned so that s = 0 is its start line.
## gaps: 1 = no road there. caps: fastest a car should be going there, 0 = as it likes.
static func trace(path: Array, s0: float, loop: bool) -> Dictionary:
	var pts := PackedVector3Array(); var halves := PackedFloat32Array(); var gaps := PackedByteArray(); var caps := PackedFloat32Array()
	for i in path.size():
		var w: Way = path[i]
		for k in range(0 if i == 0 else 1, w.pts.size()):
			pts.append(w.pts[k])
			var h := w.width * 0.5
			if k == w.pts.size() - 1 and i < path.size() - 1: h = minf(h, path[i + 1].width * 0.5)
			halves.append(h)
			gaps.append(1 if w.lip >= 0 and k > w.lip and k < w.pts.size() - 1 else 0)
			caps.append(w.fly if w.lip >= 0 and k >= w.lip - 2 and k <= w.lip else 0.0)
	if loop:
		pts.remove_at(pts.size() - 1); halves.remove_at(halves.size() - 1); gaps.remove_at(gaps.size() - 1); caps.remove_at(caps.size() - 1)
	# cut at the start line (a loop) or a run-up before it (a sprint)
	var cut := s0 if loop else maxf(s0 - RUNUP, 0.0)
	var s := 0.0; var k := 0
	while k < pts.size() - 2 and s + pts[k].distance_to(pts[k + 1]) < cut:
		s += pts[k].distance_to(pts[k + 1]); k += 1
	var f := (cut - s) / maxf(pts[k].distance_to(pts[k + 1]), 0.01)
	var at := pts[k].lerp(pts[k + 1], clampf(f, 0.0, 1.0))
	if loop:
		var n := pts.size(); var p2 := PackedVector3Array([at]); var h2 := PackedFloat32Array([halves[k]]); var g2 := PackedByteArray([0]); var c2 := PackedFloat32Array([0.0])
		for i in n:
			var j := (k + 1 + i) % n
			if (i == 0 or i == n - 1) and pts[j].distance_to(at) < 1.5: continue
			p2.append(pts[j]); h2.append(halves[j]); g2.append(gaps[j]); c2.append(caps[j])
		return {points = p2, halves = h2, gaps = g2, caps = c2, start_s = 0.0, finish_s = 0.0}
	pts = pts.slice(k + 1); halves = halves.slice(k + 1); gaps = gaps.slice(k + 1); caps = caps.slice(k + 1)
	pts.insert(0, at); halves.insert(0, halves[0]); gaps.insert(0, 0); caps.insert(0, 0.0)
	var total := 0.0
	for i in pts.size() - 1: total += pts[i].distance_to(pts[i + 1])
	return {points = pts, halves = halves, gaps = gaps, caps = caps, start_s = s0 - cut, finish_s = total - minf(RUNOFF, total * 0.1)}
