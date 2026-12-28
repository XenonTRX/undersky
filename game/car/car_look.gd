class_name CarLook
## Everything a build looks like, applied to a bare model: no physics car needed, so the garage can call
## CarLook.apply(model_root, build) on whatever it is previewing, as often as it likes.
##
## Nodes it adds under the root: "Wheels" (one MeshInstance3D per hub: fl fr rl rr) and "Neon" (underglow).

const RIMS := "res://assets/models/cars/rims.glb"
const DECAL_IDS := [&"none", &"stripes", &"tribal", &"circuit", &"splatter", &"scales", &"flame"]
const FINISH := {                   # metallic, roughness, clearcoat, flake, pearl
	&"gloss": [0.0, 0.32, 1.0, 0.0, 0.0],
	&"metallic": [0.55, 0.34, 1.0, 0.8, 0.0],
	&"matte": [0.05, 0.62, 0.0, 0.0, 0.0],
	&"pearl": [0.3, 0.28, 1.0, 0.35, 1.0],
	&"chrome": [1.0, 0.06, 0.0, 0.0, 0.0],
}
const DEFAULT_HUBS: PackedVector3Array = [Vector3(-0.8, 0.34, -1.35), Vector3(0.8, 0.34, -1.35), Vector3(-0.8, 0.34, 1.35), Vector3(0.8, 0.34, 1.35)]

const BODY_LAYER := 2               ## render layer of car meshes, so a car's own neon can skip them
static var _mats := {}              # shared materials by key, so sixty taxis cost one
static var _rims := {}
static var _hulls := {}


static func apply(root: Node3D, build: Dictionary) -> void:
	if root.has_meta(&"fallback") and not root.has_meta(&"dressed"):
		CarFallback.dress(root, StringName(build.get("id", &"stray")))
	var kit: Dictionary = build.get("kit", {})
	for slot: StringName in Db.KIT_SLOTS:
		ModelLib.set_variant(root, slot, int(kit.get(slot, 0)))
	var rear: Array = []
	var front: Array = []
	var frame := bounds(root)
	for mi in ModelLib.meshes(root):
		if mi.mesh == null or mi.get_parent().name == &"Wheels" or mi.name == &"pool":
			continue
		mi.layers = BODY_LAYER
		var offset := _to_root(mi, root)
		for s in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(s)
			if base == null:
				continue
			match base.resource_name.get_slice(".", 0):
				"Paint":
					mi.set_surface_override_material(s, paint(build, _has_uv(mi.mesh, s), frame))
					mi.set_instance_shader_parameter(&"part_offset", offset.origin)
				"Paint2":
					mi.set_surface_override_material(s, plain_paint(build.get("paint2", Color.WHITE), StringName(build.get("finish", &"gloss"))))
					mi.set_instance_shader_parameter(&"part_offset", offset.origin)
				"Glass": mi.set_surface_override_material(s, glass(float(build.get("tint", 0.6))))
				"Glow": mi.set_surface_override_material(s, glow(build.get("neon", Color.CYAN), 5.0 if build.get("neon_on", false) else 0.0))
				"Plate": CarPlate.write(mi, s, build)
				"LightRear": rear.append([mi, s])
				"LightFront": front.append([mi, s])
	root.set_meta(&"rear_lights", rear)
	root.set_meta(&"front_lights", front)
	set_lights(root, true, false)
	_fit_wheels(root, build)
	_fit_neon(root, build, frame)


## fl fr rl rr, or fewer if apply() has not run.
static func wheels(root: Node3D) -> Array:
	var w := root.get_node_or_null(^"Wheels")
	return w.get_children() if w else []


