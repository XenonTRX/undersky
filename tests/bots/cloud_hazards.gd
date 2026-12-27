extends Node
## Every hazard, creature and relic, one rule at a time, with the player's own Kestrel pinned in place and kept alive.
##   --only=events,lightning,mines,static,leviathan,relic,swarm     default: all. Use --pos=-3500,60,0 --time=4; steps stay 1/60 s.

var ship: Ship
var hz: CloudHazards
var at := Vector3.ZERO              ## where the ship is held...
var vel := Vector3.ZERO             ## ...or how it is made to move
var held := true
var heal := true
var loud := false                   ## as if the guns were going
var took := {}                      ## source species (or "none") -> damage to the player since last cleared
var seen := []
var bad := 0


func _ready() -> void:
	AirAverage.true_steps()
	process_physics_priority = -100
	Events.entity_damaged.connect(func(id: int, amount: float, source: int, _p: Vector3) -> void:
		if ship and id == ship.entity_id:
			var by := Entities.get_entity(source) as Creature
			var who: StringName = by.species if by else &"none"
			took[who] = took.get(who, 0.0) + amount)
	Events.danger_cloud_entered.connect(func(c: StringName) -> void: seen.append("in " + c))
	Events.danger_cloud_exited.connect(func(c: StringName) -> void: seen.append("out " + c))
	run.call_deferred()


func _physics_process(dt: float) -> void:
	if ship == null or not is_instance_valid(ship): return
	if held:
		at += vel * dt
		ship.global_position = at
		ship.linear_velocity = vel
		ship.angular_velocity = Vector3.ZERO
	if loud: hz._noise[ship.entity_id] = 0.9
	if heal:
		ship.hull = ship.stats.hull; ship.shield = ship.stats.shield


func secs(t: float) -> void:
	for i in int(t * 60.0): await get_tree().physics_frame


func hold_at(p: Vector3) -> void:
	at = p; vel = Vector3.ZERO
	ship.input = ShipInput.new()
	ship.global_position = p
	ship.reset_physics_interpolation()
	await secs(0.1)


func ok(what: String, good: bool, detail: Variant = "") -> void:
	print("[clouds] %s %s  %s" % ["ok  " if good else "FAIL", what, detail])
	if not good: bad += 1


func live(species: StringName) -> Array:
	return get_tree().get_nodes_in_group(&"creatures").filter(func(c: Creature) -> bool: return c.species == species and c.state != Ship.State.DEAD)


func run() -> void:
	while Game.player == null or Game.player.ship == null: await get_tree().physics_frame
	ship = Game.player.ship
	ok("in the air (needs --pos)", ship.state == Ship.State.FLYING)
	hz = DangerClouds.current.get_node("Hazards")
	for f: String in Dev.opt("only", "events,lightning,mines,static,leviathan,relic,swarm").split(","):
		await call("test_" + f)
	Dev.finish(bad == 0, "cloud hazards, %d wrong" % bad)


func outside(c: Dictionary, d: float) -> Vector3: return c.pos + Vector3(c.radius + d, 0, 0)


func test_events() -> void:
	for id: StringName in Db.CLOUDS:
		var c: Dictionary = Db.CLOUDS[id]
		seen.clear()
		await hold_at(outside(c, 900.0))
		vel = Vector3(-300, 0, 0)
		await secs(6.0 + 2.0 * float(c.radius) / 300.0)
		ok("%s: in once, out once" % id, seen == ["in " + id, "out " + id], seen)


func test_lightning() -> void:
	var c: Dictionary = Db.CLOUDS[&"weeping_choir"]
	await hold_at(c.pos + Vector3(300, 0, 0))
	await secs(2.0); took.clear()
	await secs(24.0)
	var still: float = took.get(&"none", 0.0)
	# Same sky, but sliding away from the spark a moment after it shows.
	took.clear()
	for i in 24 * 60:
		vel = Vector3.ZERO
		for b: Node in hz.get_children():
			if b is CloudBolt and b._t > 0.35 and not b._struck: vel = Vector3(0, 0, signf(at.z - b.at.z) * 80.0)
		if at.distance_to(c.pos) > 380.0: vel += at.direction_to(c.pos) * 30.0
		await get_tree().physics_frame
	var weaving: float = took.get(&"none", 0.0)
	ok("lightning hits a sitting ship", still > 300.0, "%d in 24 s" % still)
	ok("and mostly misses one that sidesteps the spark", weaving < still * 0.7, "%d in 24 s" % weaving)


