class_name Pickup
extends Node3D
## A floating loot crate. Spawn it on the host:
##   Entities.spawn(&"pickup", {xform or pos, velocity, loot: credits, label, item, category, ttl})
## item + category ("guns", "missiles", ...) hands over a part; loot is paid as well if both are set. ttl <= 0 never expires.
## repair: 0..1 of a full hull, given to the ship that takes it, with half a shield on top.
## The nearest crew ship within TRACTOR_RANGE reels it in and whoever it reaches first is paid. The host decides
## who that is and emits collected(peer) so missions can count crates. Crates are in group "pickups".

signal collected(peer: int)

const TRACTOR_RANGE := 150.0
const CAR_RANGE := 16.0
const REEL_SPEED := 95.0

var entity_id := 0
var kind: StringName = &"pickup"
var loot := 0
var label := "Salvage"
var item: StringName = &""
var category := ""
var repair := 0.0
var ttl := 180.0
var spawn_data: Dictionary = {}
var vel := Vector3.ZERO
var puller := 0                     ## entity reeling it in, 0 = drifting
var taken := false
var smoother := NetSmoother.new()
var _age := 0.0
var _look_t := 0.0
var _pulse := 0.0
var _pull := 0.0
var _crate: Node3D
var _beam: MeshInstance3D
var _color := Color(1.0, 0.74, 0.3)

static var _mesh: ArrayMesh
static var _shell: StandardMaterial3D


func setup(data: Dictionary) -> void:
	spawn_data = data
	loot = int(data.get("loot", 0))
	item = StringName(data.get("item", &""))
	category = String(data.get("category", ""))
	label = String(data.get("label", "Salvage"))
	repair = float(data.get("repair", 0.0))
	ttl = float(data.get("ttl", 180.0))
	vel = data.get("velocity", Vector3.ZERO)
	transform = data.get("xform", Transform3D(Basis.IDENTITY, data.get("pos", Vector3.ZERO)))
	if item != &"": _color = Color(0.36, 0.85, 1.0)
	if repair > 0.0: _color = Color(0.4, 1.0, 0.5)


func _ready() -> void:
	add_to_group(&"pickups")
	if _mesh == null:
		_build()
	_crate = Node3D.new()
	add_child(_crate)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color.BLACK
	glow.emission_enabled = true; glow.emission = _color; glow.emission_energy_multiplier = 3.5
	var body := MeshInstance3D.new()
	body.mesh = _mesh
	body.set_surface_override_material(0, _shell)
	body.set_surface_override_material(1, glow)
	_crate.add_child(body)
	_beam = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.5; c.bottom_radius = 1.9; c.height = 1.0; c.radial_segments = 20; c.rings = 1; c.cap_top = false; c.cap_bottom = false
	_beam.mesh = c
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/fx_tractor.gdshader")
	m.set_shader_parameter(&"noise_tex", load("res://assets/shaders/fx_noise.png"))
	m.set_shader_parameter(&"color", _color)
	_beam.material_override = m
	_beam.top_level = true; _beam.visible = false
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_beam)


## A cargo pod: chamfered hull, corner guards, and two light bands so it reads as "yours" from far away.
static func _build() -> void:
	var hull := FxMeshes.Solid.new()
	var light := FxMeshes.Solid.new()
	var ring := func(r: float, chamfer: float, z: float) -> PackedVector3Array:
		var k := r - chamfer
		return PackedVector3Array([Vector3(r, -k, z), Vector3(r, k, z), Vector3(k, r, z), Vector3(-k, r, z), Vector3(-r, k, z), Vector3(-r, -k, z), Vector3(-k, -r, z), Vector3(k, -r, z)])
	# z, radius, goes to the light surface
	var profile := [[-1.75, 0.62, false], [-1.55, 1.05, false], [-1.0, 1.05, false], [-0.98, 0.96, true], [-0.72, 0.96, false], [-0.7, 1.12, false], [0.7, 1.12, false],
		[0.72, 0.96, true], [0.98, 0.96, false], [1.0, 1.05, false], [1.55, 1.05, false], [1.75, 0.62, false]]
	for i in profile.size() - 1:
		var a: PackedVector3Array = ring.call(profile[i][1], 0.3, profile[i][0])
		var b: PackedVector3Array = ring.call(profile[i + 1][1], 0.3, profile[i + 1][0])
		var into: FxMeshes.Solid = light if profile[i][2] else hull
		for k in 8:
			into.quad(a[k], b[k], b[(k + 1) % 8], a[(k + 1) % 8], 0.0)
	for z: float in [-1.75, 1.75]:
		var c: PackedVector3Array = ring.call(0.62, 0.3, z)
		for k in 8:
			if z < 0.0: light.tri(Vector3(0, 0, z), c[k], c[(k + 1) % 8], 0.0)
			else: light.tri(Vector3(0, 0, z), c[(k + 1) % 8], c[k], 0.0)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.27, 1.27]:
				hull.box(Vector3(x * 0.88, y * 0.88, z), Vector3(0.24, 0.24, 0.2), 0.0)
	_mesh = hull.done()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, light.done().surface_get_arrays(0))
	_shell = StandardMaterial3D.new()
	_shell.albedo_color = Color(0.24, 0.23, 0.3); _shell.metallic = 0.6; _shell.roughness = 0.42


