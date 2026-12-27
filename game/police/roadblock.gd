class_name Roadblock
extends Node3D
## Barriers, flares and maybe a spike strip across a road, built on every peer from the same few numbers. The parked cars are
## ordinary units and are not part of this. There is always one gap a car fits through: that is where the choice is.
## The barriers are loose, light and simulated by each peer for itself, so ploughing through them is quick and satisfying.

const CAR_LENGTH := 4.75
const BARRIER := 3.0
const STRIP_DEPTH := 0.9
static var _spikes: ArrayMesh
static var _flare: ArrayMesh
var id := 0
var strip := Vector2.ZERO           ## from, to across the road (x), empty = no strip
var strip_z := 0.0
var life := 60.0
var _done := {}


## Plans a block across a road. Pure arithmetic, so it can be tested without a world.
## half: metres from the centre line to the edge of the pavement. lane: carriageway half width. Returns
## {gap: centre, gap_w: width, cars: [u...], barriers: [u...], strip: Vector2 or ZERO}. u runs left to right across the road.
static func layout(half: float, lane: float, cars: int, gap_w: float, spikes: bool, rng: RandomNumberGenerator) -> Dictionary:
	var reach := maxf(lane - gap_w * 0.5 - 0.3, 0.0)
	var gap := rng.randf_range(-reach, reach)
	var out := {gap = gap, gap_w = gap_w, cars = [], barriers = [], strip = Vector2.ZERO}
	var sides: Array = [[gap - gap_w * 0.5, -1.0, gap - gap_w * 0.5 + half], [gap + gap_w * 0.5, 1.0, half - gap - gap_w * 0.5]]
	if float(sides[0][2]) < float(sides[1][2]): sides.reverse()
	var left := cars
	for pass_n in 3:
		for s: Array in sides:                    # cars stand next to the gap, the bigger side gets the odd one
			if left > 0 and float(s[2]) >= CAR_LENGTH:
				out.cars.append(float(s[0]) + float(s[1]) * CAR_LENGTH * 0.5)
				s[0] = float(s[0]) + float(s[1]) * CAR_LENGTH; s[2] = float(s[2]) - CAR_LENGTH
				left -= 1
	for s: Array in sides:
		var n := int(ceil((float(s[2]) - 1.0) / BARRIER)) if float(s[2]) > 1.4 else 0
		for i in n:
			out.barriers.append(float(s[0]) + float(s[1]) * float(s[2]) * (i + 0.5) / n)
	if spikes: out.strip = Vector2(gap - gap_w * 0.5 - 0.6, gap + gap_w * 0.5 + 0.6)
	return out


## data: {id, t (centre of the block, -Z = where the suspects come from), plan, life}
static func build(data: Dictionary) -> Roadblock:
	var b := Roadblock.new()
	b.id = data.id; b.life = data.life
	b.transform = data.t
	b.set_meta(&"plan", data.plan)
	return b


func _ready() -> void:
	add_to_group(&"roadblocks")
	var plan: Dictionary = get_meta(&"plan")
	for u: float in plan.barriers: _barrier(u)
	var g: float = plan.gap; var w: float = plan.gap_w
	for u: float in [g - w * 0.5 - 0.2, g + w * 0.5 + 0.2]:
		_flare_at(Vector3(u, 0, -5.0)); _flare_at(Vector3(u, 0, -11.0))
	strip = plan.strip
	if strip != Vector2.ZERO:
		strip_z = 6.5
		if _spikes == null: _make_spikes()
		var n := maxi(roundi((strip.y - strip.x) / 0.9), 1)
		for i in n:
			var mi := MeshInstance3D.new()
			mi.mesh = _spikes
			var p := _ground(Vector3(lerpf(strip.x, strip.y, (i + 0.5) / n), 0, strip_z))
			mi.position = p + Vector3.UP * 0.02
			mi.scale.x = (strip.y - strip.x) / n / 0.9
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 160.0
			add_child(mi)


func _ground(p: Vector3) -> Vector3:
	var from := global_transform * (p + Vector3.UP * 2.5)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 6.0, Tuning.LAYER_WORLD))
	return p if hit.is_empty() else to_local(hit.position)


