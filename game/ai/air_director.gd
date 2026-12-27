class_name AirDirector
extends Node
## Life in the sky. The host spawns and flies every NPC ship from here; other peers only see ordinary Ship entities.
## Ambient life: SkyTraffic (ferries, freighters, patrols), Ambushes (pirates), LawWing (Lancers when there is Heat).
##
## For missions (host only):
##   spawn_group({ids = [&"dart", &"hulk"]} or {ship = &"dart", count = 3}, plus any of
##     faction, pos, facing, skill (0..1 or &"sloppy" &"regular" &"veteran" &"ace"), target (entity id to hunt), escort_of (entity id),
##     name, loot (credits per crate), item + category (a part in the first crate), bounty (credits per kill), tag,
##     leash (m, how far guards stray from pos), relentless (never flee or lose interest), raider (also attacks haulers),
##     low (Bottomfeeder shards), build (merged over the ships' builds)}) -> entity ids. group_cleared(tag) when all are dead or gone.
##   convoy(from, to, {loot (total), crates, escorts, escort_ship, escort_faction, skill, tag, name, speed (0..1),
##     start (0..1 of the way)}) -> freighter id.
##     convoy_disabled(id) once its engines are out and the crates are loose; convoy_arrived(id); convoy_lost(id) if it is blown up first.
##   spawn_ambush(ship id, spec) lays a gang in somebody's path. dismiss(tag or id) sends a group or convoy away.
##   quiet = true stops the ambient pirates for a while.
## For heat, HUD and map: law.contact, law.evade (0..1), law.active.

signal group_cleared(tag: StringName)
signal convoy_disabled(id: int)
signal convoy_arrived(id: int)
signal convoy_lost(id: int)
signal escaped                     ## the Lancers gave up

const MAX_SHIPS := 40
const GONE := 2500.0               ## m from every crew member at which someone leaving is simply gone
const WRECK_TIME := 2.5
const PLUME := {&"pirate": Color("ff9a3d"), &"law": Color("5aa0ff"), &"civil": Color("ffd9a0")}
const HULL := {&"pirate": Color(0.36, 0.27, 0.22), &"law": Color(0.78, 0.82, 0.92), &"civil": Color(0.6, 0.56, 0.5)}

static var instance: AirDirector

var map: AirMap
var traffic: SkyTraffic
var law: LawWing
var ambushes: Ambushes
var chatter: AirChatter
var quiet := false
var ambient := true                ## bots and set pieces may want an empty sky
var trips_done := 0
var pilots: Dictionary = {}        ## entity id -> AirPilot
var squads: Array[AirSquad] = []
var crew: Array[Ship] = []         ## every human's ship
var hunted: Dictionary = {}        ## entity ids with a missile after them
# Every ship in the sky a tenth of a second ago; cheap to scan.
var seen: Array[Ship] = []
var seen_pos := PackedVector3Array()
var seen_vel := PackedVector3Array()
var seen_len := PackedFloat32Array()

var _clock := 0.0
var _tick := 0
var _claims: Dictionary = {}       ## target id -> Array[FighterPilot] attacking it now
var _stoppable: Dictionary = {}    ## target id -> when the next disruptor may be fired at it
var _wrecks: Array = []            ## [time to remove, id]
var _drifters: Array[int] = []     ## robbed freighters nobody has cleaned up
var _offence: Dictionary = {}      ## victim id -> damage done by crew
var _heat_was := 0
var _surveyed := false


func _enter_tree() -> void: instance = self
func _exit_tree() -> void:
	if map:
		map.finish()
		traffic.finish()
	if instance == self: instance = null


func _ready() -> void:
	process_physics_priority = -50 # orders first, then the ships obey them
	chatter = AirChatter.new()
	Events.entity_destroyed.connect(_on_destroyed)
	Events.entity_damaged.connect(_on_damaged)
	Events.entity_despawned.connect(_forget)
	Events.heat_changed.connect(_on_heat)
	if not Net.is_host():
		return
	map = AirMap.new(Game.world.islands if Game.world else {})
	traffic = SkyTraffic.new(self)
	law = LawWing.new(self)
	ambushes = Ambushes.new(self)
	if Dev.has("empty_sky"): ambient = false


