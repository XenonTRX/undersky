extends Node
## Weapons, driven tick by tick against dummies so results are quick and repeatable.

const DT := 1.0 / 60.0

## Moves on rails and remembers what hit it.
class Dummy:
	extends Node3D
	var entity_id := 0
	var kind: StringName = &"dummy"
	var faction: StringName = Tuning.FACTION_PIRATE
	var stats := {length = 13.0}
	var shield := 0.0
	var owner_peer := 0
	var flare_until := 0.0
	var vel := Vector3.ZERO
	var hits: Array = []
	var weave := 0.0        ## deg/s of turn, reversing every 1.1 s
	var age := 0.0
	func velocity() -> Vector3: return vel
	func take_damage(info: Dictionary) -> void: hits.append(info)
	func taken() -> float: return hits.reduce(func(a: float, h: Dictionary) -> float: return a + h.amount, 0.0)
	func step() -> void:
		age += DT
		if weave > 0.0:
			var side := 1.0 if fmod(age, 2.2) < 1.1 else -1.0
			vel = vel.rotated(Vector3(0.3, 1, 0).normalized(), deg_to_rad(weave) * side * DT)
			look_at_from_position(position, position + vel)
		position += vel * DT

var all: Array[Dummy] = []
var next_id := 900000


func begin() -> void:
	Combat.set_physics_process(false)
	Combat.sim.clear()
	Combat.effects.clear()


func end() -> void:
	for d in all:
		Entities.by_id.erase(d.entity_id)
		Combat.sim.forget(d.entity_id)
		d.queue_free()
	all.clear()
	Combat.sim.clear()
	Combat.effects.clear()
	Combat.set_physics_process(true)


func dummy(at: Vector3, vel := Vector3.ZERO, faction := Tuning.FACTION_PIRATE, length := 13.0) -> Dummy:
	var d := Dummy.new()
	next_id += 1
	d.entity_id = next_id; d.faction = faction; d.vel = vel; d.stats = {length = length}
	add_child(d)
	d.global_position = at
	Entities.by_id[d.entity_id] = d
	all.append(d)
	return d


func run(ticks: int) -> void:
	for i in ticks:
		Combat.sim.tick(DT)
		Combat.effects.tick(Combat.sim.clock)
		for d in all: d.step()


func test_led_shots_hit_moving_targets() -> String:
	begin()
	var fired := 0
	var landed := 0
	for v: Vector3 in [Vector3(80, 0, 0), Vector3(-60, 40, 30), Vector3(0, 0, 80), Vector3(145, 0, 0), Vector3(0, 80, -80)]:
		for sv: Vector3 in [Vector3.ZERO, Vector3(0, 0, -80), Vector3(70, 20, 0)]:
			var me := dummy(Vector3.ZERO, sv, Tuning.FACTION_CREW)
			var foe := dummy(Vector3(40, 30, -420), v)
			var aim: Vector3 = Combat.lead(Vector3.ZERO, sv, foe.position, v, 650.0)
			for i in 4:
				Combat.fire(me, &"pulse", Vector3.ZERO, aim)
			run(90)
			fired += 4; landed += foe.hits.size() # a tick's hits are billed together
			if foe.taken() >= 14.0 * 3: landed += 4 - foe.hits.size()
			for d: Dummy in [me, foe]: d.position = Vector3(0, 9000, 0)
	end()
	return "" if landed >= fired * 0.95 else "%d of %d led shots landed" % [landed, fired]


