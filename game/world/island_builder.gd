class_name IslandBuilder
extends RefCounted
## Builds one island in two steps: compute() is pure data and runs on a worker thread; commit() makes the nodes.
## Everything comes from Db.ISLANDS and the plan for its theme, so every peer gets the same island.
## The pieces live in game/world/island/: RoadNet (layout), IslandLand (rock), IslandSites (lots), RoadMesher, IslandCity.

const PLANS := {
	&"port": preload("res://game/world/island/plans/plan_halcyon.gd"),
	&"industrial": preload("res://game/world/island/plans/plan_cinder.gd"),
	&"corporate": preload("res://game/world/island/plans/plan_vantage.gd"),
	&"mountain": preload("res://game/world/island/plans/plan_mirrorlake.gd"),
	&"fortress": preload("res://game/world/island/plans/plan_palisade.gd"),
	&"scrap": preload("res://game/world/island/plans/plan_tumbledown.gd"),
}
const GLOW_PX := 512
const FAR_LAND := 2600.0

var id: StringName
var def: Dictionary
var plan: IslandPlan
var mesher: RoadMesher
var city: IslandCity
var times := {}
var glow_half := 0.0
var meshes := {}             ## name -> ArrayMesh
var faces: Array = []        ## collision triangle soups
var multis: Array = []       ## [MultiMesh, batch info]
var glow_image: Image
var stray := MeshBuf.new()   ## islets and spires around the coast

static var _jobs := {}       ## id -> [IslandBuilder, task id]


## Starts computing islands on worker threads; take() waits for the one it needs.
static func prepare(ids: Array) -> void:
	IslandKit.prepare()
	for i: StringName in ids:
		if not _jobs.has(i):
			var b := IslandBuilder.new(i)
			_jobs[i] = [b, WorkerThreadPool.add_task(b.compute, true, "island " + String(i))]


static func take(island_id: StringName) -> IslandBuilder:
	if _jobs.has(island_id):
		var j: Array = _jobs[island_id]
		_jobs.erase(island_id)
		WorkerThreadPool.wait_for_task_completion(j[1])
		return j[0]
	IslandKit.prepare()
	var b := IslandBuilder.new(island_id)
	b.compute()
	return b


func _init(island_id: StringName) -> void:
	id = island_id
	def = Db.ISLANDS[island_id]


# ------------------------------------------------------------------ worker thread
func layout() -> void:
	var t := Time.get_ticks_usec()
	plan = (PLANS[def.theme] as GDScript).new()
	plan.setup(def)
	plan.shape()
	plan.land.natural = plan.height
	plan.land.allocate(float(def.radius) + 160.0)
	plan.roads()
	plan.net.layout_junctions()
	plan.net.solve_heights(plan.height, plan.land.inside)
	plan.finish_jumps()
	t = _lap(&"roads", t)
	plan.places()
	t = _lap(&"places", t)
	plan.land.carve(plan.net, plan.sites.lots)
	for j in plan.jumps:
		if j.has("bank"): plan.land.bank(j.lip, Vector2(j.dir.x, j.dir.z).normalized(), j.bank[0], j.bank[1])
	t = _lap(&"carve", t)