func _physics_process(dt: float) -> void:
	if map == null:
		return
	_clock += dt
	_tick += 1
	if _tick % 6 == 0:
		_look()
	match _tick % 15: # the slow thinkers take turns
		1: for q in squads: q.think(0.25, self)
		3: traffic.think(0.25)
		5: law.think(0.25)
		7: if ambient: ambushes.think(0.25)
		9: _housekeeping(0.25)
		11: chatter.think(0.25, self)
	for id: int in pilots:
		var p: AirPilot = pilots[id]
		p.clock += dt
		p.lagged += dt
		p.think_in -= dt
		if p.think_in <= 0.0:
			var fight := p is FighterPilot and (p as FighterPilot).mode != FighterPilot.Mode.ROUTE
			var every := (0.13 if fight else 0.35) * (1.0 if p.skip < 3 else 1.6)
			p.think_in += every * randf_range(0.85, 1.15)
			p.think(every)
		if p.skip <= 1 or (_tick + id) % p.skip == 0:
			p.fly(p.lagged)
			p.lagged = 0.0


## The picture everyone shares.
func _look() -> void:
	seen.clear(); seen_pos.clear(); seen_vel.clear(); seen_len.clear()
	crew.clear()
	for e: Variant in Entities.by_id.values():
		if not is_instance_valid(e) or not e is Ship or e.state == Ship.State.DEAD or e.is_queued_for_deletion(): continue
		var s: Ship = e
		if s.owner_peer > 0: crew.append(s)
		seen.append(s)
		seen_pos.append(s.global_position)
		seen_vel.append(s.velocity())
		seen_len.append(s.stats.length)
	hunted.clear()
	for m in Combat.sim.live:
		if m.w.missile and m.live and m.target != 0: hunted[m.target] = true
	for id: int in pilots: # nobody counts the control inputs of a ship two kilometres away
		var p: AirPilot = pilots[id]
		var d := nearest_crew(p.ship.global_position)
		p.skip = 1 if d < 1300.0 or crew.is_empty() else (2 if d < 2400.0 else 4)


func _housekeeping(dt: float) -> void:
	if not _surveyed and map.ready() and Game.world:
		_surveyed = true
		if not await traffic.survey(): return
		if ambient: traffic.open()
		if not await traffic.survey_rest(): return
	for k in range(_wrecks.size() - 1, -1, -1):
		if _clock > _wrecks[k][0]:
			Entities.despawn(_wrecks[k][1])
			_wrecks.remove_at(k)
	for q in squads.duplicate():
		if q.order == AirSquad.Order.LEAVE:
			for p in q.pilots.duplicate():
				if nearest_crew(p.ship.global_position) > GONE: remove(p.ship.entity_id)
		if q.pilots.is_empty():
			squads.erase(q)
			_clear(q)
	for id in _drifters.duplicate():
		var s := ship_of(id)
		if s == null or nearest_crew(s.global_position) > 3500.0:
			_drifters.erase(id)
			if s: remove(id)
	if Game.world and dt > 0.0:
		for id: int in pilots.keys(): # shoved into the Deep, or lost somewhere silly
			var p := (pilots[id] as AirPilot).ship.global_position
			if p.y < Tuning.WORLD_FLOOR or p.y > 6000.0: remove(id)


# ------------------------------------------------------------------ spawning
## An NPC in factory colours. data: faction, ai, name, loot, bounty, xform ...; extra goes over the build.
func spawn_ship(id: StringName, data: Dictionary, extra: Dictionary = {}) -> Ship:
	var f: StringName = data.get("faction", Tuning.FACTION_PIRATE)
	var b := Db.default_ship_build(id)
	b.factory = Db.SHIPS[id].get("npc", false) # keep the paint the model came with
	b.glow = PLUME.get(f, Color.WHITE)
	b.paint = HULL.get(f, Color.GRAY) if b.factory else {&"pirate": Color("2a2320"), &"law": Color("dfe6f5")}.get(f, Color("8a8f9c"))
	b.paint2 = {&"pirate": Color("7bd650"), &"law": Color("2f55c8")}.get(f, Color("c98a3a"))
	b.merge(extra, true)
	data.id = id
	data.build = b
	data.name = data.get("name", "") if data.get("name", "") != "" else Db.SHIPS[id].name
	return Entities.spawn(&"ship", data) as Ship