func velocity() -> Vector3: return vel if is_multiplayer_authority() else smoother.velocity


func _physics_process(delta: float) -> void:
	_age += delta
	if not is_multiplayer_authority():
		global_transform = smoother.sample(global_transform)
		return
	if taken:
		return
	if ttl > 0.0 and _age > ttl:
		taken = true
		Entities.despawn(entity_id)
		return
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.15
		puller = _nearest_crew()
	var who := Entities.get_entity(puller)
	if who == null:
		vel *= exp(-0.8 * delta)
	else:
		var rel := who.global_position - global_position
		var d := rel.length()
		if d < _reach_of(who):
			taken = true
			Entities.event(entity_id, &"collected", [int(who.owner_peer)])
			Entities.despawn.call_deferred(entity_id)
			return
		var want: Vector3 = who.velocity() + rel / maxf(d, 0.01) * lerpf(REEL_SPEED, REEL_SPEED * 0.4, d / TRACTOR_RANGE)
		vel = vel.lerp(want, 1.0 - exp(-4.0 * delta))
	global_position += vel * delta


func _nearest_crew() -> int:
	var best := 0
	var best_d := INF
	for e: Variant in Entities.by_id.values():
		if not is_instance_valid(e) or int(e.get(&"owner_peer") if e.get(&"owner_peer") != null else 0) <= 0:
			continue
		if (e is Ship and e.state == Ship.State.DEAD) or (e is Car and e.dead):
			continue
		var d: float = e.global_position.distance_to(global_position)
		if d < (TRACTOR_RANGE if e is Ship else CAR_RANGE) and d < best_d:
			best_d = d; best = e.entity_id
	return best


static func _reach_of(e: Node3D) -> float:
	return float(e.stats.get("length", 13.0)) * 0.5 + 4.0 if e is Ship else 4.5


func _process(delta: float) -> void:
	_crate.rotation = Vector3(sin(_age * 0.6) * 0.3, _age * 0.7, cos(_age * 0.5) * 0.25)
	_crate.position.y = sin(_age * 1.3) * 0.4
	var dying := ttl > 0.0 and ttl - _age < 10.0
	_crate.visible = not dying or fmod(_age * lerpf(6.0, 2.0, clampf((ttl - _age) / 10.0, 0, 1)), 1.0) < 0.7
	_pulse -= delta
	if _pulse <= 0.0 and puller == 0 and Combat.effects.visible_from_here(global_position, 2500.0): # a beacon you can steer by
		_pulse = 1.1
		Combat.effects.glow(CombatFx.Glow.FLARE, global_position, 5.0, 7.0, 1.0, _color, 0.5, velocity())
		Combat.effects.glow(CombatFx.Glow.RING, global_position, 1.5, 6.0, 0.9, _color, 0.35, velocity())
	var who := Entities.get_entity(puller)
	_pull = move_toward(_pull, 1.0 if who else 0.0, delta * 4.0)
	_beam.visible = _pull > 0.01 and who != null
	if _beam.visible:
		var a := who.get_global_transform_interpolated().origin
		var b := get_global_transform_interpolated().origin
		var run := b - a
		var up := run.normalized()
		var side := up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()
		_beam.global_transform = Transform3D(Basis(side, -run, side.cross(-up)), (a + b) * 0.5) # wide end on the crate
		(_beam.material_override as ShaderMaterial).set_shader_parameter(&"strength", _pull * 1.6)


func on_net_event(event_name: StringName, args: Array) -> void:
	if event_name != &"collected":
		return
	taken = true
	var peer: int = args[0]
	Combat.fx(&"pickup", global_position, 1.0)
	if peer == Net.my_id():
		_pay()
	if Net.is_host():
		collected.emit(peer)


func _pay() -> void:
	var credits := loot
	if repair > 0.0 and Game.player and Game.player.ship: Game.player.ship.patch(repair); Events.notify.emit("Hull patched  +%d%%" % roundi(repair * 100.0), &"good")
	if item != &"" and category != "":
		var info: Dictionary = (Db.MISSILES if category == "missiles" else Db.GUNS if category == "guns" else Db.SHARDS if category == "shards"
			else Db.REACTORS if category == "reactors" else Db.SHIELDS if category == "shields" else Db.GADGETS).get(item, {})
		if Profile.has_part(category, item):
			credits += int(info.get("price", 0)) / 2 # a spare is worth what the fence gives you
		else:
			Profile.add_part(category, item)
			Events.notify.emit("Salvaged %s" % info.get("name", label), &"good")
	if credits > 0:
		Profile.earn(credits, label)


func net_write() -> Array: return [global_position, vel, puller]


func net_read(s: Array) -> void:
	smoother.push(s[0], Quaternion.IDENTITY, s[1])
	vel = s[1]; puller = s[2]
