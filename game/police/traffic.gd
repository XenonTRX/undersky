class_name Traffic
extends RefCounted
## The civilians. Host only. Keeps a moving patch of streets around the crew busy: cars appear out of sight, mostly ahead,
## and go away once nobody can see them. They brake, honk, swerve and pull over, and tell the law about hit-and-runs.

const CAP := 50
const NEAR := 95.0
const FAR := 330.0
const GONE := 400.0
## theme -> [cars around one player, {car id: weight}, share of normal speed]
const STYLE := {
	&"port": [26, {&"sedan": 5, &"taxi": 3, &"van": 2}, 1.0],
	&"industrial": [18, {&"van": 5, &"sedan": 3}, 0.95],
	&"corporate": [26, {&"sedan": 7, &"taxi": 3}, 1.05],
	&"mountain": [12, {&"sedan": 4, &"van": 1}, 1.0],
	&"fortress": [8, {&"van": 3, &"sedan": 2}, 0.9],
	&"scrap": [9, {&"van": 3, &"sedan": 3}, 1.1],
}
const DEFAULT := [18, {&"sedan": 5, &"van": 2, &"taxi": 1}, 1.0]
const SPEED := {&"highway": 26.0, &"bridge": 18.0, &"street": 14.0, &"alley": 7.0, &"dirt": 12.0}
const PAINTS: Array[Color] = [Color("9aa3b5"), Color("2b2f3a"), Color("6d1f2f"), Color("1f3f5f"), Color("d8d4c8"), Color("40584a"), Color("7a5a2c"), Color("5c6470"), Color("14161c")]
const HORN_EVERY := 5.0


class Motorist:
	var car: Car
	var drive: RoadDriver
	var pace := 1.0
	var skip := 0
	var hop := -1
	var dazed := 0.0          ## s left sitting there after being hit
	var hits := 0
	var honked := -99.0
	var fined := -99.0
	var born := 0.0
	var bored := 0.0          ## s standing still for no good reason
	var owed := 0.0


var boss: GroundDirector
var people: Array[Motorist] = []
var quiet := false
var least := 0                ## load tests ask for a full street
var stats := {spawned = 0, lost = 0, stuck = 0}
var _spawn_t := 0.0
var _turn := 0


func _init(d: GroundDirector) -> void:
	boss = d


func wanted() -> int:
	var n := 0.0
	for v in boss.viewers:
		if v.nav: n += float((STYLE.get(Db.ISLANDS[v.island].theme, DEFAULT) as Array)[0])
	return clampi(int(n * (0.22 if quiet else 1.0)), least, CAP)


func tick(dt: float) -> void:
	_turn += 1
	for i in range(people.size() - 1, -1, -1):
		var m := people[i]
		if not is_instance_valid(m.car):
			m.drive.release(); people.remove_at(i)
			continue
		m.owed += dt
		if (_turn + i) % 10 == 0: _consider(m, i, 10.0 / 60.0)
		if (_turn + i) % m.skip != 0: continue
		m.drive.tick(m.owed)
		m.owed = 0.0
	_spawn_t -= dt
	if _spawn_t <= 0.0:
		_spawn_t = 0.12
		if people.size() < wanted(): _try_spawn()


# ------------------------------------------------------------------ one driver's day
func _consider(m: Motorist, i: int, dt: float) -> void:
	var c := m.car
	var pos := c.global_position
	var near := boss.nearest_viewer(pos)
	var d := INF if near == null else near.pos.distance_to(pos)
	m.skip = 2 if d < 130.0 else 4
	if c.dead: m.bored += dt
	if d > GONE or m.drive.lost or m.bored > 14.0 or people.size() > wanted() + 4:
		if d > GONE + 80.0 or boss.hidden(pos):
			if m.drive.lost: stats.lost += 1
			elif m.bored > 14.0: stats.stuck += 1
			m.drive.release(); people.remove_at(i)
			Entities.despawn(c.entity_id)
			return
	if c.dead:
		m.drive.stop()
		return
	boss.set_lod(c, d, 38.0)
	# --- speed for this road
	var h := m.drive.hops[m.drive.hops.size() - 1] if m.drive.hops.is_empty() else m.drive._road[mini(m.drive.seg, m.drive._road.size() - 1)]
	if h != m.hop:
		m.hop = h
		m.drive.cruise = float(SPEED.get(m.drive.nav.graph.edges[h >> 1].kind, 13.0)) * m.pace
	if m.dazed > 0.0:
		m.dazed -= dt
		m.drive.limit = 0.0
		if m.dazed <= 0.0: m.drive.limit = INF
		return
	if c.linear_velocity.length_squared() < 1.0: m.bored += dt
	else: m.bored = maxf(m.bored - dt * 2.0, 0.0)
	if d > 160.0:
		m.drive.limit = INF
		return
	# --- sirens: get out of the way
	var calm := INF
	for s in boss.sirens:
		var to: Vector3 = s[0] - pos
		if to.length_squared() < 55.0 * 55.0 and absf(to.y) < 6.0:
			m.drive.pull_over(1.6)
			calm = 5.0
			break
	m.drive.limit = calm
	# --- somebody from the crew about to hit us
	for v in boss.viewers:
		if v.car == null: continue
		var rel := v.pos - pos
		if rel.length_squared() > 70.0 * 70.0 or absf(rel.y) > 5.0: continue
		var closing := v.vel - c.linear_velocity
		var cs := closing.length_squared()
		if cs < 140.0: continue
		var t := -rel.dot(closing) / cs
		if t < 0.0 or t > 1.4: continue
		var miss := rel + closing * t
		miss.y = 0.0
		if miss.length_squared() > 9.0: continue
		var right := c.global_basis.x
		var side := miss.dot(right)
		m.drive.swerve(-2.6 if side > 0.0 else 2.6)
		_honk(m)