func _loadout(id: StringName, f: StringName, skill: float, k: int, spec: Dictionary) -> Dictionary:
	var out := {}
	var guns: Array = Db.default_ship_build(id).guns
	if f == Tuning.FACTION_PIRATE: # rivets are cheap, and amber tracers are easy to tell from your own
		guns = guns.map(func(_g: StringName) -> StringName: return &"autocannon")
		if skill > 0.6: guns[0] = &"scatter"
		out.missiles = [&"dart", &"dart"] if id == &"hulk" else ([&"disruptor"] if k == 0 and spec.get("stopper", false) else [])
		if spec.get("low", false): out.shard = &"low"
	elif f == Tuning.FACTION_LAW:
		out.missiles = [&"disruptor"] if k % 2 == 0 and spec.get("stopper", false) else [&"dart"]
		if skill > 0.75: guns[0] = &"autocannon"
	out.guns = guns
	if spec.get("ace", false) and k == 0:
		out.reactor = &"r3"; out.shield = &"s3"
	elif skill > 0.6:
		out.reactor = &"r2"
	out.merge(spec.get("build", {}), true)
	return out


func make_squad(spec: Dictionary) -> AirSquad:
	var q := AirSquad.new()
	var ids: Array = spec.get("ids", [])
	if ids.is_empty():
		for k in int(spec.get("count", 1)): ids.append(spec.get("ship", &"dart"))
	q.tag = StringName(spec.get("tag", &""))
	q.faction = spec.get("faction", Tuning.FACTION_PIRATE)
	q.started = ids.size()
	q.pinned = spec.get("pinned", false)
	q.relentless = spec.get("relentless", false)
	q.raider = spec.get("raider", false)
	q.ward = int(spec.get("escort_of", 0))
	q.quarry = int(spec.get("target", 0))
	q.order = spec.get("order", AirSquad.Order.ESCORT if q.ward else (AirSquad.Order.HUNT if q.quarry else AirSquad.Order.GUARD))
	var base: Variant = spec.get("skill", 0.3)
	var skill: float = FighterPilot.TIERS.get(StringName(base), 0.3) if base is StringName or base is String else float(base)
	var at: Vector3 = spec.get("pos", Vector3.ZERO)
	var facing: Vector3 = spec.get("facing", Vector3.FORWARD)
	facing = Vector3(facing.x, clampf(facing.y, -0.5, 0.5), facing.z).normalized() if Vector2(facing.x, facing.z).length() > 0.05 else Vector3.FORWARD
	var frame := Transform3D(Basis.looking_at(facing), at)
	q.anchor = at
	q.leash = float(spec.get("leash", 1400.0))
	for k in ids.size():
		var id: StringName = ids[k]
		var good := clampf(skill + (0.0 if k == 0 else randf_range(-0.12, 0.04)), 0.0, 1.0)
		var rich: float = spec.get("rich", 1.0)
		var bounty := int(spec.get("bounty", -1))
		if bounty < 0: bounty = int((650.0 if id == &"hulk" else 110.0) * (1.0 + good * 2.2) * rich / 10.0) * 10 if q.faction == Tuning.FACTION_PIRATE else 0
		var loot := int(spec.get("loot", -1))
		var item := {}
		if loot < 0:
			loot = int(randf_range(8.0, 26.0) * rich) * 10 if q.faction == Tuning.FACTION_PIRATE and randf() < 0.45 * rich else 0
			if loot > 0 and randf() < 0.07 * rich: item = SALVAGE[randi() % SALVAGE.size()]
		if k == 0 and spec.has("item"): item = {item = spec.item, category = spec.get("category", "guns")}
		var data := {faction = q.faction, ai = &"fighter", name = String(spec.get("name", "")) if k == 0 or ids.size() < 3 else "", bounty = bounty, loot = loot,
			xform = frame.translated_local(AirSquad.slot(k, 14.0) if k > 0 else Vector3.ZERO)}
		data.merge(item)
		var s := spawn_ship(id, data, _loadout(id, q.faction, good, k, spec))
		if s == null: continue
		var p := FighterPilot.new(s, self, good)
		p.squad = q
		p.slot = k
		p.brave = q.relentless or spec.get("ace", false)
		q.pilots.append(p)
		pilots[s.entity_id] = p
		if k == 0 and spec.get("ace", false): # an ace has had the airframe seen to
			s.stats.turn *= 1.2; s.stats.agility *= 1.15
			s.refresh_stats()
			p._a = s.stats.agility; p._rate = deg_to_rad(s.stats.turn)
		if spec.get("moving", false):
			s.linear_velocity = facing * 75.0
			s.input.throttle = 1.0
	squads.append(q)
	_look()
	q.think(0.0, self) # so nobody dithers for the first quarter second
	return q