func test_nothing_tunnels() -> Array:
	var bad := []
	begin()
	var missed := 0
	for i in 60: # closing at 780 + 300 + 300 m/s on something 1 m thick, at every sub-tick phase
		var me := dummy(Vector3(i * 200.0, 0, 0), Vector3(0, 0, -300), Tuning.FACTION_CREW)
		var foe := dummy(Vector3(i * 200.0, 0, -500.0 - i * 0.71), Vector3(0, 0, 300), Tuning.FACTION_PIRATE, 1.1)
		foe.set_meta(&"victim", true)
		Combat.sim.weapons[&"autocannon"].spread = 0.0
		Combat.fire(me, &"autocannon", me.position, Vector3.FORWARD)
	run(60)
	Combat.sim.weapons[&"autocannon"].spread = deg_to_rad(Db.GUNS[&"autocannon"].spread)
	for d in all:
		if d.has_meta(&"victim") and d.hits.size() != 1: missed += 1
	if missed > 0: bad.append("%d of 60 head-on slugs passed through a target" % missed)
	end()
	# and scenery: a 20 cm wall across the line of fire, the target beyond reach of any blast
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = Vector3(400, 400, 0.2); cs.shape = box
	wall.add_child(cs); wall.position = Vector3(0, -3000, -300.3)
	add_child(wall)
	await get_tree().physics_frame
	await get_tree().physics_frame
	begin()
	var me2 := dummy(Vector3(0, -3000, 0), Vector3(0, 0, -80), Tuning.FACTION_CREW)
	var behind := dummy(Vector3(0, -3000, -350), Vector3.ZERO, Tuning.FACTION_PIRATE, 40.0)
	for w: StringName in [&"pulse", &"autocannon", &"scatter", &"lance", &"singer", &"glasswind", &"dart", &"swarm", &"disruptor"]:
		for i in 5:
			Combat.fire(me2, w, me2.position + Vector3(i, 0, 0), Vector3.FORWARD, behind.entity_id)
		run(4)
	run(400)
	for h: Dictionary in behind.hits:
		bad.append("%s reached a target behind a wall" % h.type)
		break
	end()
	wall.queue_free()
	return bad


## Share of missiles that connect with a pilot reversing hard turns, from a spread of launch positions.
func _hit_rate(weapon: StringName, flares: bool, shots: int = 40) -> float:
	begin()
	var hits := 0
	var count: int = Combat.sim.weapons[weapon].count
	for i in shots:
		var a := TAU * i / shots
		var me := dummy(Vector3(0, 0, 0), Vector3.ZERO, Tuning.FACTION_CREW)
		var at := Vector3(sin(a) * 60.0, cos(a) * 60.0, -500.0)
		var foe := dummy(at, Vector3(cos(a * 3.0), 0.2, sin(a * 3.0)).normalized() * 80.0)
		foe.weave = 70.0
		foe.age = i * 0.137
		Combat.fire(me, weapon, Vector3.ZERO, at, foe.entity_id)
		run(60)
		if flares: foe.flare_until = Time.get_ticks_msec() / 1000.0 + 5.0 + i
		run(420)
		var full: float = Combat.sim.weapons[weapon].dmg * 0.95
		for h: Dictionary in foe.hits: hits += int(round(h.amount / full)) if count > 1 else 1
		for d: Dummy in [me, foe]: d.position = Vector3(0, 90000, 0); d.vel = Vector3.ZERO; d.weave = 0.0
	end()
	return float(hits) / (shots * count)


func test_missiles_beat_weaving_but_not_flares() -> Array:
	var bad := []
	var out := []
	for w: StringName in [&"dart", &"disruptor", &"swarm"]:
		var n := 16 if w == &"swarm" else 40
		var clean := _hit_rate(w, false, n)
		var flared := _hit_rate(w, true, n)
		out.append("%s %d%%/%d%%" % [w, clean * 100, flared * 100])
		if clean < 0.55: bad.append("%s hits a weaving target only %d%% of the time" % [w, clean * 100])
		if flared > 0.45: bad.append("%s still hits %d%% through flares" % [w, flared * 100])
	print("[combat] missile hit rate, weaving/with flares: ", ", ".join(out))
	return bad


