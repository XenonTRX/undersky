extends Node3D
## Firing range: every weapon and every effect, one after the other, photographed against the dusk.
##   tools/run.sh --scene=res://tests/bots/combat_range.tscn --out=/tmp/fx/r          all of them
##   ... --only=lance,undertow                                                         just these
const CRUISING := 60.0
var me: Ship
var cam: Camera3D
var foes: Array[Node3D] = []
var home := Vector3(0, 400, 0)


func _ready() -> void:
	Entities.bind_world(self)
	var sky: Node = (load("res://game/world/sky.tscn") as PackedScene).instantiate()
	add_child(sky)
	for e: WorldEnvironment in sky.find_children("*", "WorldEnvironment", true, false): # stand-in cloud sea while the real sky is being made
		var m := e.environment.sky.sky_material as ProceduralSkyMaterial
		if m: m.ground_bottom_color = Color(0.3, 0.16, 0.36); m.ground_horizon_color = Color(0.85, 0.42, 0.45)
	cam = Camera3D.new()
	cam.far = 20000.0; cam.fov = 75.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam); cam.make_current()
	Combat.effects.find_sun()
	_run.call_deferred()


func _run() -> void:
	await ticks(20)
	var only := Dev.opt("only").split(",", false)
	for m: Dictionary in get_method_list():
		var n := String(m.name)
		if n.begins_with("show_") and (only.is_empty() or n.trim_prefix("show_") in only):
			await reset()
			await call(n)
	Dev.finish(true, "range done")


func ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame


func reset() -> void:
	Combat.sim.clear(); Combat.effects.clear()
	for id: int in Entities.by_id.keys(): Entities.despawn(id)
	foes.clear()
	await ticks(2)
	me = Entities.spawn(&"ship", {id = &"kestrel", faction = Tuning.FACTION_CREW, xform = Transform3D(Basis.IDENTITY, home)})
	await ticks(1)


func foe(id: StringName, at: Vector3, yaw: float = 0.0, faction: StringName = Tuning.FACTION_PIRATE) -> Ship:
	var s: Ship = Entities.spawn(&"ship", {id = id, faction = faction, xform = Transform3D(Basis(Vector3.UP, yaw), home + at)})
	foes.append(s)
	return s


func look(from: Vector3, at: Vector3) -> void:
	cam.look_at_from_position(home + from, home + at)


func chase() -> void: look(Vector3(0, 7.0, 20), Vector3(0, 0, -60))


func shoot(weapon: StringName, at: Vector3, target: int = 0, x: float = 3.0) -> void:
	var m := me.global_position + Vector3(x, -0.4, -4.5)
	Combat.fire(me, weapon, m, m.direction_to(home + at), target)


func volley(weapon: StringName, at: Vector3, frames: int, refire: float, target: int = 0) -> void:
	var gap := int(refire * 60.0)
	for i in frames:
		if i % gap == 0: shoot(weapon, at, target, 3.0)
		if i % gap == gap / 2: shoot(weapon, at, target, -3.0)
		await ticks(1)


func shot(tag: String) -> void: await Dev.shot(tag)


# ------------------------------------------------------------------ guns
func show_pulse() -> void:
	foe(&"dart", Vector3(8, 6, -150), 0.6)
	chase()
	await volley(&"pulse", Vector3(20, 6, -500), 36, 0.14)
	await shot("pulse_chase")
	look(Vector3(18, 9, -132), Vector3(6, 6, -152))
	await volley(&"pulse", Vector3(8, 6, -150), 34, 0.14)
	await shot("pulse_hit")


func show_autocannon() -> void:
	var f := foe(&"hulk", Vector3(-10, 4, -160), 0.9)
	f.shield = 0.0
	chase()
	await volley(&"autocannon", Vector3(12, 6, -500), 43, 0.17)
	await shot("autocannon_chase")
	look(Vector3(8, 9, -128), Vector3(-9, 4, -160))
	f.shield = 0.0
	await volley(&"autocannon", Vector3(-10, 4, -160), 38, 0.17)
	await shot("autocannon_hit")