const SALVAGE := [{item = &"autocannon", category = "guns"}, {item = &"scatter", category = "guns"}, {item = &"disruptor", category = "missiles"}, {item = &"s2", category = "shields"}, {item = &"r2", category = "reactors"}]


# ------------------------------------------------------------------ missions API
func spawn_group(spec: Dictionary) -> Array[int]:
	var out: Array[int] = []
	if not Net.is_host(): return out
	spec = spec.duplicate()
	spec.pinned = spec.get("pinned", true)
	for p in make_squad(spec).pilots: out.append(p.ship.entity_id)
	return out


func convoy(from_island: StringName, to_island: StringName, spec: Dictionary = {}) -> int:
	if not Net.is_host(): return 0
	if traffic.berths.is_empty(): # asked for in the first seconds of a world: do not wait for the worker
		map.finish()
		for id: StringName in Db.ISLANDS: traffic.berths[id] = traffic._find_berths(id)
	var t := SkyTraffic.Trip.new()
	t.kind = &"freighter"
	t.pinned = true
	t.guest = true
	t.spec = spec.duplicate()
	if not traffic.plan(t, from_island, to_island): # every berth taken: throw somebody out of one
		for b: SkyTraffic.Berth in traffic.berths[to_island]:
			if b.taken and ship_of(b.taken.ship_id) == null: b.taken = null
		if not traffic.plan(t, from_island, to_island, false): return 0
	t.s = clampf(float(spec.get("start", 0.12)), 0.0, 0.9) * t.length
	t.speed = Tuning.SHIP_SPEED * clampf(float(spec.get("speed", 1.0)), 0.25, 1.0)
	traffic.trips.append(t)
	return traffic.materialise(t)


func spawn_ambush(target_id: int, spec: Dictionary = {}) -> Array[int]:
	var s := ship_of(target_id)
	if s == null: return []
	var v := s.velocity()
	var dir := v.normalized() if v.length() > 20.0 else -s.global_basis.z
	var at := s.global_position + dir * (2300.0 if s.cruise == Ship.Cruise.ON else 1200.0) + dir.cross(Vector3.UP).normalized() * randf_range(-260.0, 260.0)
	var full := {ids = [&"dart", &"dart", &"dart"], pos = at, facing = -dir, target = target_id, skill = 0.35, stopper = true}
	full.merge(spec, true)
	chatter.say(&"ambush", true)
	return spawn_group(full)


## Sends a group (by tag) or a ship away: they turn for home and vanish once out of sight.
func dismiss(what: Variant) -> void:
	for q in squads.duplicate():
		if (what is int and q.pilots.any(func(p: FighterPilot) -> bool: return p.ship.entity_id == what)) or (not what is int and q.tag != &"" and q.tag == StringName(what)):
			q.cleared = true # not a victory
			q.pinned = false
			disband(q)
	for t in traffic.trips.duplicate():
		if t.pinned and ((what is int and t.ship_id == what) or (not what is int and StringName(t.spec.get("tag", &"")) == StringName(what))):
			t.pinned = false
			t.spec.erase("tag")


