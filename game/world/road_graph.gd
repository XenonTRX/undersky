class_name RoadGraph
extends RefCounted
## Drivable network of one island, in WORLD space. Shared by traffic, police, races, GPS and spawning.
## Traffic keeps right. An edge's points run from node a to node b, roughly every 8-12 m.

class Edge:
	var id: int
	var a: int
	var b: int
	var width: float                 ## full carriageway width in metres
	var kind: StringName             ## highway | street | alley | dirt | bridge
	var points: PackedVector3Array
	var length: float


var nodes: PackedVector3Array = []
var edges: Array[Edge] = []
var node_edges: Dictionary = {}      ## node index -> Array[int] edge ids
var _astar := AStar3D.new()
var _grid: Dictionary = {}           ## Vector2i cell -> Array[[edge_id, seg_index]]
const CELL := 60.0


func add_node(pos: Vector3) -> int:
	nodes.append(pos)
	var i := nodes.size() - 1
	node_edges[i] = []
	_astar.add_point(i, pos)
	return i


func add_edge(a: int, b: int, points: PackedVector3Array, width: float = 16.0, kind: StringName = &"street") -> Edge:
	var e := Edge.new()
	e.id = edges.size(); e.a = a; e.b = b; e.width = width; e.kind = kind; e.points = points
	for i in points.size() - 1:
		e.length += points[i].distance_to(points[i + 1])
		var c := _cell((points[i] + points[i + 1]) * 0.5)
		if not _grid.has(c):
			_grid[c] = []
		_grid[c].append([e.id, i])
	edges.append(e)
	node_edges[a].append(e.id)
	node_edges[b].append(e.id)
	_astar.connect_points(a, b)
	return e


func edge_between(a: int, b: int) -> Edge:
	for id: int in node_edges[a]:
		var e := edges[id]
		if (e.a == a and e.b == b) or (e.a == b and e.b == a):
			return e
	return null


## {edge:Edge, seg:int, pos:Vector3, dir:Vector3 (a->b), dist:float} for the closest road point, or {}.
func nearest(pos: Vector3, max_dist: float = 400.0) -> Dictionary:
	var best := {}
	var best_d := max_dist
	var c := _cell(pos)
	for r in int(ceil(max_dist / CELL)) + 1:
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				if maxi(absi(x), absi(z)) != r:
					continue
				for s: Array in _grid.get(c + Vector2i(x, z), []):
					var e := edges[s[0]]
					var p := Geometry3D.get_closest_point_to_segment(pos, e.points[s[1]], e.points[s[1] + 1])
					var d := p.distance_to(pos)
					if d < best_d:
						best_d = d
						best = {edge = e, seg = s[1], pos = p, dir = e.points[s[1]].direction_to(e.points[s[1] + 1]), dist = d}
		if not best.is_empty() and best_d < r * CELL - CELL * 0.5:
			break
	return best


## Centre-line path between two world positions, ready to follow or draw on a map.
func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var s := nearest(from); var g := nearest(to)
	if s.is_empty() or g.is_empty():
		return PackedVector3Array([from, to])
	if s.edge == g.edge:
		var e: Edge = s.edge
		out.append(s.pos)
		if s.seg < g.seg:
			for i in range(s.seg + 1, g.seg + 1): out.append(e.points[i])
		else:
			for i in range(s.seg, g.seg, -1): out.append(e.points[i])
		out.append(g.pos)
		return out
	var best := PackedInt64Array(); var best_len := INF
	for na: int in [s.edge.a, s.edge.b]:
		for nb: int in [g.edge.a, g.edge.b]:
			var ids := _astar.get_id_path(na, nb)
			if ids.is_empty():
				continue
			var l := nodes[na].distance_to(s.pos) + nodes[nb].distance_to(g.pos)
			for i in ids.size() - 1:
				l += nodes[ids[i]].distance_to(nodes[ids[i + 1]])
			if l < best_len:
				best_len = l; best = ids
	if best.is_empty():
		return PackedVector3Array([from, to])
	out.append(s.pos)
	_append_partial(out, s.edge, s.seg, best[0], true)
	for i in best.size() - 1:
		var e := edge_between(best[i], best[i + 1])
		var pts := e.points.duplicate()
		if e.a != best[i]:
			pts.reverse()
		for k in range(1, pts.size()): out.append(pts[k])
	_append_partial(out, g.edge, g.seg, best[best.size() - 1], false)
	out.append(g.pos)
	return _spaced(out)


## Junctions are the end of one road and the start of the next. Whoever measures bends along a path must not
## meet the same point twice, so points closer than 1.5 m to the one before are dropped; both ends stay.
static func _spaced(path: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array([path[0]])
	for i in range(1, path.size()):
		if path[i].distance_squared_to(out[-1]) >= 2.25: out.append(path[i])
		elif i == path.size() - 1:
			if out.size() > 1: out[-1] = path[i]
			else: out.append(path[i])
	return out


## Random point on the network. Returns the same dictionary as nearest().
func random_point(rng: RandomNumberGenerator, kinds: Array = []) -> Dictionary:
	for attempt in 40:
		var e := edges[rng.randi() % edges.size()]
		if kinds.is_empty() or e.kind in kinds:
			var i := rng.randi() % maxi(e.points.size() - 1, 1)
			var p := e.points[i].lerp(e.points[i + 1], rng.randf())
			return {edge = e, seg = i, pos = p, dir = e.points[i].direction_to(e.points[i + 1]), dist = 0.0}
	return nearest(nodes[0], 1000.0)


func _append_partial(out: PackedVector3Array, e: Edge, seg: int, node: int, leaving: bool) -> void:
	var pts: Array = []
	if node == e.b:
		for i in range(seg + 1, e.points.size()): pts.append(e.points[i])
	else:
		for i in range(seg, -1, -1): pts.append(e.points[i])
	if not leaving:
		pts.reverse()
	for p: Vector3 in pts:
		out.append(p)


func _cell(p: Vector3) -> Vector2i: return Vector2i(floori(p.x / CELL), floori(p.z / CELL))
