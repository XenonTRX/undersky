class_name Ambushes
extends RefCounted
## The Undertow. Decides when a flight has been quiet for too long. Danger builds while a crew ship is out between
## islands, faster near Tumbledown and along the edge of a danger cloud (people come out of those tired and carrying
## things), hardly at all beside a police station, and never while it already has company.

const EVERY := 5000.0          ## m of truly lawless sky per ambush, on average; about one crossing to Tumbledown
const GRACE := 20.0            ## s of flight before the first one of the evening
const CLOUD_EDGE := 1300.0     ## m outside a danger cloud that count as its doorstep

var sky: AirDirector
var danger := 0.0
var limit := 1.0
var gang: AirSquad
var count := 0
var _flown := 0.0


func _init(director: AirDirector) -> void:
	sky = director
	limit = randf_range(0.7, 1.2)


## 0 beside a big police station .. 1 on Tumbledown's doorstep.
static func lawless(p: Vector3) -> float:
	var best := 0.45
	for d: Dictionary in Db.ISLANDS.values():
		var k := clampf(1.0 - (p.distance_to(d.pos) - 900.0) / 4200.0, 0.0, 1.0)
		if int(d.police) == 0: best = maxf(best, 0.45 + 0.75 * k)
		else: best = minf(best, 0.45 - 0.08 * int(d.police) * k) if best <= 0.45 else best
	for c: Dictionary in Db.CLOUDS.values():
		best = maxf(best, 0.45 + 0.6 * clampf(1.0 - (p.distance_to(c.pos) - float(c.radius)) / CLOUD_EDGE, 0.0, 1.0))
	return clampf(best, 0.0, 1.0)


func think(dt: float) -> void:
	if gang and (gang.pilots.is_empty() or gang.order == AirSquad.Order.LEAVE):
		gang = null
		danger = 0.0
		limit = randf_range(0.7, 1.35)
	if gang: _spring(); return
	if Heat.level > 0 or sky.busy_with_mission(): return
	for s in sky.crew_flying():
		var p := s.global_position
		if Db.island_at(p, 500.0) != &"" or DangerClouds.density_at(p) > 0.0 or s.speed() < 30.0: continue
		_flown += dt
		if _flown < GRACE or sky.trouble_near(p, 2500.0): continue
		var wild := lawless(p)
		danger += s.speed() * dt / EVERY * lerpf(0.05, 1.1, wild)
		if danger >= limit:
			danger = 0.0
			if sky.room_for(5): _lay(s, wild)
			return


## Put a gang in the way of s, engines cold, behind a rock if there is a handy one.
func _lay(s: Ship, wild: float) -> void:
	var v := s.velocity()
	var dir := v.normalized() if v.length() > 20.0 else -s.global_basis.z
	var ahead := 2300.0 if s.cruise == Ship.Cruise.ON else 1500.0
	var side := dir.cross(Vector3.UP).normalized()
	var at := s.global_position + dir * ahead + side * randf_range(160.0, 320.0) * (1.0 if randf() < 0.5 else -1.0) + Vector3.UP * randf_range(-90.0, 90.0)
	var cloudy := false
	for c: Dictionary in Db.CLOUDS.values(): # wait on the doorstep, never inside
		var out: float = float(c.radius) * AirMap.CLOUD_MARGIN + 130.0
		cloudy = cloudy or s.global_position.distance_to(c.pos) < float(c.radius) + CLOUD_EDGE
		if at.distance_to(c.pos) < out: at = c.pos + (c.pos as Vector3).direction_to(at) * out
	if sky.map.blocked(at) or sky.under_police(at) or at.distance_to(s.global_position) < 700.0:
		danger = limit * 0.8 # no room for it here; try again a little further on
		return
	var best := 420.0
	for r: Array in sky.map.rocks.get(Vector3i((at / AirMap.ROCK_CELL).floor()), []):
		if r[1] > 14.0 and not cloudy and at.distance_to(r[0]) < best:
			best = at.distance_to(r[0])
			at = r[0] + (r[0] as Vector3).direction_to(s.global_position + dir * ahead * 0.5) * -1.0 * (float(r[1]) + 34.0)
	var story := float(Profile.data.get("story", 0))
	var threat := story * 0.55 + wild * 2.5 + (Net.roster.size() - 1) * 1.2 + randf() * 1.2
	var ids: Array = [&"dart", &"dart"]
	if threat > 2.4: ids.append(&"dart")
	if threat > 4.6: ids.append(&"dart")
	if threat > 3.6 and randf() < 0.45: ids[-1] = &"hulk"
	count += 1
	gang = sky.make_squad({ids = ids, faction = Tuning.FACTION_PIRATE, pos = at, facing = at.direction_to(s.global_position), order = AirSquad.Order.LURK, target = s.entity_id,
		skill = clampf(0.05 + threat * 0.1, 0.05, 0.75), rich = 1.0 + 1.3 * wild, stopper = true, low = wild > 0.6 or randf() < 0.3})
	gang.data.facing = at.direction_to(s.global_position)
	gang.data.cloudy = cloudy


## Wait for them to come close, then everyone at once.
func _spring() -> void:
	if gang.order != AirSquad.Order.LURK: return
	var s := sky.ship_of(gang.quarry)
	if s == null or s.state != Ship.State.FLYING:
		sky.disband(gang)
		return
	var rel := s.global_position - gang.centre()
	var d := rel.length()
	gang.data.facing = rel / maxf(d, 1.0)
	if d < gang.spring + (350.0 if s.cruise == Ship.Cruise.ON else 0.0):
		gang.order = AirSquad.Order.HUNT
		sky.chatter.say(&"ambush_cruise" if s.cruise == Ship.Cruise.ON else &"ambush_cloud" if gang.data.get("cloudy", false) else &"ambush", true)
	elif d > 3400.0 or (d > 1700.0 and s.velocity().dot(rel) > 0.0): # they went another way
		sky.disband(gang)