func test_shield_and_hull_multipliers() -> Array:
	var bad := []
	var slug := {amount = 100.0, shield_mult = 0.6, hull_mult = 1.4}
	if not Combat.split_damage(slug, 1000.0).is_equal_approx(Vector2(60, 0)): bad.append("all on shield: %s" % Combat.split_damage(slug, 1000.0))
	if not Combat.split_damage(slug, 0.0).is_equal_approx(Vector2(0, 140)): bad.append("all on hull: %s" % Combat.split_damage(slug, 0.0))
	if not Combat.split_damage(slug, 30.0).is_equal_approx(Vector2(30, 70)): bad.append("breaking through: %s" % Combat.split_damage(slug, 30.0))
	if not Combat.split_damage({amount = 50.0}, 20.0).is_equal_approx(Vector2(20, 30)): bad.append("defaults")
	begin()
	var me := dummy(Vector3.ZERO, Vector3.ZERO, Tuning.FACTION_CREW)
	for w: StringName in [&"autocannon", &"lance", &"pulse"]:
		var foe := dummy(Vector3(0, 0, -200))
		Combat.fire(me, w, Vector3.ZERO, Vector3.FORWARD)
		run(40)
		var want: Dictionary = Db.GUNS[w]
		if foe.hits.size() != 1: bad.append("%s hit %d times" % [w, foe.hits.size()])
		elif foe.hits[0].shield_mult != want.get("shield_mult", 1.0) or foe.hits[0].hull_mult != want.get("hull_mult", 1.0) or foe.hits[0].type != w or foe.hits[0].amount != want.dmg:
			bad.append("%s sent %s" % [w, foe.hits[0]])
		foe.position = Vector3(0, 9000, 0)
	end()
	return bad


func test_crew_cannot_hurt_crew() -> Array:
	var bad := []
	begin()
	var me := dummy(Vector3.ZERO, Vector3.ZERO, Tuning.FACTION_CREW)
	var friend := dummy(Vector3(0, 0, -100), Vector3.ZERO, Tuning.FACTION_CREW)
	var foe := dummy(Vector3(0, 0, -250))
	for w: StringName in Db.GUNS.keys() + Db.MISSILES.keys():
		foe.hits.clear()
		if w == &"stormseed": continue
		Combat.fire(me, w, Vector3(0, 0, -6), Vector3.FORWARD, foe.entity_id)
		run(330)
		if foe.hits.is_empty(): bad.append("%s did not reach the enemy behind a friend" % w)
	Combat.explode(friend.position, 40.0, 100.0, me.entity_id)
	if not friend.hits.is_empty(): bad.append("friend was hurt by %s" % friend.hits[0].type)
	end()
	return bad


func test_missile_warnings_and_shooting_them_down() -> Array:
	var bad := []
	begin()
	var foe := dummy(Vector3(0, 0, -600))
	var me := dummy(Vector3.ZERO, Vector3.ZERO, Tuning.FACTION_CREW)
	Combat.fire(foe, &"dart", foe.position + Vector3(0, 0, 8), Vector3.BACK, me.entity_id)
	run(30)
	if Combat.missiles_tracking(me.entity_id) != 1: bad.append("tracking says %d" % Combat.missiles_tracking(me.entity_id))
	var list: Array = Combat.incoming(me.entity_id)
	if list.size() != 1 or list[0].distance > 600.0 or list[0].eta <= 0.0: bad.append("incoming says %s" % [list])
	if not Combat.incoming(me.entity_id, 50.0).is_empty(): bad.append("incoming ignores distance")
	for i in 40:
		if Combat.missiles_tracking(me.entity_id) == 0: break
		Combat.fire(me, &"pulse", Vector3.ZERO, Combat.incoming(me.entity_id)[0].pos)
		run(4)
	run(60)
	if Combat.missiles_tracking(me.entity_id) != 0: bad.append("could not shoot it down")
	if not me.hits.is_empty(): bad.append("it hit anyway")
	end()
	return bad