# ------------------------------------------------------------------ questions pilots and squads ask
func ship_of(id: int) -> Ship:
	return Entities.get_entity(id) as Ship if id != 0 else null


func crew_flying() -> Array[Ship]:
	return crew.filter(func(s: Variant) -> bool: return is_instance_valid(s) and s.state == Ship.State.FLYING)


## Metres to the nearest crew member, in the air or on wheels.
func nearest_crew(p: Vector3) -> float:
	var best := INF
	for s: Variant in crew:
		if is_instance_valid(s): best = minf(best, p.distance_squared_to(s.global_position))
	return sqrt(best)


func room_for(n: int) -> bool: return pilots.size() + n <= MAX_SHIPS


## Close enough to a police station that pirates mind their manners.
func under_police(p: Vector3) -> bool:
	for d: Dictionary in Db.ISLANDS.values():
		if int(d.police) > 0 and absf(p.y - d.pos.y) < 650.0 and Vector2(p.x - d.pos.x, p.z - d.pos.z).length() < float(d.radius) + 420.0: return true
	return false


func trouble_near(p: Vector3, reach: float) -> bool:
	for q in squads:
		if q.faction != Tuning.FACTION_CIVIL and (q.faction == Tuning.FACTION_PIRATE or Heat.level > 0) and q.order != AirSquad.Order.LEAVE and q.centre().distance_to(p) < reach: return true
	return false


func busy_with_mission() -> bool: return quiet or not Missions.active.is_empty()


## Pilots take turns: only so many may press an attack on one ship at a time. The rest hang about looking menacing.
func claim(target_id: int, p: FighterPilot) -> bool:
	if not _claims.has(target_id): _claims[target_id] = []
	var list: Array = _claims[target_id]
	if p in list: return true
	var cap := 1 + int(p.skill > 0.25) + int(p.heavy) + int(Heat.level >= 4)
	var t := ship_of(target_id)
	if t and t.stats.length > 45.0: cap = 6
	if list.size() >= cap: return false
	list.append(p)
	return true


func let_go(p: FighterPilot) -> void:
	for id: int in _claims: (_claims[id] as Array).erase(p)


## One disruptor at a time, then a breather: dodge or flare it and there is time to get away.
func may_disrupt(target_id: int) -> bool: return _clock > float(_stoppable.get(target_id, -1.0))
func disrupted(target_id: int) -> void: _stoppable[target_id] = _clock + (17.0 - Heat.level)


## How many squadmates are already busy with this one.
func crowd(target_id: int, p: FighterPilot) -> int:
	var n := 0
	for o in p.squad.pilots:
		if o != p and is_instance_valid(o.target) and o.target.entity_id == target_id: n += 1
	return n


## Somewhere to arrive from that nobody is looking at: behind the crew, in open air, from the island if it is close.
func entry_point(who: Ship, dist: float) -> Vector3:
	var p := who.global_position
	var isl := Db.island_at(p, 1800.0)
	var best := p - who.global_basis.z * -dist
	var score := -INF
	for k in 14:
		var a := TAU * k / 14.0 + randf() * 0.4
		var at := p + Vector3(cos(a) * dist, randf_range(-60.0, 140.0), sin(a) * dist)
		var v := 0.0
		if map.blocked(at): at.y = maxf(at.y, map.hull(isl).peak + 30.0) if isl != &"" else at.y
		if map.blocked(at) or DangerClouds.density_at(at) > 0.0: v -= 6.0
		if isl != &"": v -= at.distance_to(Db.ISLANDS[isl].pos) / 1200.0
		for s in crew_flying():
			v -= maxf((-s.global_basis.z).dot(s.global_position.direction_to(at)), 0.0) * 2.5
			if s.global_position.distance_to(at) < dist * 0.7: v -= 3.0
		if v > score: score = v; best = at
	return best


