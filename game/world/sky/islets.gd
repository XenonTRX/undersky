class_name Islets
extends Node3D
## Hundreds of small drifting rocks: scale, parallax and cover. Deterministic, so every peer has the same
## ones; anything a ship could notice hitting is solid. Kept clear of lanes, islands and danger clouds.

const SEED := 90125
const CELL := 2600.0            ## rocks are drawn in chunks this big so most can be culled
const SOLID_FROM := 7.0         ## radius in metres above which a rock has collision
const LANE_CLEAR := 150.0
const DRAW_DISTANCE := 7500.0

## [position, radius] of every solid rock, for AI that would rather not hit one.
static var solid: Array = []

var _shapes: Dictionary = {}


func _ready() -> void:
	var list := layout()
	var chunks: Dictionary = {}
	solid.clear()
	var meshes: Array[Mesh] = []
	for v in 5:
		meshes.append(SkyMeshes.find("islets", "rock_%d" % v))
	for r: Dictionary in list:
		var key := [Vector3i((r.pos as Vector3 / CELL).floor()), r.variant]
		if not chunks.has(key): chunks[key] = []
		chunks[key].append(r)
		if r.radius >= SOLID_FROM:
			solid.append([r.pos, r.radius])
			_add_body(r, meshes[r.variant])
	var mat := SkyMeshes.rock_material()
	for key: Array in chunks:
		var rocks: Array = chunks[key]
		var mid := Vector3.ZERO
		for r: Dictionary in rocks: mid += r.pos
		mid /= rocks.size()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = meshes[key[1]]
		mm.instance_count = rocks.size()
		for i in rocks.size():
			var r: Dictionary = rocks[i]
			mm.set_instance_transform(i, Transform3D(r.basis.scaled(Vector3.ONE * r.radius), r.pos - mid))
			mm.set_instance_custom_data(i, Color(r.phase, r.glow, r.hue))
		var mi := SkyMeshes.multi("Rocks", mm, mat)
		mi.position = mid
		mi.visibility_range_end = DRAW_DISTANCE
		mi.visibility_range_end_margin = 900.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mi)


func _add_body(r: Dictionary, mesh: Mesh) -> void:
	if not _shapes.has(r.variant):
		_shapes[r.variant] = (mesh.create_convex_shape(true, true)).points
	var pts: PackedVector3Array = _shapes[r.variant]
	var scaled := PackedVector3Array()
	for p in pts:
		scaled.append(p * float(r.radius)) # baked in: Jolt dislikes scaled bodies
	var shape := ConvexPolygonShape3D.new()
	shape.points = scaled
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.collision_layer = Tuning.LAYER_WORLD
	body.collision_mask = 0
	body.transform = Transform3D(r.basis, r.pos)
	body.add_child(cs)
	add_child(body)


## Pure function of SEED: Array of {pos, radius, basis, variant, phase, glow, hue}.
static func layout() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var out: Array = []
	# Fields strung along the lanes: these are what you fly past in cruise.
	for i in SkyLanes.LANES.size():
		var e := SkyLanes.ends(i)
		var side := e[0].direction_to(e[1]).cross(Vector3.UP).normalized()
		for k in int(e[0].distance_to(e[1]) / 520.0):
			var a := rng.randf() * TAU
			var r := rng.randf_range(230.0, 780.0)
			var c := e[0].lerp(e[1], rng.randf_range(0.02, 0.98)) + side * cos(a) * r + Vector3.UP * sin(a) * r * 0.6
			_cluster(out, rng, c, rng.randi_range(3, 8), rng.randf_range(9.0, 34.0))
	# Rubble hanging below each island's rim, well under any landing approach.
	for id: StringName in Db.ISLANDS:
		var d: Dictionary = Db.ISLANDS[id]
		for k in 11:
			var a := rng.randf() * TAU
			var r: float = float(d.radius) + rng.randf_range(160.0, 620.0)
			_cluster(out, rng, d.pos + Vector3(cos(a) * r, rng.randf_range(-330.0, -110.0), sin(a) * r), rng.randi_range(3, 7), rng.randf_range(8.0, 30.0))
	# And loose ones everywhere else, a few of them big enough to hide behind.
	for k in 90:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 9500.0
		_cluster(out, rng, Vector3(cos(a) * r, rng.randf_range(-720.0, 760.0), sin(a) * r), rng.randi_range(2, 7), rng.randf_range(10.0, 58.0))
	return out


static func _cluster(out: Array, rng: RandomNumberGenerator, at: Vector3, count: int, biggest: float) -> void:
	for i in count:
		var radius := biggest if i == 0 else biggest * rng.randf_range(0.07, 0.42)
		var spread := biggest * (0.0 if i == 0 else rng.randf_range(1.5, 4.2))
		var dir := Vector3(rng.randfn(), rng.randfn() * 0.55, rng.randfn()).normalized()
		var r := {pos = at + dir * spread, radius = radius, variant = rng.randi() % 5, phase = rng.randf(), glow = rng.randf_range(0.45, 1.25),
			hue = 0.0 if rng.randf() < 0.62 else rng.randf(),
			basis = Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randfn() * 0.16)}
		if _allowed(r.pos, radius):
			out.append(r)


static func _allowed(pos: Vector3, radius: float) -> bool:
	for d: Dictionary in Db.ISLANDS.values():
		if Vector2(pos.x - d.pos.x, pos.z - d.pos.z).length() < float(d.radius) + 110.0 + radius and pos.y > d.pos.y - 650.0:
			return false
	for c: Dictionary in Db.CLOUDS.values():
		if pos.distance_to(c.pos) < float(c.radius) * 1.12 + radius:
			return false
	return pos.y > -820.0 and float(SkyLanes.nearest(pos).dist) > LANE_CLEAR + radius