func test_mines() -> void:
	var c: Dictionary = Db.CLOUDS[&"rust_veil"]
	await hold_at(outside(c, 700.0))
	await secs(1.0)
	var mines := live(&"mine")
	ok("24 mines", mines.size() == 24, mines.size())
	var m: Creature = mines[0]
	await hold_at(m.global_position + Vector3(150, 0, 0))
	took.clear()
	var d0 := m.global_position.distance_to(ship.global_position)
	await secs(3.0)
	ok("a mine ignores a silent ship at 150 m", m.body.alarm == 0.0, m.body.alarm)
	loud = true
	d0 = m.global_position.distance_to(ship.global_position)
	await secs(3.0)
	var d1 := m.global_position.distance_to(ship.global_position)
	ok("and leans towards a loud one", d1 < d0 - 15.0 and m.body.alarm > 0.3, "%.0f -> %.0f m, alarm %.2f" % [d0, d1, m.body.alarm])
	await secs(9.0)
	ok("and goes off", took.get(&"mine", 0.0) > 40.0 and not (is_instance_valid(m) and m.state != Ship.State.DEAD), took)
	await secs(1.0)
	m = live(&"mine").filter(func(q: Creature) -> bool: return live(&"mine").all(func(r: Creature) -> bool: return r == q or r.global_position.distance_to(q.global_position) > 60.0))[0]
	await hold_at(m.global_position + Vector3(0, 0, 200))
	ship.global_basis = Basis.IDENTITY
	for i in 60:
		if not is_instance_valid(m) or m.state == Ship.State.DEAD: break
		ship.look_at(m.global_position)
		ship.input.fire = true
		ship.input.aim_point = m.global_position
		ship.energy = 100.0
		await secs(0.1)
	ok("a shot sets one off", not is_instance_valid(m) or m.state == Ship.State.DEAD)


func test_static() -> void:
	var c: Dictionary = Db.CLOUDS[&"blackglass"]
	await hold_at(Vector3(c.pos.x - 400, c.pos.y, c.pos.z))
	ship.energy = ship.stats.energy
	await secs(8.0)
	var low := ship.energy_ratio()
	ok("Blackglass drains", low < 0.6, "%.2f after 8 s, density %.2f" % [low, DangerClouds.density_at(at)])
	await hold_at(outside(c, 500.0))
	await secs(9.0)
	ok("clear air gives it back", ship.energy_ratio() > 0.5, "%.2f" % ship.energy_ratio())


func test_leviathan() -> void:
	var c: Dictionary = Db.CLOUDS[&"pale_maw"]
	await hold_at(outside(c, 500.0))
	await secs(1.0)
	var all := live(&"leviathan")
	ok("there is one", all.size() == 1, all.size())
	var l: Creature = all[0]
	await secs(6.0)
	ok("quiet and outside, it sleeps", l.body.st == 0 and l.body.alert < 0.2, "state %d alert %.2f" % [l.body.st, l.body.alert])
	await hold_at(c.pos + Vector3(420, 0, 100))
	loud = true
	var states := []
	var step := 0.0
	var was := l.global_position
	took.clear()
	for i in 60 * 60:
		await get_tree().physics_frame
		step = maxf(step, was.distance_to(l.global_position)); was = l.global_position
		if states.is_empty() or states[-1] != l.body.st: states.append(l.body.st)
		if took.has(&"leviathan"): break
	ok("noise brings the warning, then the charge", states.has(2) and states.has(3), states)
	loud = false
	ok("the bite lands on a sitting ship", took.get(&"leviathan", 0.0) > 200.0, took)
	ok("it never jumps", step < 5.0, "%.1f m in a tick" % step)
	Entities.damage(l.entity_id, {amount = 1600.0, source = ship.entity_id, pos = l.global_position, type = &"test"})
	await secs(0.2)
	ok("enough pain breaks it off", l.body.st == 5, "state %d" % l.body.st)
	Entities.damage(l.entity_id, {amount = 9000.0, source = ship.entity_id, pos = l.global_position, type = &"test"})
	await secs(0.5)
	ok("it can be killed", l.state == Ship.State.DEAD)
	await secs(15.0)
	ok("and stays gone", not is_instance_valid(l) and live(&"leviathan").is_empty())