static func hubs(root: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for t in ModelLib.markers(root, "wheel_"):
		out.append(t.origin)
	return out if out.size() == 4 else DEFAULT_HUBS


static func set_lights(root: Node3D, on: bool, braking: bool) -> void:
	var r := glow(Color("ff1420"), 9.0 if braking else (1.6 if on else 0.15))
	for e: Array in root.get_meta(&"rear_lights", []):
		(e[0] as MeshInstance3D).set_surface_override_material(e[1], r)
	var f := glow(Color("fff0d8"), 6.0 if on else 0.2)
	for e: Array in root.get_meta(&"front_lights", []):
		(e[0] as MeshInstance3D).set_surface_override_material(e[1], f)


# ------------------------------------------------------------------ materials
static func paint(build: Dictionary, has_uv: bool, frame: AABB) -> ShaderMaterial:
	var finish := StringName(build.get("finish", &"gloss"))
	var c: Color = build.get("paint", Color.WHITE)
	var c2: Color = build.get("paint2", Color.WHITE)
	var decal := maxi(DECAL_IDS.find(StringName(build.get("decal", &"none"))), 0)
	var key := "p%s%s%s%d%d%s" % [c.to_html(), c2.to_html(), finish, decal, int(has_uv), build.get("id", "")]
	if not _mats.has(key):
		var m := _paint_base(c, finish)
		m.set_shader_parameter(&"paint2", c2)
		m.set_shader_parameter(&"decal", decal)
		m.set_shader_parameter(&"use_uv", has_uv)
		m.set_shader_parameter(&"body_min", frame.position)
		m.set_shader_parameter(&"body_size", frame.size)
		_mats[key] = m
	return _mats[key]


static func plain_paint(c: Color, finish: StringName) -> ShaderMaterial:
	var key := "q%s%s" % [c.to_html(), finish]
	if not _mats.has(key):
		_mats[key] = _paint_base(c, finish)
	return _mats[key]


static func _paint_base(c: Color, finish: StringName) -> ShaderMaterial:
	var f: Array = FINISH.get(finish, FINISH[&"gloss"])
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/car/car_paint.gdshader")
	m.set_shader_parameter(&"paint", c)
	for i in 5:
		m.set_shader_parameter([&"metal", &"rough", &"coat", &"flake", &"pearl"][i], f[i])
	m.set_shader_parameter(&"chrome", finish == &"chrome")
	return m


static func glass(tint: float) -> StandardMaterial3D:
	var key := "g%.2f" % tint
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.015, 0.018, 0.03, lerpf(0.55, 0.98, tint))
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if tint < 0.95 else BaseMaterial3D.TRANSPARENCY_DISABLED
		m.metallic = 0.2; m.metallic_specular = 0.8; m.roughness = 0.04
		_mats[key] = m
	return _mats[key]


static func glow(c: Color, energy: float) -> StandardMaterial3D:
	var key := "l%s%.2f" % [c.to_html(), energy]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c.darkened(0.75)
		m.roughness = 0.25
		m.emission_enabled = energy > 0.0
		m.emission = c; m.emission_energy_multiplier = energy
		_mats[key] = m
	return _mats[key]


static func rim_metal(c: Color) -> StandardMaterial3D:
	var key := "r" + c.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c; m.metallic = 0.85; m.roughness = 0.28
		_mats[key] = m
	return _mats[key]


# ------------------------------------------------------------------ wheels
static func _fit_wheels(root: Node3D, build: Dictionary) -> void:
	var holder := root.get_node_or_null(^"Wheels") as Node3D
	if holder == null:
		holder = Node3D.new(); holder.name = "Wheels"
		root.add_child(holder)
		for i in 4:
			var w := MeshInstance3D.new(); w.name = "spin_%d" % i
			w.layers = BODY_LAYER
			holder.add_child(w)
	var mesh := rim_mesh(int(build.get("rim", 0)))
	var metal := rim_metal(build.get("rim_color", Color.WHITE))
	var ring := glow(build.get("neon", Color.CYAN), 4.0 if build.get("neon_on", false) else 0.0)
	var at := hubs(root)
	for i in 4:
		var w := holder.get_child(i) as MeshInstance3D
		w.mesh = mesh
		for s in mesh.get_surface_count():
			var m := mesh.surface_get_material(s)
			match m.resource_name.get_slice(".", 0) if m else "":
				"Metal", "Paint": w.set_surface_override_material(s, metal)
				"Glow": w.set_surface_override_material(s, ring)
				_: w.set_surface_override_material(s, null)     # brakes and tyres keep their own; also clears a previous rim's
		w.transform = wheel_pose(at[i], 0.0, 0.0, 0.0)


## Local transform of a wheel: hub is its rest position, lift the suspension travel, steer +left, roll in radians.
static func wheel_pose(hub: Vector3, lift: float, steer: float, roll: float) -> Transform3D:
	var b := Basis(Vector3.UP, steer) * Basis(Vector3.RIGHT, -roll)
	if hub.x < 0.0:
		b = b * Basis(Vector3.UP, PI)
	return Transform3D(b.scaled_local(Vector3.ONE * (hub.y / Car.WHEEL_RADIUS)), hub + Vector3.UP * lift)


static func rim_mesh(i: int) -> Mesh:
	if not _rims.has(i):
		var found: Mesh = null
		if ResourceLoader.exists(RIMS):
			var scene: Node = (load(RIMS) as PackedScene).instantiate()
			var node := scene.find_child("rim_%d" % i, true, false)
			if node:
				var all := ModelLib.meshes(node)
				if not all.is_empty(): found = all[0].mesh
			scene.free()
		_rims[i] = found if found else CarFallback.rim(i)
	return _rims[i]


