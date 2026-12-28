class_name Convoy
extends RefCounted
## A bullion truck and its escort, host only. The truck keeps to its route at a steady speed and speeds up once it is attacked.
## Ram it until the doors give: armour is Db's, but ramming by the crew counts for more here, so it takes about ten good hits
## in a stock car. opts: {name, loot: credits in the crate it drops (0 = none), escort: 0..3, speed: m/s, armor: 0..1 share of full armour, heat: added at the first hit, wait_for: stays put until a crew car is this many metres away}

const RAM_BONUS := 4.0

var boss: GroundDirector
var id := 0
var truck: Car
var drive: RoadDriver
var escort: Array[Hunter] = []
var goal: Vector3
var speed := 17.0
var _hold := 0.0                 ## m: stay at the depot until a crew car is this close
var _held := 0.0
var _full := 0.0
var heat := 1.0
var loot := 0
var alarmed := false
var cracked := false
var over := false
var _bonus := false
var _wait := 0.0


func _init(d: GroundDirector, island: StringName, from: Vector3, to: Vector3, opts: Dictionary) -> void:
	boss = d
	goal = to
	_hold = float(opts.get("wait_for", 0.0))
	speed = float(opts.get("speed", 17.0)); heat = float(opts.get("heat", 1.0))
	var nav := RoadNav.of(Game.world.island(island).roads)
	var way := nav.route(nav.locate(from, to - from, 400.0), nav.locate(to, to - from, 400.0), 0.0)
	if way.is_empty():
		over = true
		return
	loot = int(opts.get("loot", 0))
	var hop: int = way.hops[0]
	var s := clampf(way.s0, nav.cut[hop] + 1.0, maxf(nav.length(hop) - nav.cut[hop ^ 1], nav.cut[hop] + 1.0))
	truck = Entities.spawn(&"car", {id = &"armored", faction = Tuning.FACTION_LAW, ai = &"truck", name = String(opts.get("name", "Bullion truck")), lod = Car.LOD_FULL,
		build = _paint(), xform = GroundDirector.on_road(nav, hop, s, nav.lane_offset(hop))})
	id = truck.entity_id
	truck.armor *= clampf(float(opts.get("armor", 1.0)), 0.1, 1.0)
	_full = truck.armor
	drive = RoadDriver.new(truck, nav)
	drive.skill = 0.4; drive.nerve = 0.6; drive.cruise = speed
	drive.go(to, 4.0)
	truck.wrecked.connect(func(_k: int) -> void: _crack())
	Events.entity_damaged.connect(_damaged)
	for i in clampi(int(opts.get("escort", 1)), 0, 3):
		var at: float = s + ([14.0, -14.0, 28.0][i] as float)
		if at < 2.0 or at > nav.length(hop) - 2.0: at = clampf(s - 14.0 * (i + 1), 1.0, nav.length(hop) - 1.0)
		var h := boss.pursuit.spawn(&"cruiser", island, nav, hop, at, 0.0)
		h.drive.lane = 0
		h.start(Hunter.Job.ESCORT)
		h.drive.go(to, 4.0)
		escort.append(h)


func _paint() -> Dictionary:
	var b := Db.default_car_build(&"armored")
	b.paint = Color("3c4048"); b.paint2 = Color("d9a520"); b.neon_on = false
	b.issue = &"bond"; b.plate = "VAULT %d" % randi_range(1, 19)
	return b


func tick(dt: float) -> void:
	if over: return
	if not is_instance_valid(truck):
		_finish()
		return
	if _hold > 0.0: # still loading: it leaves when somebody from the crew comes near, or after a minute and a half
		_held += dt
		var near := Entities.all_of(&"car").any(func(c: Node3D) -> bool: return c.owner_peer > 0 and c.global_position.distance_to(truck.global_position) < _hold)
		if near or _held > 90.0 or truck.armor < _full: _hold = 0.0
		truck.input.throttle = 0.0; truck.input.brake = 1.0
		for h in escort: if h.alive(): h.car.input.throttle = 0.0; h.car.input.brake = 1.0
		return
	drive.tick(dt)
	_wait -= dt
	if _wait > 0.0: return
	_wait = 0.5
	if drive.lost: drive.lost = false; drive._tries = 0
	if not cracked and drive.mode == RoadDriver.Mode.GO and drive.seg > drive.pts.size() - 8 or drive.finished:
		if truck.global_position.distance_to(goal) < 45.0:
			_finish()
			boss.truck_arrived.emit(id)
			return
		drive.go(goal, 4.0)
	if absf(drive.off_line) > 15.0: drive.go(goal, 4.0)
	# The escort keeps station: one ahead, the rest behind, until something happens.
	for i in escort.size():
		var h := escort[i]
		if not h.alive() or h.job != Hunter.Job.ESCORT: continue
		var rel := h.car.global_position - truck.global_position
		var f := -truck.global_basis.z
		var gap := rel.dot(f)
		var want := [15.0, -13.0, -25.0][i] as float
		h.drive.cruise = clampf(truck.linear_velocity.length() + (want - gap) * 0.45, 0.0, 34.0)
		if h.drive.finished or h.drive.seg > h.drive.pts.size() - 8: h.drive.go(goal, 4.0)


func _damaged(who: int, amount: float, source: int, pos: Vector3) -> void:
	if who != id or _bonus or cracked: return
	var by := Entities.get_entity(source) as Car
	if by == null or by.owner_peer == 0: return
	if not alarmed:
		alarmed = true
		drive.cruise = speed * 1.35; drive.skill = 0.5; drive.nerve = 0.9; drive.polite = false
		boss.chatter.say(&"truck_hit")
		if heat > 0.0: Heat.add(heat, &"truck", pos)
		for h in escort:
			if h.alive(): h.start(Hunter.Job.SEARCH)    # Pursuit gives them a target on its next pass
	_more.call_deferred(amount * (RAM_BONUS - 1.0), source, pos)    # after this hit is done with, or one ram destroys the truck twice


func _more(amount: float, source: int, pos: Vector3) -> void:
	if cracked or not is_instance_valid(truck) or truck.dead: return
	_bonus = true
	Entities.damage(id, {amount = amount, source = source, pos = pos, type = &"ram"})
	_bonus = false


func _crack() -> void:
	if cracked: return
	cracked = true
	drive.stop()
	boss.chatter.say(&"truck_cracked")
	Heat.to_all(&"doors", [id])
	var at := truck.global_position
	if loot > 0:
		Entities.spawn(&"pickup", {pos = at + truck.global_basis.z * 5.0 + Vector3.UP * 1.5, velocity = Vector3.UP * 3.0, loot = loot, label = "Bullion"})
	boss.truck_cracked.emit(id, at)
	_finish()


func _finish() -> void:
	over = true
	drive.release()
	if Events.entity_damaged.is_connected(_damaged): Events.entity_damaged.disconnect(_damaged)
	for h in escort:
		if h.job == Hunter.Job.ESCORT: h.start(Hunter.Job.LEAVE)


## Take it off the map once nobody is looking.
func tidy() -> bool:
	if not over: return false
	if not is_instance_valid(truck): return true
	var v := boss.nearest_viewer(truck.global_position)
	if v and v.pos.distance_to(truck.global_position) < 200.0 or not boss.hidden(truck.global_position): return false
	Entities.despawn(id)
	return true
