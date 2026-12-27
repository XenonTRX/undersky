class_name AirMap
extends RefCounted
## Where not to fly: islands with everything built on them, loose rocks and danger clouds. Host only.
## Islands become a coarse grid of "solid from here up to here", filled on a worker thread from their colliders.
## Until that is ready each island counts as one big drum, so nobody can fly into one early.

const CELL := 40.0
const MARGIN := 26.0           ## m of air kept above roofs and below rock, on top of one cell sideways
const ROCK_CELL := 400.0
const ROCK_REACH := 260.0      ## a rock is listed in every cell this close to it
const CLOUD_MARGIN := 1.16        ## the haze starts a little outside the radius, and turning away takes room

class Hull:
	var id: StringName
	var org: Vector3           ## world position of the grid's corner (y = the island's origin)
	var mid: Vector3
	var radius := 0.0
	var size := 0.0
	var n := 0
	var top := PackedFloat32Array()   ## world y; top < low where there is nothing
	var low := PackedFloat32Array()
	var peak := 0.0
	var ready := false

var hulls: Array[Hull] = []
var rocks: Dictionary = {}     ## Vector3i -> Array of [pos, radius]
var clouds: Array = []         ## [pos, radius]
var _task := -1


func _init(islands: Dictionary = {}) -> void:
	var work: Array = []
	for id: StringName in Db.ISLANDS:
		var d: Dictionary = Db.ISLANDS[id]
		var h := Hull.new()
		h.id = id; h.mid = d.pos; h.radius = d.radius
		h.n = int(ceilf((h.radius + 260.0) * 2.0 / CELL))
		h.size = h.n * CELL
		h.org = h.mid - Vector3(h.size * 0.5, 0, h.size * 0.5)
		h.peak = h.mid.y + 320.0
		hulls.append(h)
		if islands.has(id):
			work.append([h, _solids(islands[id])])
	for c: Dictionary in Db.CLOUDS.values():
		clouds.append([c.pos, float(c.radius) * CLOUD_MARGIN])
	for r: Array in Islets.solid:
		var a := Vector3i(((r[0] - Vector3.ONE * ROCK_REACH) / ROCK_CELL as Vector3).floor())
		var b := Vector3i(((r[0] + Vector3.ONE * ROCK_REACH) / ROCK_CELL as Vector3).floor())
		for x in range(a.x, b.x + 1):
			for y in range(a.y, b.y + 1):
				for z in range(a.z, b.z + 1):
					var k := Vector3i(x, y, z)
					if not rocks.has(k): rocks[k] = []
					rocks[k].append(r)
	if not work.is_empty():
		_task = WorkerThreadPool.add_group_task(func(i: int) -> void: _fill(work[i][0], work[i][1]), work.size(), 2, false, "Air map")


## True once every island's real shape is known.
func ready() -> bool:
	if _task >= 0 and WorkerThreadPool.is_group_task_completed(_task):
		finish()
	return _task < 0


func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_task)
		_task = -1


## Island-local triangles and boxes of everything solid.
static func _solids(isl: Island) -> Dictionary:
	var out := {faces = [], boxes = []}
	for body: StaticBody3D in isl.find_children("*", "StaticBody3D", true, false):
		if body.collision_layer & Tuning.LAYER_WORLD == 0:
			continue
		var at := isl.global_transform.affine_inverse() * body.global_transform
		for o in body.get_shape_owners():
			var t := at * body.shape_owner_get_transform(o)
			for i in body.shape_owner_get_shape_count(o):
				var s := body.shape_owner_get_shape(o, i)
				if s is ConcavePolygonShape3D: out.faces.append((s as ConcavePolygonShape3D).get_faces())
				elif s is BoxShape3D: out.boxes.append(t * AABB(s.size * -0.5, s.size))
	return out