func compute() -> void:
	layout()
	var t := Time.get_ticks_usec()
	var land := plan.land
	mesher = RoadMesher.new(plan.net, land, plan.key, plan.accent)
	plan.style_roads(mesher)
	for lot in plan.sites.lots:
		if not mesher.gaps.has(lot.road.id): mesher.gaps[lot.road.id] = []
		mesher.gaps[lot.road.id].append([lot.s - lot.w * 0.5 - 1.0, lot.s + lot.w * 0.5 + 1.0, lot.sgn])
	mesher.jumps = plan.jumps
	mesher.run()
	for lot in plan.sites.lots:
		if lot.kind == &"pad": lot.marks = 1.0; lot.skirt = 3.2
		mesher.apron(lot)
		if lot.kind == &"pad": mesher.overhang(lot, 3.2)
	t = _lap(&"road mesh", t)
	city = IslandCity.new(plan)
	city.hard = mesher.hard; city.pylons = mesher.pylons
	plan.landmarks(city, mesher)
	city.fill()
	t = _lap(&"city", t)
	var near := land.surface(1, plan.ground); var far := land.surface(4, plan.ground)
	var rock := MeshBuf.new()
	for i in land.masses.size():
		var m := land.masses[i]
		land.underside(rock, m, int(def.seed) + i * 13, 128 if m.r > 400.0 else 72, 20)
	plan.strays(self)
	t = _lap(&"land mesh", t)
	meshes = {ground = near.mesh(null), ground_far = far.mesh(null), roads = mesher.surf.mesh(null), roads_far = mesher.far.mesh(null), hard = mesher.hard.mesh(null), rock = rock.mesh(null)}
	if not stray.idx.is_empty(): meshes.stray = stray.mesh(null)
	for k: StringName in plan.extra: meshes[k] = (plan.extra[k] as MeshBuf).mesh(null)
	faces = [near.faces(), mesher.surf.faces(), mesher.hard.faces(), rock.faces()]
	faces.append(mesher.surf.underlay(Vector3(0.11, -0.03, 0.07), func(c: Color) -> bool: return c.r == RoadMesher.ASPHALT or c.r == RoadMesher.DIRT))
	if not stray.idx.is_empty(): faces.append(stray.faces())
	t = _lap(&"upload", t)
	glow_half = float(def.radius) + 60.0
	glow_image = city.glow_image(GLOW_PX, glow_half)
	for key: Variant in city.batches:
		var b: Dictionary = city.batches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true; mm.use_custom_data = true
		mm.mesh = IslandKit.shapes[b.shape] if b.has("shape") else IslandKit.pieces[b.piece].mesh
		mm.instance_count = b.n
		mm.buffer = b.buf
		multis.append([mm, b])
	t = _lap(&"batches", t)


## A free-floating rock: an islet or spire off the coast. Decoration and an obstacle for ships.
func islet(c: Vector2, y: float, r: float, depth: float, seed_value: int) -> void:
	var m := plan.land.mass(c, r, y, depth, seed_value, 1.5)
	plan.land.masses.pop_back()
	plan.land.underside(stray, m, seed_value, clampi(int(r * 0.6), 12, 40), 9, true)


## Fingerprint of everything that must match between peers.
func fingerprint() -> int:
	var h := 17
	for r in plan.net.roads: h = hash([h, r.pts, r.h, r.bank, r.mode])
	h = hash([h, plan.land.H, plan.land.hole, mesher.surf.v, mesher.hard.v])
	for lot in plan.sites.lots: h = hash([h, lot.kind, lot.c, lot.back, lot.h])
	for key: Variant in city.batches: h = hash([h, key, city.batches[key].buf])
	return hash([h, city.boxes, glow_image.get_data()])


func _lap(what: StringName, t: int) -> int:
	var now := Time.get_ticks_usec()
	times[what] = (now - t) / 1000.0
	return now


