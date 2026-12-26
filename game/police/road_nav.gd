class_name RoadNav
extends RefCounted
## What a driver needs to know about a RoadGraph that the graph does not store: lanes, how far each road has to stop
## short of its junctions, which way every exit points, and routes as directed roads instead of centre lines.
##
## A HOP is one road in one direction, packed in an int: edge id << 1 | 1 when driven a -> b. hop ^ 1 is the way back.

var graph: RoadGraph
var exits: Array[PackedInt32Array] = []     ## node -> hops that leave it
var cut := PackedFloat32Array()             ## hop -> metres from its start node to the end of the junction
var way := PackedVector3Array()             ## hop -> flat direction in which it leaves its start node
var _cum: Array[PackedFloat32Array] = []    ## edge -> distance along it at each point
var _right: Array[PackedVector3Array] = []  ## edge -> unit vector to the right of a -> b at each point
var _between := {}                          ## Vector2i(node, node) -> shortest hop
var _astar := AStar3D.new()
var _covered := {}                          ## edge -> true if something is built over the middle of it
static var _shared := {}


## One per graph, shared by everything that drives on it.
static func of(g: RoadGraph) -> RoadNav:
	if _shared.has(g): return _shared[g]
	if _shared.size() > 12: _shared.clear()     # graphs of worlds that are gone
	var n := RoadNav.new(g)
	_shared[g] = n
	return n


func _init(g: RoadGraph) -> void:
	graph = g
	for i in g.nodes.size():
		_astar.add_point(i, g.nodes[i])
		exits.append(PackedInt32Array())
	cut.resize(g.edges.size() * 2); way.resize(g.edges.size() * 2)
	for e in g.edges:
		var n := e.points.size()
		var c := PackedFloat32Array(); c.resize(n)
		var r := PackedVector3Array(); r.resize(n)
		for i in n:
			if i > 0: c[i] = c[i - 1] + e.points[i].distance_to(e.points[i - 1])
			var t := e.points[mini(i + 1, n - 1)] - e.points[maxi(i - 1, 0)]
			r[i] = Vector3(-t.z, 0.0, t.x).normalized()
		_cum.append(c); _right.append(r)
		for hop: int in [e.id << 1 | 1, e.id << 1]:
			var a := e.a if hop & 1 else e.b
			var b := e.b if hop & 1 else e.a
			exits[a].append(hop)
			var key := Vector2i(a, b)
			if not _between.has(key) or g.edges[int(_between[key]) >> 1].length > e.length:
				_between[key] = hop
			var d := at(hop, minf(16.0, e.length * 0.3)) - at(hop, 0.0)
			way[hop] = Vector3(d.x, 0.0, d.z).normalized()
		if e.a != e.b: _astar.connect_points(e.a, e.b)
	for node in exits.size():
		for h in exits[node]:
			var need := 0.0
			var wi := g.edges[h >> 1].width * 0.5
			for o in exits[node]:
				if o == h: continue
				var cs := way[h].dot(way[o])
				if cs < -0.985: continue            # straight on needs no corner
				var sn := maxf(sqrt(1.0 - cs * cs), 0.35)
				need = maxf(need, (g.edges[o >> 1].width * 0.5 + wi * cs) / sn + 5.0)
			cut[h] = minf(need, g.edges[h >> 1].length * 0.42)


func start_node(hop: int) -> int: return graph.edges[hop >> 1].a if hop & 1 else graph.edges[hop >> 1].b
func end_node(hop: int) -> int: return graph.edges[hop >> 1].b if hop & 1 else graph.edges[hop >> 1].a
func length(hop: int) -> float: return graph.edges[hop >> 1].length
func width(hop: int) -> float: return graph.edges[hop >> 1].width