func _barrier(u: float) -> void:
	var rb := RigidBody3D.new()
	rb.mass = 95.0; rb.collision_layer = Tuning.LAYER_PROPS
	rb.collision_mask = Tuning.LAYER_WORLD | Tuning.LAYER_CARS | Tuning.LAYER_PROPS
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = Vector3(2.9, 1.0, 0.6)
	cs.shape = bs; cs.position.y = 0.52
	rb.add_child(cs)
	rb.add_child(ModelLib.instance("res://assets/models/city/barrier.glb", Vector3(3.0, 1.0, 0.6), Color("d8772a")))
	rb.position = _ground(Vector3(u, 0, 0)) + Vector3.UP * 0.05
	rb.rotation.y = randf_range(-0.08, 0.08)
	add_child(rb)


func _flare_at(p: Vector3) -> void:
	if _flare == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var bm := BoxMesh.new(); bm.size = Vector3(0.34, 0.07, 0.07)
		st.append_from(bm, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)))
		var m := StandardMaterial3D.new()
		m.albedo_color = Color.BLACK; m.emission_enabled = true; m.emission = Color("ff3a1c"); m.emission_energy_multiplier = 16.0
		st.set_material(m)
		_flare = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _flare
	mi.position = _ground(p) + Vector3.UP * 0.01
	mi.rotation.y = randf() * TAU
	add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = Color("ff4a22"); l.light_energy = 2.2; l.omni_range = 9.0; l.position = mi.position + Vector3.UP * 0.5
	l.distance_fade_enabled = true; l.distance_fade_begin = 130.0; l.distance_fade_length = 30.0
	add_child(l)


## A folding strip: dark slats with a row of bright points, so it reads at speed.
static func _make_spikes() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := BoxMesh.new(); base.size = Vector3(0.86, 0.035, STRIP_DEPTH)
	st.append_from(base, 0, Transform3D.IDENTITY)
	var dark := StandardMaterial3D.new(); dark.albedo_color = Color(0.03, 0.03, 0.035); dark.roughness = 0.5; dark.metallic = 0.4
	st.set_material(dark)
	_spikes = st.commit()
	st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cone := CylinderMesh.new(); cone.top_radius = 0.0; cone.bottom_radius = 0.035; cone.height = 0.13; cone.radial_segments = 5; cone.rings = 1; cone.cap_bottom = false
	for x in 5:
		for z in 4:
			st.append_from(cone, 0, Transform3D(Basis.IDENTITY, Vector3((x - 2) * 0.17 + (0.08 if z & 1 else 0.0), 0.08, (z - 1.5) * 0.22)))
	var steel := StandardMaterial3D.new(); steel.albedo_color = Color(0.8, 0.82, 0.9); steel.metallic = 1.0; steel.roughness = 0.25
	steel.emission_enabled = true; steel.emission = Color("ff5a3a"); steel.emission_energy_multiplier = 0.7
	st.set_material(steel)
	st.commit(_spikes)


## Each peer punctures the cars it drives.
func _physics_process(dt: float) -> void:
	life -= dt
	if life <= 0.0:
		var near := Game.vehicle()
		if near == null or near.global_position.distance_to(global_position) > 180.0 or life < -40.0: queue_free()
		return
	if strip == Vector2.ZERO: return
	for c: Car in get_tree().get_nodes_in_group(&"cars"):
		if not c.is_multiplayer_authority() or _done.has(c.entity_id): continue
		if c.global_position.distance_squared_to(global_position) > 400.0: continue
		var p := to_local(c.global_position)
		if absf(p.y) > 2.0 or c.speed() < 2.0: continue
		var step := absf(global_basis.z.dot(c.linear_velocity)) * dt
		if p.x > strip.x - 0.7 and p.x < strip.y + 0.7 and absf(p.z - strip_z) < 1.7 + step:
			_done[c.entity_id] = true
			c.spike(9.0)
			Sfx.play_at(&"spike", c.global_position, 3.0)
			if c.owner_peer != 0: Heat.to_host(&"spiked", [])