## The whole way: through PlayerController and the F key, into the profile, onto the ship, out of the barrel.
func test_relic() -> void:
	Profile.data.relics.clear() # an earlier run of this very test
	Events.loadout_changed.emit()
	for id: StringName in Db.CLOUDS:
		var c: Dictionary = Db.CLOUDS[id]
		var relic: StringName = c.relic
		var missile := Db.MISSILES.has(relic)
		var cat := "missiles" if missile else "guns"
		await hold_at(c.pos + Vector3(0, 0, 45))
		await secs(0.3)
		var r := Game.player.near as Relic
		ok("%s: F prompt at the relic" % id, r != null and r.id == relic, r.prompt if r else "nothing near")
		if r == null: continue
		Input.action_press(&"interact")
		await secs(1.0)
		ok("%s: not before the hold is done" % id, not relic in Profile.data.relics)
		await secs(r.hold_time)
		Input.action_release(&"interact")
		ok("%s: in the profile" % id, relic in Profile.data.relics and Profile.has_part(cat, relic), Profile.data.relics)
		await secs(0.3)
		ok("%s: gone for its owner" % id, not r.enabled and Game.player.near != r)
		# Fit it, as the hangar does, and pull the trigger at something.
		var build: Dictionary = Db.default_ship_build(&"kestrel")
		build[cat][0] = relic
		var other: Ship = Entities.spawn(&"ship", {build = build, faction = Tuning.FACTION_CREW, xform = Transform3D(Basis.IDENTITY, Vector3(20000, 60, 0))})
		var foe: Ship = Entities.spawn(&"ship", {build = Db.default_ship_build(&"hulk"), faction = Tuning.FACTION_PIRATE, xform = Transform3D(Basis.IDENTITY, Vector3(20000, 60, -260))})
		foe.freeze = true
		await secs(0.2)
		var full := foe.hull + foe.shield
		other.input.aim_point = foe.global_position
		other.input.target_id = foe.entity_id
		if missile: other.input.missile = true
		else: other.input.fire = true
		await secs(1.0)
		var fired: bool = other.ammo[0] < int(Db.MISSILES[relic].ammo) if missile else other.energy < other.stats.energy - 1.0
		if missile: foe.global_position = other.global_position + Vector3(0, 0, 45) # it drops astern: whoever is chasing finds it
		await secs(7.0)
		ok("%s: %s fires and hurts" % [id, relic], fired and is_instance_valid(foe) and foe.hull + foe.shield < full - 20.0, "%d of %d left, fired %s, rack %s, %.0f m off" % [foe.hull + foe.shield, full, fired, other.ammo, foe.global_position.distance_to(other.global_position)])
		Entities.despawn(other.entity_id); Entities.despawn(foe.entity_id)


func test_swarm() -> void:
	loud = false
	var c: Dictionary = Db.CLOUDS[&"blackglass"]
	await hold_at(outside(c, 500.0))
	await secs(1.0)
	var flocks := live(&"splinter")
	ok("3 flocks of splinters", flocks.size() == 3, flocks.size())
	var f: Creature = flocks[0]
	took.clear()
	await hold_at(f.global_position + Vector3(120, 0, 0))
	await secs(5.0)
	ok("silent, they pass by", not took.has(&"splinter"), took)
	loud = true
	await secs(12.0)
	loud = false
	ok("they bite", took.get(&"splinter", 0.0) > 10.0, "%s in 12 s sitting still with the guns going" % took)
	var before: int = f.body.alive
	Entities.damage(f.entity_id, {amount = 60.0, source = ship.entity_id, pos = f.body._members[2].global_position, type = &"test"})
	await secs(0.2)
	ok("a good hit takes one", f.body.alive != before, "%d -> %d" % [before, f.body.alive])
	for i in 12:
		if is_instance_valid(f) and f.state != Ship.State.DEAD: Entities.damage(f.entity_id, {amount = 60.0, source = ship.entity_id, pos = f.global_position, type = &"test"})
	await secs(0.2)
	ok("the last one ends it", not is_instance_valid(f) or f.state == Ship.State.DEAD)