## Point s metres along a hop and u metres to the right of its centre line.
func at(hop: int, s: float, u: float = 0.0) -> Vector3:
	var e := graph.edges[hop >> 1]
	var c := _cum[hop >> 1]
	var d := s if hop & 1 else e.length - s
	var i := clampi(c.bsearch(d) - 1, 0, c.size() - 2)
	var k := clampf((d - c[i]) / maxf(c[i + 1] - c[i], 0.01), 0.0, 1.0)
	var p := e.points[i].lerp(e.points[i + 1], k)
	if u != 0.0: p += _right[hop >> 1][i].lerp(_right[hop >> 1][i + 1], k) * (u if hop & 1 else -u)
	return p


func dir_at(hop: int, s: float) -> Vector3:
	var c := _cum[hop >> 1]
	var e := graph.edges[hop >> 1]
	var i := clampi(c.bsearch(s if hop & 1 else e.length - s) - 1, 0, c.size() - 2)
	var d := e.points[i].direction_to(e.points[i + 1])
	return d if hop & 1 else -d


func right_at(hop: int, s: float) -> Vector3:
	var d := dir_at(hop, s)
	return Vector3(-d.z, 0.0, d.x).normalized()


## Metres right of the centre line for lane 0 (outside) or 1 (inside, on roads wide enough to have two each way).
func lane_offset(hop: int, lane: int = 0) -> float:
	var w := width(hop)
	if w < 17.0: return w * 0.25
	return w * (0.13 if lane > 0 else 0.36)


## Which hop a car at pos with this heading is on: {hop, s, u (right of centre), dist} or {}.
func locate(pos: Vector3, heading: Vector3, reach: float = 120.0) -> Dictionary:
	var n := graph.nearest(pos, reach)
	if n.is_empty(): return {}
	var e: RoadGraph.Edge = n.edge
	var fwd: bool = (n.dir as Vector3).dot(heading) >= 0.0
	var d := _cum[e.id][n.seg] + (n.pos as Vector3).distance_to(e.points[n.seg])
	var hop := e.id << 1 | int(fwd)
	var r := _right[e.id][n.seg] * (1.0 if fwd else -1.0)
	return {hop = hop, s = d if fwd else e.length - d, u = (pos - (n.pos as Vector3)).dot(r), dist = n.dist}


## Exit that continues straightest from the end of hop; -1 at a dead end.
func straight_on(hop: int) -> int:
	var node := end_node(hop)
	var best := -1; var best_c := -2.0
	var d := -way[hop ^ 1]
	for h in exits[node]:
		if h == hop ^ 1: continue
		var c := way[h].dot(d) + (0.12 if graph.edges[h >> 1].kind == graph.edges[hop >> 1].kind else 0.0)
		if c > best_c: best_c = c; best = h
	return best


## Where a car will probably be: hops it will drive through if it keeps going straight, for this many metres.
func foresee(hop: int, s: float, metres: float) -> PackedInt32Array:
	var out := PackedInt32Array([hop])
	var left := metres - (length(hop) - s)
	while left > 0.0 and out.size() < 12:
		hop = straight_on(hop)
		if hop < 0: break
		out.append(hop)
		left -= length(hop)
	return out


## Point this many metres ahead along hops, starting s into the first: {pos, hop, s} (clamped to the end).
func along(hops: PackedInt32Array, s: float, metres: float, u: float = 0.0) -> Dictionary:
	var left := s + metres
	for i in hops.size():
		var l := length(hops[i])
		if left <= l or i == hops.size() - 1:
			var at_s := clampf(left, 0.0, l)
			return {pos = at(hops[i], at_s, u), hop = hops[i], s = at_s}
		left -= l
	return {}