func _honk(m: Motorist) -> void:
	var now := boss.time
	if now - m.honked < HORN_EVERY: return
	m.honked = now
	Entities.event(m.car.entity_id, &"horn")


func _on_hit(impulse: float, other: Node, m: Motorist) -> void:
	if impulse < 3500.0: return
	m.dazed = maxf(m.dazed, 2.5 if m.hits == 0 else 5.0)
	var o := other as Car
	if o == null: return
	m.hits += 1
	_honk(m)
	if o.owner_peer == 0 or o.velocity().length() < 9.0 and m.car.linear_velocity.length() > 6.0: return
	var now := boss.time
	if now - m.fined < 6.0: return
	m.fined = now
	boss.petty(0.1 if impulse < 16000.0 else 0.16, &"hit_and_run", m.car.global_position)


# ------------------------------------------------------------------ comings and goings
func _try_spawn() -> void:
	var v := boss.next_focus()
	if v == null: return
	var spot := boss.find_spot(v, NEAR, FAR, 24.0, 7, 0.35)
	if spot.is_empty(): return
	var style: Array = STYLE.get(Db.ISLANDS[v.island].theme, DEFAULT)
	var id := _weighted(style[1])
	var b := Db.default_car_build(id)
	b.paint = Color("f2b824") if id == &"taxi" else PAINTS[randi() % PAINTS.size()]
	b.paint2 = Color("0c0c0e") if id == &"taxi" else b.paint.darkened(0.25); b.neon_on = false; b.tint = randf_range(0.2, 0.7)
	b.merge(CarPlate.issue(v.island), true)
	if id == &"taxi": b.plate = "TAXI %03d" % randi_range(1, 299)
	add(id, b, v.nav, spot, float(style[2]) * randf_range(0.88, 1.14))


func add(id: StringName, b: Dictionary, nav: RoadNav, spot: Dictionary, pace: float) -> Motorist:
	var lane := 1 if nav.width(spot.hop) > 17.0 and randf() < 0.45 else 0
	var u := nav.lane_offset(spot.hop, lane)
	var c: Car = Entities.spawn(&"car", {id = id, build = b, faction = Tuning.FACTION_CIVIL, ai = &"traffic", name = Db.CARS[id].name,
		xform = GroundDirector.on_road(nav, spot.hop, spot.s, u)})
	var m := Motorist.new()
	m.car = c; m.pace = pace; m.skip = 2; m.born = boss.time
	m.drive = RoadDriver.new(c, nav)
	m.drive.lane = lane
	m.drive.cruise = float(SPEED.get(nav.graph.edges[int(spot.hop) >> 1].kind, 13.0)) * pace
	m.drive.wander({hop = spot.hop, s = spot.s})
	c.linear_velocity = -c.global_basis.z * m.drive.cruise * 0.9
	c.hit_something.connect(_on_hit.bind(m))
	people.append(m)
	stats.spawned += 1
	return m


func clear() -> void:
	for m in people:
		m.drive.release()
		if is_instance_valid(m.car): Entities.despawn(m.car.entity_id)
	people.clear()


static func _weighted(w: Dictionary) -> StringName:
	var total := 0.0
	for k: StringName in w: total += float(w[k])
	var r := randf() * total
	for k: StringName in w:
		r -= float(w[k])
		if r <= 0.0: return k
	return w.keys()[0]