# ------------------------------------------------------------------ neon
static func _fit_neon(root: Node3D, build: Dictionary, frame: AABB) -> void:
	var on: bool = build.get("neon_on", false)
	var node := root.get_node_or_null(^"Neon") as Node3D
	if node == null:
		if not on:
			return
		node = Node3D.new(); node.name = "Neon"
		root.add_child(node)
		var pool := MeshInstance3D.new(); pool.name = "pool"
		var pm := PlaneMesh.new(); pm.size = Vector2(frame.size.x + 2.4, frame.size.z + 2.4)
		pool.mesh = pm
		pool.position = Vector3(0, 0.05, frame.get_center().z)
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pool.visibility_range_end = 220.0
		node.add_child(pool)
		var l := OmniLight3D.new(); l.name = "light"
		l.position = Vector3(0, 0.32, frame.get_center().z)
		l.omni_range = 4.4; l.omni_attenuation = 1.3; l.light_energy = 2.2; l.light_specular = 0.0
		l.light_cull_mask = 0xFFFFFFFF & ~BODY_LAYER   # lights the road, not the paint above it
		l.distance_fade_enabled = true; l.distance_fade_begin = 55.0; l.distance_fade_length = 20.0
		node.add_child(l)
	node.visible = on
	if on:
		var c: Color = build.get("neon", Color.CYAN)
		(node.get_node(^"light") as OmniLight3D).light_color = c
		(node.get_node(^"pool") as MeshInstance3D).material_override = _pool(c, frame)


static func _pool(c: Color, frame: AABB) -> ShaderMaterial:
	var key := "n%s%.1f" % [c.to_html(), frame.size.z]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://game/car/underglow.gdshader")
		m.set_shader_parameter(&"color", c)
		m.set_shader_parameter(&"plate", Vector2(frame.size.x + 2.4, frame.size.z + 2.4))
		m.set_shader_parameter(&"body", Vector2(frame.size.x, frame.size.z))
		_mats[key] = m
	return _mats[key]


# ------------------------------------------------------------------ geometry
## Body box in root space, ignoring wheels and swappable kit so it never changes with the build.
static func bounds(root: Node3D) -> AABB:
	if root.has_meta(&"bounds"):
		return root.get_meta(&"bounds")
	var out := AABB()
	for mi in ModelLib.meshes(root):
		var n := String(mi.name)
		if mi.mesh == null or n.begins_with("spin_") or n == "pool" or _is_kit(mi, root):
			continue
		var box := _to_root(mi, root) * mi.mesh.get_aabb()
		out = box if out.size == Vector3.ZERO else out.merge(box)
	if out.size.z < 1.0:
		out = AABB(Vector3(-0.95, 0.2, -2.15), Vector3(1.9, 1.15, 4.3))
	root.set_meta(&"bounds", out)
	return out


## Collision hull with tucked bumpers and cut corners, so kerbs ride under it and walls slide off it.
static func hull(root: Node3D, id: StringName) -> ConvexPolygonShape3D:
	if _hulls.has(id):
		return _hulls[id]
	var f := bounds(root)
	var w := clampf(f.size.x * 0.5, 0.7, 1.5)
	var top := f.end.y
	var z0 := f.position.z; var z1 := f.end.z
	var belt := minf(top * 0.62, 1.1)
	var pts := PackedVector3Array()
	for sx: float in [-1.0, 1.0]:
		for front: bool in [true, false]:
			var z := z0 if front else z1
			var inward := 1.0 if front else -1.0
			pts.append(Vector3(sx * (w - 0.12), 0.25, z + inward * 0.55))
			for y: float in [0.46, belt]:
				pts.append(Vector3(sx * w, y, z + inward * 0.42))
				pts.append(Vector3(sx * (w - 0.42), y, z))
			pts.append(Vector3(sx * (w - 0.3), top - 0.05, lerpf(z0, z1, 0.36 if front else 0.74)))
	var s := ConvexPolygonShape3D.new()
	s.points = pts
	_hulls[id] = s
	return s


static func _is_kit(n: Node, root: Node) -> bool:
	while n and n != root:
		for slot: StringName in Db.KIT_SLOTS:
			if String(n.name).begins_with(String(slot) + "_"):
				return true
		n = n.get_parent()
	return false


static func _to_root(n: Node3D, root: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var p: Node = n
	while p and p != root:
		if p is Node3D: t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


static func _has_uv(m: Mesh, s: int) -> bool:
	return m is ArrayMesh and ((m as ArrayMesh).surface_get_format(s) & Mesh.ARRAY_FORMAT_TEX_UV) != 0