static func _fill(h: Hull, solids: Dictionary) -> void:
	var far := h.radius + 200.0 # the grid has to reach the outlying rocks too
	for f: PackedVector3Array in solids.faces:
		for i in range(0, f.size(), 3): far = maxf(far, maxf(absf(f[i].x), absf(f[i].z)))
	var n := int(ceilf((far + CELL * 2.0) * 2.0 / CELL))
	h.size = n * CELL
	h.org = h.mid - Vector3(h.size * 0.5, 0, h.size * 0.5)
	h.n = n
	var top := PackedFloat32Array(); top.resize(n * n); top.fill(-1e9)
	var low := PackedFloat32Array(); low.resize(n * n); low.fill(1e9)
	var half := h.size * 0.5
	for f: PackedVector3Array in solids.faces:
		for i in range(0, f.size() - 2, 3):
			var a := f[i]; var b := f[i + 1]; var c := f[i + 2]
			var y0 := minf(a.y, minf(b.y, c.y)); var y1 := maxf(a.y, maxf(b.y, c.y))
			var x0 := int((minf(a.x, minf(b.x, c.x)) + half) / CELL); var x1 := int((maxf(a.x, maxf(b.x, c.x)) + half) / CELL)
			var z0 := int((minf(a.z, minf(b.z, c.z)) + half) / CELL); var z1 := int((maxf(a.z, maxf(b.z, c.z)) + half) / CELL)
			for z in range(maxi(z0, 0), mini(z1, n - 1) + 1):
				for x in range(maxi(x0, 0), mini(x1, n - 1) + 1):
					var k := z * n + x
					if y1 > top[k]: top[k] = y1
					if y0 < low[k]: low[k] = y0
	for b: AABB in solids.boxes:
		for z in range(maxi(int((b.position.z + half) / CELL), 0), mini(int((b.end.z + half) / CELL), n - 1) + 1):
			for x in range(maxi(int((b.position.x + half) / CELL), 0), mini(int((b.end.x + half) / CELL), n - 1) + 1):
				var k := z * n + x
				top[k] = maxf(top[k], b.end.y); low[k] = minf(low[k], b.position.y)
	# A cell sideways of clearance, and island-local heights become world ones.
	var t2 := top.duplicate(); var l2 := low.duplicate()
	var peak := -1e9
	for z in n:
		for x in n:
			var hi := -1e9; var lo := 1e9
			for dz in range(maxi(z - 1, 0), mini(z + 1, n - 1) + 1):
				for dx in range(maxi(x - 1, 0), mini(x + 1, n - 1) + 1):
					hi = maxf(hi, top[dz * n + dx]); lo = minf(lo, low[dz * n + dx])
			if hi > lo:
				hi += h.mid.y + MARGIN; lo += h.mid.y - MARGIN
				peak = maxf(peak, hi)
			t2[z * n + x] = hi; l2[z * n + x] = lo
	h.top = t2; h.low = l2; h.peak = peak
	h.ready = true


# ------------------------------------------------------------------ questions
## Inside an island (or within the safety margin of one)?
func blocked(p: Vector3) -> bool:
	for h in hulls:
		var x := p.x - h.org.x; var z := p.z - h.org.z
		if x < 0.0 or z < 0.0 or x >= h.size or z >= h.size:
			continue
		if not h.ready:
			return Vector2(p.x - h.mid.x, p.z - h.mid.z).length() < h.radius + 60.0 and p.y < h.peak and p.y > h.mid.y - 700.0
		var i := int(z / CELL) * h.n + int(x / CELL)
		return p.y < h.top[i] and p.y > h.low[i]
	return false


## Metres along dir (unit) until something solid or a danger cloud, INF if the way is clear for `reach`.
func probe(from: Vector3, dir: Vector3, reach: float, clearance: float = 16.0, mind_clouds: bool = true) -> float:
	var best := INF
	for h in hulls:
		var dx := from.x - h.mid.x; var dz := from.z - h.mid.z
		var far := h.size * 0.71 + reach
		if dx * dx + dz * dz > far * far or from.y - reach > h.peak:
			continue
		var step := maxf(CELL, reach / 12.0)
		var d := step * 0.5
		while d <= reach:
			if blocked(from + dir * d):
				best = d
				break
			d += step
	var list: Variant = rocks.get(Vector3i((from / ROCK_CELL).floor()))
	if list != null:
		for r: Array in list:
			var rel: Vector3 = r[0] - from
			var along := rel.dot(dir)
			var need: float = r[1] + clearance
			if along < -need or along - need > minf(reach, best): continue
			var miss2 := rel.length_squared() - along * along
			if along > 0.0 and miss2 < need * need: best = minf(best, maxf(along - need, 0.0))
	if mind_clouds:
		for c: Array in clouds:
			var rel: Vector3 = c[0] - from
			var need: float = c[1]
			var along := rel.dot(dir)
			if along <= 0.0 or along - need > minf(reach, best): continue # leaving one is always fine
			var miss2 := rel.length_squared() - along * along
			if miss2 < need * need: best = minf(best, maxf(along - sqrt(need * need - miss2), 0.0))
	return best


## Is the straight line a->b free of rock and cloud?
func open_line(a: Vector3, b: Vector3, clearance: float = 30.0) -> bool:
	var d := a.distance_to(b)
	var p := a
	var dir := a.direction_to(b)
	while d > 1.0: # rocks are only listed near their cell, so walk it in short hops
		var hop := minf(d, 220.0)
		if probe(p, dir, hop, clearance) < hop: return false
		p += dir * hop
		d -= hop
	return true


func hull(id: StringName) -> Hull:
	for h in hulls:
		if h.id == id: return h
	return null
