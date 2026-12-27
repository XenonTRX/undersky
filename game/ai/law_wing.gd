class_name LawWing
extends RefCounted
## What happens when you leave the ground with Heat. Lancers scramble in proportion to the level, bring friends in
## waves, and go home when they lose you: by distance, in a danger cloud, or because there are none left. Then the
## Heat is cleared. At level 4 and up two of them are already circling over the island while you are still driving.

const WAVE := [0, 1, 2, 3, 4, 5]        ## in the air at once, by heat level, for one player
const RESERVE := [0, 0, 1, 2, 4, 6]     ## how many more may follow
const SKILL := [0.0, 0.2, 0.35, 0.5, 0.68, 0.85]
const CONTACT := 2300.0                 ## m: further than this from every Lancer and they have lost you
const LOSE_TIME := 11.0                 ## s out of contact until they give up
const CHASE := [0.0, 9.0, 12.0, 16.0, 21.0, 27.0] ## s they will hold cruise behind somebody before turning back

var sky: AirDirector
var squads: Array[AirSquad] = []
var watch: AirSquad                     ## the pair over the island
var evade := 0.0                        ## 0..1: how close the crew is to being rid of them
var contact := false                    ## somebody has eyes on the crew
var active := false
var launched := 0
var downed := 0
var _reserve := 0
var _delay := 0.0
var _chase_t := 0.0
var _since := 0.0


func _init(director: AirDirector) -> void: sky = director


func alive() -> int:
	var n := 0
	for q in squads:
		if q.order != AirSquad.Order.LEAVE: n += q.pilots.size()
	return n


## Four times a second.
func think(dt: float) -> void:
	squads = squads.filter(func(q: AirSquad) -> bool: return not q.pilots.is_empty())
	var level := Heat.level
	if level <= 0:
		if active: _stand_down()
		_send_home(watch); watch = null
		return
	var flying := sky.crew_flying()
	_ground_watch(level, flying)
	if flying.is_empty():
		_since = 0.0
		if active and alive() > 0 and sky.crew.is_empty(): return
		if active: # landed again: the ground units have it from here
			active = false
			for q in squads: _send_home(q)
		return
	var prey := _prey(flying)
	if not active:
		_since += dt
		if _since < 1.5: return
		active = true
		evade = 0.0; _chase_t = 0.0; launched = 0; downed = 0
		_reserve = RESERVE[level] + (WAVE[level] + Net.roster.size() - 1)
		_delay = 2.5 if _near_law(prey.global_position) else 9.0
		sky.chatter.say(&"scramble", true)
	_delay -= dt
	var room: int = WAVE[level] + Net.roster.size() - 1 - alive()
	if _delay <= 0.0 and room > 0 and _reserve > 0 and not Missions.law_fight(): # the job brought its own Lancers
		_launch(prey, mini(mini(room, _reserve), 3), level)
		_delay = 7.0 if launched <= WAVE[level] else 13.0
	_track(dt, flying, level)


func _track(dt: float, flying: Array[Ship], level: int) -> void:
	contact = false
	var running := false
	for s in flying:
		var p := s.global_position
		if DangerClouds.cloud_at(p) != &"": continue
		for q in squads:
			if q.order == AirSquad.Order.LEAVE: continue
			for w in q.pilots:
				var d := w.ship.global_position.distance_to(p)
				if d < CONTACT:
					contact = true
					if d > 600.0 and s.cruise == Ship.Cruise.ON: running = true
	# Holding cruise behind somebody costs more than the Constabulary likes to pay.
	_chase_t = _chase_t + dt if running else maxf(_chase_t - dt * 0.4, 0.0)
	var none := alive() == 0 and _reserve <= 0
	if none or (alive() > 0 and not contact) or _chase_t > CHASE[level]:
		evade += dt / (4.0 if none else LOSE_TIME)
	elif contact:
		evade = maxf(evade - dt * 0.25, 0.0)
	if evade >= 1.0:
		sky.chatter.say(&"lancers_dead" if none and downed > 0 else &"lost_them", true)
		_stand_down()
		sky.escaped.emit()
		Heat.clear()


func _launch(prey: Ship, count: int, level: int) -> void:
	var ids: Array = []
	for k in count: ids.append(&"lancer")
	var at := sky.entry_point(prey, 950.0 if launched == 0 else 1500.0)
	if prey.cruise == Ship.Cruise.ON and level >= 2: # no use sending them after you at the same speed: head you off
		var ahead := prey.global_position + prey.velocity().normalized() * 2600.0 + prey.global_basis.x * randf_range(-500.0, 500.0) + Vector3.UP * randf_range(-80.0, 160.0)
		if not sky.map.blocked(ahead) and DangerClouds.density_at(ahead) <= 0.0: at = ahead
	var top: float = SKILL[level]
	var q := sky.make_squad({ids = ids, faction = Tuning.FACTION_LAW, pos = at, facing = at.direction_to(prey.global_position), skill = top, moving = true,
		order = AirSquad.Order.HUNT, target = prey.entity_id, ace = level >= 5 and launched == 0, stopper = true})
	q.sight = CONTACT
	squads.append(q)
	launched += count
	_reserve -= count
	if launched > count: sky.chatter.say(&"reinforce")


## Two Lancers over the pads while the crew is still on the ground.
func _ground_watch(level: int, flying: Array[Ship]) -> void:
	if watch and watch.pilots.is_empty(): watch = null
	if level < 4 or not flying.is_empty() or Heat.island == &"" or not Db.ISLANDS.has(Heat.island):
		if watch and not flying.is_empty(): # you had to come up eventually
			watch.order = AirSquad.Order.HUNT
			watch.quarry = _prey(flying).entity_id
			squads.append(watch)
			watch = null
		return
	if watch == null and sky.map.ready() and sky.nearest_crew(Db.ISLANDS[Heat.island].pos) < 2500.0:
		var h := sky.map.hull(Heat.island)
		var over := Vector3(h.mid.x, h.mid.y + 230.0, h.mid.z)
		watch = sky.make_squad({ids = [&"lancer", &"lancer"], faction = Tuning.FACTION_LAW, pos = over + Vector3(h.radius * 0.9, 60, 0), skill = SKILL[level], moving = true, order = AirSquad.Order.GUARD, stopper = true})
		watch.anchor = over
		watch.leash = 1500.0
		sky.chatter.say(&"overwatch")


func _prey(flying: Array[Ship]) -> Ship:
	var best := flying[0]
	for s in flying: # whoever is nearest to where it happened
		if Heat.island != &"" and s.global_position.distance_to(Db.ISLANDS[Heat.island].pos) < best.global_position.distance_to(Db.ISLANDS[Heat.island].pos): best = s
	return best


func _near_law(p: Vector3) -> bool:
	for d: Dictionary in Db.ISLANDS.values():
		if int(d.police) > 0 and p.distance_to(d.pos) < 3200.0: return true
	return false


func _stand_down() -> void:
	active = false
	contact = false
	evade = 0.0
	_since = 0.0
	for q in squads: _send_home(q)


func _send_home(q: AirSquad) -> void:
	if q and q.order != AirSquad.Order.LEAVE: sky.send_home(q)