# ------------------------------------------------------------------ comings and goings
func send_home(q: AirSquad) -> void:
	if q.order == AirSquad.Order.LEAVE: return
	q.order = AirSquad.Order.LEAVE
	q.foes.clear()
	q.holding = &""
	var p := q.centre()
	var away := Vector3.ZERO
	for s: Variant in crew:
		if is_instance_valid(s): away += (p - s.global_position).normalized() / maxf(p.distance_to(s.global_position), 100.0)
	away = Vector3(away.x, 0, away.z).normalized() if Vector2(away.x, away.z).length() > 0.000001 else Vector3(p.x, 0, p.z).normalized()
	var y: float = q.pilots[0].ship.stats.float_altitude if not q.pilots.is_empty() else p.y
	q.route = PackedVector3Array([Vector3(p.x, lerpf(p.y, y, 0.5), p.z) + away * 1500.0, Vector3(p.x, y, p.z) + away * 9000.0])
	q.at = 0
	q.hurry = true
	for m in q.pilots:
		let_go(m)
		m.target = null
		if m.mode != FighterPilot.Mode.FLEE: m._enter(FighterPilot.Mode.ROUTE)


## Remove at once if nobody would notice, else send them off.
func disband(q: AirSquad) -> void:
	for p in q.pilots.duplicate():
		if nearest_crew(p.ship.global_position) > 1500.0: remove(p.ship.entity_id)
	send_home(q)


func remove(id: int) -> void:
	_forget(id)
	Entities.despawn(id)


func _forget(id: int) -> void:
	var p: AirPilot = pilots.get(id)
	_offence.erase(id)
	_stoppable.erase(id)
	_claims.erase(id)
	if p == null: return
	pilots.erase(id)
	if p is FighterPilot:
		let_go(p)
		if p.squad:
			p.squad.pilots.erase(p)
			for k in p.squad.pilots.size(): p.squad.pilots[k].slot = k


func _clear(q: AirSquad) -> void:
	if q.cleared: return
	q.cleared = true
	if q.tag != &"": group_cleared.emit(q.tag)


func on_gave_up(q: AirSquad) -> void:
	if q.faction == Tuning.FACTION_PIRATE:
		if q.holding != &"": chatter.say(&"cloud_wait_over")
		send_home(q)
	elif q.order == AirSquad.Order.HUNT and Heat.level <= 0:
		send_home(q)


func on_quarry_hid(q: AirSquad, _cloud: StringName) -> void:
	chatter.say(&"cloud_law" if q.faction == Tuning.FACTION_LAW else &"cloud_pirate", true)


## A pilot has had enough. As far as the group is concerned that is one fewer.
func on_fled(p: FighterPilot) -> void:
	var old := p.squad
	var solo := AirSquad.new()
	solo.faction = old.faction
	solo.order = AirSquad.Order.LEAVE
	solo.cleared = true
	solo.foes = old.foes.duplicate()
	old.pilots.erase(p)
	solo.pilots.append(p)
	p.squad = solo
	squads.append(solo)
	if nearest_crew(p.ship.global_position) < 1500.0:
		chatter.say(&"flee_law" if old.faction == Tuning.FACTION_LAW else &"flee_pirate")


func on_disabled(p: HaulerPilot) -> void:
	var s := p.ship
	var n := maxi(p.crates, 1)
	for k in n:
		var side := 1.0 if k % 2 == 0 else -1.0
		var at := s.global_transform * Vector3(side * 16.0, -8.0, (k - n * 0.5) * 12.0)
		var item := {}
		if k == 0 and p.trip and p.trip.spec.has("item"): item = {item = p.trip.spec.item, category = p.trip.spec.get("category", "guns")}
		_crate(at, s.velocity() * 0.4 + s.global_basis.x * side * randf_range(8.0, 15.0) + Vector3.DOWN * 4.0, p.loot / n, "Freight", item)
	Combat.fx.rpc(&"explosion", s.global_transform * Vector3(0, 0, s.stats.length * 0.42), 12.0)
	convoy_disabled.emit(s.entity_id)
	if p.trip and not p.trip.pinned:
		traffic.write_off(s.entity_id)
	p.trip = null
	_drifters.append(s.entity_id)
	chatter.say(&"freighter_down")


func on_convoy_home(t: SkyTraffic.Trip) -> void:
	convoy_arrived.emit(t.ship_id)
	t.pinned = false