## Shortest way: {hops, s0 (into the first), s1 (into the last), length}. Turning round on the spot counts as extra metres.
func route(from: Dictionary, to: Dictionary, turn_cost: float = 50.0) -> Dictionary:
	if from.is_empty() or to.is_empty(): return {}
	var fh: int = from.hop; var fs: float = from.s
	var th: int = to.hop; var ts: float = to.s
	if fh >> 1 == th >> 1:
		var gs := ts if fh == th else length(th) - ts
		if gs >= fs - 2.0: return {hops = PackedInt32Array([fh]), s0 = fs, s1 = maxf(gs, fs + 0.1), length = gs - fs}
		if fs - gs < 400.0: return {hops = PackedInt32Array([fh ^ 1]), s0 = length(fh) - fs, s1 = length(fh) - gs, length = fs - gs + turn_cost}
	var best := INF; var ids := PackedInt64Array(); var first := 0; var last := 0
	for a: int in [fh, fh ^ 1]:
		var lead := length(fh) - fs if a == fh else fs + turn_cost
		for b: int in [th, th ^ 1]:
			var tail := ts if b == th else length(th) - ts
			var path := _astar.get_id_path(end_node(a), start_node(b))
			if path.is_empty(): continue
			if path.size() > 1 and path[1] == start_node(a) and int(_between[Vector2i(path[0], path[1])]) == a ^ 1: continue
			var l := lead + tail
			for i in path.size() - 1: l += length(_between[Vector2i(path[i], path[i + 1])])
			if l < best: best = l; ids = path; first = a; last = b
	if best == INF: return {}
	var hops := PackedInt32Array([first])
	for i in ids.size() - 1: hops.append(_between[Vector2i(ids[i], ids[i + 1])])
	hops.append(last)
	return {hops = hops, s0 = fs if first == fh else length(fh) - fs, s1 = ts if last == th else length(th) - ts, length = best}


## Adds the lane line along one hop from s0 to s1 to pts. The road's own points are 8-12 m apart, which is plenty.
func trace(pts: PackedVector3Array, hop: int, s0: float, s1: float, u: float) -> void:
	var e := graph.edges[hop >> 1]
	var c := _cum[hop >> 1]; var r := _right[hop >> 1]
	pts.append(at(hop, s0, u))
	if hop & 1:
		var i := c.bsearch(s0 + 2.0)
		while i < c.size() and c[i] < s1 - 2.0:
			pts.append(e.points[i] + r[i] * u)
			i += 1
	else:
		var i := c.bsearch(e.length - s0 - 2.0) - 1
		while i >= 0 and e.length - c[i] < s1 - 2.0:
			pts.append(e.points[i] - r[i] * u)
			i -= 1
	if s1 > s0 + 1.0: pts.append(at(hop, s1, u))


## Joins the last point of pts (heading d0) to p1 (heading d1) with an arc-like curve, without repeating either end.
static func join(pts: PackedVector3Array, d0: Vector3, p1: Vector3, d1: Vector3) -> void:
	var p0 := pts[pts.size() - 1]
	var chord := p0.distance_to(p1)
	if chord < 5.0: return
	var th := acos(clampf(d0.dot(d1), -1.0, 1.0))
	var h := chord / 3.0
	if th > 0.1: h = minf(4.0 / 3.0 * tan(th * 0.25) * chord / (2.0 * maxf(sin(th * 0.5), 0.2)), chord * 0.9)
	if th > 2.6: h = maxf(h, 9.0)       # turning round needs room
	var n := clampi(ceili((chord + th * 3.0) / 4.5), 2, 8)
	for i in range(1, n):
		pts.append(p0.bezier_interpolate(p0 + d0 * h, p1 - d1 * h, p1, float(i) / n))


## Whether the road disappears under something halfway along (a tunnel, a deck). Needs the physics space, cached.
func covered(hop: int, space: PhysicsDirectSpaceState3D) -> bool:
	var id := hop >> 1
	if not _covered.has(id):
		var p := at(hop, length(hop) * 0.5) + Vector3.UP * 1.5
		var hits := 0
		for u: float in [-0.25, 0.0, 0.25]:
			var from := p + right_at(hop, length(hop) * 0.5) * width(hop) * u
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 22.0, Tuning.LAYER_WORLD)).is_empty(): hits += 1
		_covered[id] = hits >= 2
	return _covered[id]