func show_scatter() -> void:
	var f := foe(&"dart", Vector3(4, 3, -70), 0.4)
	f.shield = 0.0
	chase()
	shoot(&"scatter", Vector3(4, 3, -70)); shoot(&"scatter", Vector3(4, 3, -70), 0, -3.0)
	await ticks(4)
	await shot("scatter_muzzle")
	await ticks(4)
	await shot("scatter_hit")


func show_lance() -> void:
	var f := foe(&"hulk", Vector3(20, 8, -260), 0.7)
	chase()
	shoot(&"lance", Vector3(20, 8, -260))
	await ticks(4)
	await shot("lance_chase")
	await ticks(30)
	look(Vector3(45, 16, -215), Vector3(16, 8, -262))
	f.shield = 0.0
	shoot(&"lance", Vector3(20, 8, -260))
	await ticks(5)
	await shot("lance_hit")


func show_singer() -> void:
	var f := foe(&"dart", Vector3(40, 20, -230), 0.4)
	chase()
	await volley(&"singer", Vector3(-10, 0, -200), 50, 0.3, f.entity_id)
	await shot("singer_chase")
	look(Vector3(-14, 10, -70), Vector3(16, 10, -120))
	await volley(&"singer", Vector3(-10, 0, -200), 34, 0.3, f.entity_id)
	await shot("singer_side")


func show_glasswind() -> void:
	foe(&"dart", Vector3(-26, 6, -400), 0.4); foe(&"dart", Vector3(30, 14, -420), 0.4)
	chase()
	await volley(&"glasswind", Vector3(0, 8, -400), 46, 0.42)
	await shot("glasswind_chase")
	look(Vector3(34, 14, -120), Vector3(0, 6, -200))
	await volley(&"glasswind", Vector3(0, 8, -260), 34, 0.42)
	await shot("glasswind_split")


func show_undertow() -> void:
	foe(&"dart", Vector3(-30, 14, -210), 0.4); foe(&"dart", Vector3(46, -10, -240), 2.0); foe(&"hulk", Vector3(20, 30, -250), 1.0)
	chase()
	shoot(&"undertow", Vector3(0, 8, -240))
	await ticks(24)
	await shot("undertow_seed")
	await ticks(70)
	await shot("undertow_well")
	look(Vector3(90, 40, -130), Vector3(5, 8, -235))
	await ticks(60)
	await shot("undertow_side")
	await ticks(65)
	await shot("undertow_burst")


# ------------------------------------------------------------------ missiles
func show_dart() -> void:
	var f := foe(&"dart", Vector3(60, 24, -330), 1.2)
	f.input.throttle = 0.5
	chase()
	shoot(&"dart", Vector3(0, 0, -300), f.entity_id)
	await ticks(16)
	shoot(&"dart", Vector3(0, 0, -300), f.entity_id, -3.0)
	await ticks(44)
	await shot("dart_chase")
	look(Vector3(10, 16, -190), Vector3(50, 20, -330))
	await ticks(52)
	await shot("dart_side")


func show_disruptor() -> void:
	var f := foe(&"dart", Vector3(20, 10, -240), 0.7)
	chase()
	shoot(&"disruptor", Vector3(-30, 0, -200), f.entity_id)
	await ticks(38)
	await shot("disruptor_chase")
	look(Vector3(-14, 16, -190), Vector3(16, 10, -238))
	while Combat.missiles_tracking(f.entity_id) > 0: await ticks(1)
	await ticks(7)
	await shot("disruptor_hit")


func show_swarm() -> void:
	var f := foe(&"hulk", Vector3(20, 16, -420), 0.7)
	chase()
	shoot(&"swarm", Vector3(20, 10, -420), f.entity_id)
	await ticks(34)
	await shot("swarm_launch")
	await ticks(30)
	await shot("swarm_chase")
	look(Vector3(60, 34, -330), Vector3(16, 14, -410))
	while Combat.missiles_tracking(f.entity_id) > 3: await ticks(1)
	await ticks(6)
	await shot("swarm_hit")