func test_special_weapons_do_their_thing() -> Array:
	var bad := []
	begin()
	var me := dummy(Vector3.ZERO, Vector3.ZERO, Tuning.FACTION_CREW)
	Combat.fire(me, &"stormseed", Vector3.ZERO, Vector3.FORWARD)
	run(80)
	var line: Array[Dummy] = [dummy(Vector3(30, 0, 20)), dummy(Vector3(100, 0, 20)), dummy(Vector3(170, 0, 20)), dummy(Vector3(900, 0, 20))]
	run(30)
	if line[0].hits.is_empty() or line[1].hits.is_empty() or line[2].hits.is_empty(): bad.append("lightning did not jump along a line of ships")
	elif line[2].taken() >= line[0].taken(): bad.append("lightning does not weaken as it jumps")
	if not line[3].hits.is_empty(): bad.append("lightning reached a ship 700 m away")
	for d in line: d.position = Vector3(0, 9000, 0)
	var foe := dummy(Vector3(0, 0, -250))
	Combat.fire(me, &"disruptor", Vector3.ZERO, Vector3.FORWARD, foe.entity_id)
	run(150)
	if foe.hits.size() != 1 or foe.hits[0].type != &"disruptor": bad.append("disruptor sent %s" % [foe.hits])
	foe.hits.clear()
	Combat.fire(me, &"glasswind", Vector3.ZERO, Vector3.FORWARD)
	run(60)
	if foe.taken() <= 26.0: bad.append("glasswind did not split into more than it was: %.0f" % foe.taken())
	end()
	# the well has to out-pull an engine
	var b := RigidBody3D.new()
	add_child(b)
	b.linear_velocity = Vector3(80, 0, 0)
	for i in 90: ShotSim.drag(b, Vector3(-60, 0, 0), 60.0, 1.0 / 3.0, DT)
	if b.linear_velocity.x > -30.0: bad.append("undertow barely slows a ship at full throttle: %s" % b.linear_velocity)
	b.queue_free()
	return bad


func test_pools_are_reused() -> Array:
	var bad := []
	begin()
	var me := dummy(Vector3.ZERO, Vector3.ZERO, Tuning.FACTION_CREW)
	var foe := dummy(Vector3(0, 0, -700))
	var volley := func() -> void:
		for i in 60:
			for w: StringName in [&"pulse", &"scatter", &"singer", &"glasswind"]:
				Combat.fire(me, w, Vector3.ZERO, Vector3(0.05, 0, -1), foe.entity_id)
			if i % 20 == 0: Combat.fire(me, &"swarm", Vector3.ZERO, Vector3.FORWARD, foe.entity_id)
			run(4)
		run(400)
	volley.call()
	var made: int = Combat.sim.made
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	volley.call()
	if Combat.sim.made != made: bad.append("made %d more shots on the second volley" % (Combat.sim.made - made))
	if Performance.get_monitor(Performance.OBJECT_NODE_COUNT) != nodes: bad.append("node count moved")
	if not Combat.sim.live.is_empty(): bad.append("%d shots never died" % Combat.sim.live.size())
	if Combat.effects.shots.in_use() != 0 or Combat.effects.bodies.in_use() != 0: bad.append("leaked %d pictures, %d missile bodies" % [Combat.effects.shots.in_use(), Combat.effects.bodies.in_use()])
	end()
	return bad


func test_crate_pays_the_first_crew_ship_once() -> Array:
	var bad := []
	var root := Node3D.new()
	add_child(root)
	Entities.bind_world(root)
	var before: int = Profile.credits()
	var crate: Pickup = Entities.spawn(&"pickup", {pos = Vector3(0, 0, -90), loot = 750, label = "Test"})
	var got: Array = []
	crate.collected.connect(func(peer: int) -> void: got.append(peer))
	var pirate := dummy(Vector3(0, 0, -80))
	var id := crate.entity_id
	for i in 200:
		if is_instance_valid(crate) and not crate.taken: crate._physics_process(DT)
	if not got.is_empty(): bad.append("a pirate collected it")
	Entities.spawn(&"ship", {id = &"kestrel", owner_peer = 1, faction = Tuning.FACTION_CREW})
	for i in 400:
		if is_instance_valid(crate) and not crate.taken: crate._physics_process(DT)
	await get_tree().process_frame
	if got != [1]: bad.append("collected by %s" % [got])
	if Profile.credits() != before + 750: bad.append("paid %d" % (Profile.credits() - before))
	if Entities.get_entity(id) != null: bad.append("crate is still there")
	Profile.data.credits = before
	Entities.clear()
	root.queue_free()
	pirate.queue_free()
	all.clear()
	return bad