# ------------------------------------------------------------------ main thread
func commit(isl: Island) -> void:
	var t := Time.get_ticks_usec()
	var body := StaticBody3D.new()
	body.name = "Ground"; body.collision_layer = Tuning.LAYER_WORLD; body.collision_mask = 0
	var pm := PhysicsMaterial.new(); pm.friction = 0.35; body.physics_material_override = pm
	for f: PackedVector3Array in faces:
		if f.is_empty(): continue
		var s := ConcavePolygonShape3D.new(); s.set_faces(f)
		body.shape_owner_add_shape(body.create_shape_owner(body), s)
	isl.add_child(body)
	var walls := StaticBody3D.new()
	walls.name = "Buildings"; walls.collision_layer = Tuning.LAYER_WORLD; walls.collision_mask = 0
	var slick := PhysicsMaterial.new(); slick.friction = 0.08; walls.physics_material_override = slick # glance off, don't stick
	for b: Array in city.boxes:
		var s := BoxShape3D.new(); s.size = b[1]
		var o := walls.create_shape_owner(walls)
		walls.shape_owner_set_transform(o, b[0]); walls.shape_owner_add_shape(o, s)
	isl.add_child(walls)
	t = _lap(&"physics", t)
	var mats := _materials(isl.position)
	isl.materials = mats
	_show(isl, &"ground", mats.ground, 0.0, FAR_LAND, false); _show(isl, &"ground_far", mats.ground, FAR_LAND, 0.0, false)
	var hills := MeshInstance3D.new() # the coarse land, sunk a little, casts the hills' shadows: the fine one is drawn once, not once per cascade
	hills.name = "HillShadows"; hills.mesh = meshes.ground_far; hills.position.y = -3.0; hills.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; hills.visibility_range_end = FAR_LAND
	isl.add_child(hills)
	_show(isl, &"roads", mats.road, 0.0, FAR_LAND, false); _show(isl, &"roads_far", mats.road, FAR_LAND, 0.0, false)
	_show(isl, &"hard", mats.hard, 0.0, 5000.0)
	_show(isl, &"rock", mats.rock, 0.0, 0.0, false); _show(isl, &"stray", mats.rock, 0.0, 0.0, false)
	for k: StringName in plan.extra: _show(isl, k, mats[plan.extra_mat[k]], 0.0, 0.0, false)
	for m: Array in multis:
		var b: Dictionary = m[1]
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = m[0]
		mi.material_override = mats[b.mat]
		mi.visibility_range_end = b.get("range", 0.0); mi.visibility_range_end_margin = 20.0 if b.get("range", 0.0) > 0.0 else 0.0
		mi.visibility_range_begin = b.get("begin", 0.0)
		if b.mat in [&"points", &"beam", &"sign"] or b.has("proxy") or (b.get("range", 0.0) > 0.0 and b.range < 700.0): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if b.has("shadow"): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		isl.add_child(mi)
	for x: Array in city.texts:
		var tm := TextMesh.new(); tm.text = x[0]; tm.font_size = 64; tm.pixel_size = float(x[2]) / 64.0; tm.depth = 0.16
		var sm := StandardMaterial3D.new(); sm.albedo_color = Color.BLACK; sm.emission_enabled = true; sm.emission = x[3]; sm.emission_energy_multiplier = 3.0
		tm.material = sm
		var mi := MeshInstance3D.new(); mi.mesh = tm
		mi.transform = (x[1] as Transform3D) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) # reads from the -Z side
		mi.visibility_range_end = clampf(float(x[2]) * 280.0, 420.0, 9000.0); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		isl.add_child(mi)
	var lights := IslandLights.new()
	lights.name = "Lights"
	lights.setup(self, mats)
	isl.add_child(lights)
	_lap(&"nodes", t)


func _show(isl: Island, n: StringName, mat: Material, begin: float, end: float, shadow: bool = true) -> void:
	if not meshes.has(n) or (meshes[n] as ArrayMesh).get_surface_count() == 0: return
	var mi := MeshInstance3D.new()
	mi.name = String(n).to_pascal_case(); mi.mesh = meshes[n]; mi.material_override = mat
	mi.visibility_range_begin = begin; mi.visibility_range_end = end
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	isl.add_child(mi)


func _materials(pos: Vector3) -> Dictionary:
	var glow := ImageTexture.create_from_image(glow_image)
	var out := {}
	for k: StringName in [&"road", &"ground", &"rock", &"building", &"model", &"hard", &"sign", &"points", &"beam", &"water", &"slag"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/island_%s.gdshader" % (&"prop" if k == &"hard" else k))
		m.set_shader_parameter(&"glow_map", glow); m.set_shader_parameter(&"noise_map", IslandKit.noise)
		m.set_shader_parameter(&"isl_pos", pos); m.set_shader_parameter(&"glow_half", glow_half)
		m.set_shader_parameter(&"key", plan.key); m.set_shader_parameter(&"accent", plan.accent)
		if k in [&"model", &"building"]:
			for a: StringName in IslandKit.atlases: m.set_shader_parameter(a, IslandKit.atlases[a])
			m.set_shader_parameter(&"lamp_tint", Vector3(city.lamp_color.r, city.lamp_color.g, city.lamp_color.b))
		for p: StringName in plan.look: m.set_shader_parameter(p, plan.look[p])
		out[k] = m
	return out