## Whoever is hurt can patch up from what is left of the ship they shot down. Bigger wreck, bigger kit.
func _spares(s: Ship) -> void:
	var prey := s.faction in [Tuning.FACTION_LAW, Tuning.FACTION_PIRATE]
	if not prey or not crew.any(func(c: Ship) -> bool: return is_instance_valid(c) and c.hull_ratio() < 0.9 and c.global_position.distance_to(s.global_position) < 1800.0): return
	Entities.spawn(&"pickup", {pos = s.global_position, velocity = s.velocity() * 0.2, label = "Repair kit", ttl = 75.0, repair = 0.4 if float(s.stats.hull) > 500.0 else 0.25})


func _crate(at: Vector3, v: Vector3, loot: int, label: String, item: Dictionary = {}) -> void:
	var d := {pos = at, velocity = v, loot = loot, label = label}
	d.merge(item)
	Entities.spawn(&"pickup", d)


# ------------------------------------------------------------------ hits and kills
func _on_damaged(id: int, amount: float, source: int, _pos: Vector3) -> void:
	if map == null or source == 0: return
	var by := ship_of(source)
	var hit := ship_of(id)
	if by == null or hit == null or by == hit: return
	var p: AirPilot = pilots.get(id)
	if p:
		p.on_hurt(amount, by)
		if p is FighterPilot and p.squad: p.squad.hold_against(by.faction, 45.0)
		for q in squads:
			if q.ward == id: q.hold_against(by.faction, 60.0)
	if by.owner_peer > 0 and hit.faction in [Tuning.FACTION_LAW, Tuning.FACTION_CIVIL] and hit.owner_peer == 0:
		var was: float = _offence.get(id, 0.0)
		_offence[id] = was + amount
		if was < 60.0 and was + amount >= 60.0: # one stray burst is an accident
			Events.crime_committed.emit(&"piracy", hit.global_position)
			Heat.add(0.5 if Heat.level > 0 else 1.0, &"piracy", hit.global_position)


## Runs on every peer: the host cleans up and drops loot, everyone in the crew gets the bounty.
func _on_destroyed(id: int, killer: int) -> void:
	var s := Entities.get_entity(id) as Ship
	if s == null or s.owner_peer > 0 or s.ai_role == &"":
		return
	var by := ship_of(killer)
	var ours := by != null and by.owner_peer > 0
	var bounty := int(s.spawn_data.get("bounty", 0))
	if ours:
		if bounty > 0: Profile.earn(bounty, "Bounty: %s" % s.display_name)
		if by.owner_peer == Net.my_id(): Profile.bump("kills")
	if map == null: return
	var p: AirPilot = pilots.get(id)
	if p == null: return # somebody else's ship
	var loot := int(s.spawn_data.get("loot", 0))
	if loot > 0 or s.spawn_data.has("item"):
		var item := {}
		if s.spawn_data.has("item"): item = {item = s.spawn_data.item, category = s.spawn_data.category}
		_crate(s.global_position, s.velocity() * 0.35, loot, "Salvage", item)
	if p is HaulerPilot:
		if not p.disabled: # the hold bursts and half of it survives
			for k in 2: _crate(s.global_position + Vector3(randf_range(-20, 20), -6, randf_range(-20, 20)), s.velocity() * 0.3, p.loot / 5, "Freight")
			convoy_lost.emit(id)
		traffic.write_off(id)
	elif ours: _spares(s)
	if s.faction == Tuning.FACTION_LAW: law.downed += 1
	if ours:
		if s.faction in [Tuning.FACTION_LAW, Tuning.FACTION_CIVIL]: Heat.add(0.5 if Heat.level > 0 else 1.0, &"murder", s.global_position)
		chatter.on_kill(s, p)
	_forget(id)
	_wrecks.append([_clock + WRECK_TIME, id])


func _on_heat(level: int, _progress: float) -> void:
	if _heat_was > 0 and level == 0 and Game.player and Game.player.mode == PlayerController.Mode.FLYING:
		Profile.bump("escapes")
	_heat_was = level