func show_stormseed() -> void:
	look(Vector3(14, 6, 26), Vector3(0, 0, 40))
	shoot(&"stormseed", Vector3(0, 0, -100), 0, 0.0)
	await ticks(100)
	look(Vector3(7, 3, 20), Vector3(0, -0.4, 13))
	await ticks(4)
	await shot("stormseed_armed")
	look(Vector3(-70, 36, 120), Vector3(10, 0, 20))
	foe(&"dart", Vector3(30, 8, 40), 0.7); foe(&"dart", Vector3(64, -8, 10), 2.0); foe(&"hulk", Vector3(90, 14, -50), 1.0)
	await ticks(7)
	await shot("stormseed_chain")


# ------------------------------------------------------------------ destruction
func show_kill() -> void:
	var f := foe(&"lancer", Vector3(0, 4, -60), 1.2, Tuning.FACTION_LAW)
	f.linear_velocity = Vector3(40, 0, 0)
	look(Vector3(10, 10, -10), Vector3(6, 4, -60))
	Entities.damage(f.entity_id, {amount = 9999.0, source = me.entity_id})
	await ticks(5)
	await shot("kill_a")
	await ticks(16)
	await shot("kill_b")
	await ticks(50)
	await shot("kill_c")


func show_freighter() -> void:
	var f := foe(&"freighter", Vector3(0, 0, -260), 1.1, Tuning.FACTION_CIVIL)
	look(Vector3(40, 40, -90), Vector3(0, 0, -260))
	Entities.damage(f.entity_id, {amount = 9999.0, source = me.entity_id})
	await ticks(8)
	await shot("freighter_a")
	await ticks(40)
	await shot("freighter_b")
	await ticks(110)
	await shot("freighter_c")


func show_car() -> void:
	var street := StaticBody3D.new()
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(200, 2, 200); cs.shape = bx
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.08, 0.08, 0.1); mat.roughness = 0.25; bm.material = mat; mi.mesh = bm
	street.add_child(cs); street.add_child(mi); street.position = home + Vector3(0, -31, -40)
	add_child(street)
	var c := Entities.spawn(&"car", {id = &"cruiser", faction = Tuning.FACTION_LAW, xform = Transform3D(Basis.IDENTITY, home + Vector3(0, -29.6, -40))})
	await ticks(20)
	look(Vector3(7, -26, -24), Vector3(0, -28.5, -40))
	Entities.damage(c.entity_id, {amount = 9999.0, source = me.entity_id})
	await ticks(5)
	await shot("car_a")
	await ticks(22)
	await shot("car_b")
	await ticks(60)
	await shot("car_c")
	street.queue_free()


# ------------------------------------------------------------------ named effects and crates
func show_effects() -> void:
	look(Vector3(0, 6, 0), Vector3(0, 3, -60))
	me.global_position += Vector3(0, -200, 0)
	var x := -42.0
	for e: StringName in [&"spark", &"shield_hit", &"hull_hit", &"smoke", &"water", &"pickup", &"warp", &"flare"]:
		Combat.fx.rpc(e, home + Vector3(x, 2, -45), 2.0 if e != &"warp" else 0.4)
		x += 12.0
	await ticks(8)
	await shot("effects_a")
	await ticks(18)
	await shot("effects_b")


func show_explosions() -> void:
	look(Vector3(0, 6, 0), Vector3(0, 3, -60))
	me.global_position += Vector3(0, -200, 0)
	Combat.fx.rpc(&"explosion", home + Vector3(-50, 0, -60), 4.0)
	Combat.fx.rpc(&"explosion", home + Vector3(-22, 0, -60), 9.0)
	Combat.fx.rpc(&"explosion", home + Vector3(25, 0, -75), 16.0)
	Combat.fx.rpc(&"emp", home + Vector3(70, 0, -80), 14.0)
	for i in 4:
		await ticks([3, 9, 20, 50][i])
		await shot("explosions_%s" % "abcd"[i])


func show_pickup() -> void:
	me.global_position = home + Vector3(-14, 0, -20)
	me.owner_peer = 1
	Entities.spawn(&"pickup", {pos = home + Vector3(30, 4, -60), loot = 500, label = "Test crate"})
	Entities.spawn(&"pickup", {pos = home + Vector3(14, 1, -2), loot = 500, ttl = 0.0, label = "Test crate", item = &"scatter", category = "guns"})
	look(Vector3(8, 6, 10), Vector3(6, 0, -30))
	await ticks(24)
	await shot("pickup_beam")
