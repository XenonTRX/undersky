class_name Pursuit
extends RefCounted
## The law on the ground, host only: patrols, who is wanted and what is known about them, which units go where, roadblocks,
## arrests. Also runs Tumbledown's road pirates, who use the same brains with worse manners.

const UNITS: Array[int] = [0, 2, 4, 6, 8, 10]           ## on the road for one suspect, by heat
const EVERY: Array[float] = [9.0, 6.0, 5.0, 4.0, 3.2, 2.4] ## s between reinforcements
const EXTRA: Array[int] = [0, 0, 0, 1, 1, 2]              ## more of them, by Db police factor
const MAX_UNITS := 14
const PATROLS: Array[int] = [0, 1, 1, 2, 2, 3]          ## by Db police factor
const FRESH := 1.2                                      ## s for which a sighting counts as "we can see them"
const BUST_SPEED := 3.6
const BUST_RANGE := 9.5
## How each kind of island polices. Anything not listed uses the defaults in style().
const STYLES := {
	&"port": {paint = Color("20365e"), paint2 = Color("e8ecf4")},
	&"industrial": {paint = Color("4a3a24"), paint2 = Color("f0a030"), heavies = 1},
	&"corporate": {paint = Color("0c0e14"), paint2 = Color("3fd8ff"), engine = 1},
	&"mountain": {paint = Color("24443a"), paint2 = Color("e8ecf4"), tires = 1},
	&"fortress": {paint = Color("141a3c"), paint2 = Color("ff3b3b"), heavies = 1, engine = 1},
}


## One wanted (or, on a lawless island, unlucky) crew car and everything known about it.
class Suspect:
	var peer := 0
	var car: Car
	var pos := Vector3.ZERO        ## where the law thinks it is; the truth while somebody can see it
	var vel := Vector3.ZERO
	var speed := 0.0
	var dir := Vector3.FORWARD
	var right := Vector3.RIGHT
	var nav: RoadNav
	var where := {}                ## RoadNav.locate() of pos
	var s := 0.0
	var ahead := PackedInt32Array()## hops it will drive if it keeps going
	var half := 7.0                ## road half width there
	var u := 0.0                   ## metres right of the centre line, in road_right's sense
	var road_right := Vector3.RIGHT
	var seen_at := -99.0
	var island: StringName = &""
	var lawless := false
	var bust := 0.0
	var sent := 0.0
	var dark := false              ## parked in a hideout with the lights off
	var dark_at := Vector3.ZERO
	var sheltered := false
	var jammed := false
	var struck_at := -99.0
	var close := 0                 ## units within arm's reach
	var fast_for := 0.0            ## s spent speeding in front of a patrol
	var out := false               ## arrested, waiting to be driven home


var boss: GroundDirector
var suspects: Array[Suspect] = []
var units: Array[Hunter] = []
var blocks: Array = []             ## [Array of units, transform, expires, id]
var stats := {spawned = 0, wrecked = 0, pits = 0, busts = 0, blocks = 0, spiked = 0}
var _by_peer := {}
var _beat := 0.0
var _spawn_t := 0.0
var _plans := 0
var _was := Heat.State.CLEAR
var _block_t := 18.0
var _emp_t := 12.0
var _emp_unit: Hunter
var _emp_in := 0.0
var _numbers := 0
var _gang_t := 25.0
var _gang_left := 0.0


func _init(d: GroundDirector) -> void:
	boss = d


static func style(island: StringName) -> Dictionary:
	var out := {paint = Color("20365e"), paint2 = Color("e8ecf4"), heavies = 0, engine = 0, tires = 0}
	out.merge(STYLES.get(Db.ISLANDS[island].theme, {}) if island != &"" else {}, true)
	return out


func tick(dt: float) -> void:
	_plans = 2
	_beat += dt
	if _beat >= 0.1:
		_pulse(_beat)
		_beat = 0.0
	for h in units: h.tick(dt)


## Route planning is the expensive part of thinking; two a tick keeps it off the frame time.
func may_plan() -> bool:
	_plans -= 1
	return _plans >= 0


func _pulse(dt: float) -> void:
	var now := boss.time
	_track(dt, now)
	_change_of_state()
	_reap(dt)
	_arrests(dt, now)
	_staff(dt)
	_roadblocks(dt)
	_emp(dt)
	_gang(dt, now)
	boss.sirens.clear()
	for h in units:
		if h.car.siren and h.job != Hunter.Job.PARKED: boss.sirens.append([h.car.global_position, h.car.linear_velocity])
	_cooling()


# ------------------------------------------------------------------ what we know
func _track(dt: float, now: float) -> void:
	suspects.clear()
	for v in boss.viewers:
		if v.car == null or v.nav == null or not is_instance_valid(v.car) or v.car.dead: continue
		var s: Suspect = _by_peer.get(v.peer)
		if s == null or s.car != v.car:
			s = Suspect.new(); s.peer = v.peer; s.car = v.car
			_by_peer[v.peer] = s
		if s.out: continue
		if s.nav != v.nav: s.nav = v.nav; s.ahead = PackedInt32Array(); s.where = {}
		s.island = v.island
		s.lawless = int(Db.ISLANDS[v.island].police) == 0
		s.jammed = v.car.jammer_until > Car.now()
		suspects.append(s)
		if s.dark and (v.pos.distance_to(s.dark_at) > 7.0 or v.vel.length() > 3.0):
			s.dark = false
			Heat.to_all(&"dark", [s.peer, false])
		if now - s.seen_at < FRESH or s.lawless or Heat.level == 0:
			s.pos = v.pos; s.vel = v.vel
		else:
			s.pos += s.vel * dt                    # dead reckoning along the road, for a moment
			s.vel *= exp(-0.5 * dt)
			if not s.ahead.is_empty() and s.speed > 3.0:
				var on := s.nav.along(s.ahead, s.s, s.vel.length() * dt)
				s.pos = on.pos
		s.speed = s.vel.length()
		s.dir = s.vel / s.speed if s.speed > 4.0 else -v.car.global_basis.z
		s.right = Vector3(-s.dir.z, 0.0, s.dir.x).normalized()
		var w := s.nav.locate(s.pos, s.dir, 90.0)
		if not w.is_empty():
			s.where = w; s.s = w.s; s.u = w.u
			s.half = s.nav.width(w.hop) * 0.5
			s.road_right = s.nav.right_at(w.hop, w.s)
			s.ahead = s.nav.foresee(w.hop, w.s, 420.0)


func spotted(h: Hunter, s: Suspect) -> void:
	if h.gang: s.seen_at = boss.time; return
	if Heat.level == 0:
		_patrol_sees(h, s)
		return
	if s.dark:
		s.dark = false
		Heat.to_all(&"dark", [s.peer, false])
	s.seen_at = boss.time
	Heat.sight(s.car.global_position)


## A patrol watching ordinary traffic: speeding gets you noticed, then chased.
func _patrol_sees(h: Hunter, s: Suspect) -> void:
	if boss.quiet or h.job != Hunter.Job.PATROL: return
	var fast := s.car.velocity().length()
	if fast > 37.0: s.fast_for += 0.25
	else: s.fast_for = maxf(s.fast_for - 0.1, 0.0)
	if s.fast_for > 0.9:
		s.fast_for = 0.0
		boss.chatter.crime(&"speeding", s)
		Heat.add(1.02 - minf(Heat.progress, 0.9), &"speeding", s.car.global_position)


## A point on the suspect's likely way that from could reach first.
func intercept(s: Suspect, from: Vector3) -> Dictionary:
	if s.ahead.is_empty(): return {}
	for d: float in [70.0, 130.0, 200.0, 280.0]:
		var p := s.nav.along(s.ahead, s.s, d)
		if (p.pos as Vector3).distance_to(from) * 1.35 / 34.0 < d / maxf(s.speed, 8.0): return p
	return s.nav.along(s.ahead, s.s, 330.0)


func may_strike(h: Hunter) -> bool:
	var most := 1 if h.level() < 4 else 2
	for o in units:
		if o != h and o.target == h.target and o.move == Hunter.Move.PIT: most -= 1
	return most > 0


func struck(h: Hunter) -> void:
	stats.pits += 1
	h.target.struck_at = boss.time
	if not h.gang: boss.chatter.say(&"pit", h.target)


func box_slot(h: Hunter) -> int:
	var used := {}
	for o in units:
		if o != h and o.target == h.target and o.move == Hunter.Move.BOX: used[o.slot] = true
	# Whoever comes from the front takes the front.
	var order: Array = [0, 2, 3, 1, 4, 6, 5, 7] if h.along > 0.0 else [1, 2, 3, 0, 5, 7, 4, 6]
	for i: int in order:
		if not used.has(i): return i
	return 1


# ------------------------------------------------------------------ states
func _wanted() -> Array[Suspect]:
	return suspects.filter(func(s: Suspect) -> bool: return not s.lawless)


func _change_of_state() -> void:
	var st := Heat.state
	if st != _was:
		var from := _was
		_was = st
		boss.chatter.state(from, st, _wanted())
		match st:
			Heat.State.PURSUIT:
				_spawn_t = minf(_spawn_t, 2.0 if from == Heat.State.CLEAR else 1.0)
				_block_t = 16.0
			Heat.State.COOLDOWN: _spread_out()
			Heat.State.CLEAR: _stand_down()
	if st == Heat.State.CLEAR: return
	Heat.creep = 0.0085
	Heat.creep_cap = 5.0 if Heat.island == &"" else minf(2.4 + 0.7 * int(Db.ISLANDS[Heat.island].police), 5.0)
	if st == Heat.State.PURSUIT:
		var w := _wanted()
		for h in units:
			if h.gang or not h.alive() or h.job == Hunter.Job.PARKED or h.job == Hunter.Job.ESCORT and h.target == null and not h.sees: continue
			if h.job != Hunter.Job.HUNT:
				if w.is_empty():
					if h.job != Hunter.Job.SEARCH: h.search_at(h.drive.nav.locate(Heat.last_seen, Vector3.FORWARD, 200.0))
					continue
				h.start(Hunter.Job.HUNT)
			if h.target == null or not h.target in w: h.target = _fairest(h, w)
			if h.target == null: h.search_at(h.drive.nav.locate(Heat.last_seen, Vector3.FORWARD, 200.0))
		# Nobody sees them yet: go to where the crime was, not to where they are.
	# A crew ship sitting on a pad is not invisible.
	for v in boss.viewers:
		if v.car or v.nav == null or Heat.level == 0: continue
		for h in units:
			if h.alive() and not h.gang and h.car.global_position.distance_squared_to(v.pos) < 75.0 * 75.0 and not boss.blocked(h.car.global_position + Vector3.UP * 1.4, v.pos + Vector3.UP * 2.0):
				Heat.sight(v.pos)
				break


func _fairest(h: Hunter, w: Array[Suspect]) -> Suspect:
	var best: Suspect = null; var best_d := INF
	for s in w:
		if s.nav != h.drive.nav: continue
		var share := 0
		for o in units:
			if o != h and o.target == s: share += 1
		var d := s.pos.distance_to(h.car.global_position) + share * 90.0
		if d < best_d: best_d = d; best = s
	return best


## Out of sight. Everyone drives to a different place they might have gone, then looks around there.
func _spread_out() -> void:
	var i := 0
	var w := _wanted()
	for h in units:
		if h.gang or not h.alive() or h.job == Hunter.Job.ESCORT: continue
		var s := h.target if h.target in w else (w[0] if not w.is_empty() else null)
		var goal := {}
		if s and s.nav == h.drive.nav and not s.ahead.is_empty():
			var from := s.nav.along(s.ahead, s.s, 40.0 + 45.0 * (i / 2))
			goal = from
			if i % 2 == 1:                        # every other unit tries a side road off that stretch
				var turns := s.nav.exits[s.nav.end_node(from.hop)]
				if turns.size() > 0:
					var hop := turns[randi() % turns.size()]
					goal = {hop = hop, s = s.nav.length(hop) * 0.6}
		else: goal = h.drive.nav.locate(Heat.last_seen, Vector3.FORWARD, 200.0)
		h.target = null
		h.search_at(goal)
		i += 1


func _stand_down() -> void:
	for h in units:
		if h.gang or h.job == Hunter.Job.ESCORT: continue
		h.target = null
		if h.alive(): h.start(Hunter.Job.LEAVE)
	for s in suspects:
		s.dark = false; s.fast_for = 0.0
	for p: int in _by_peer.keys():
		if _by_peer[p].out: _by_peer.erase(p)
	_block_t = 18.0


# ------------------------------------------------------------------ staffing
func count(gang: bool = false) -> int:
	var n := 0
	for h in units:
		if h.gang == gang and h.alive() and h.job != Hunter.Job.ESCORT: n += 1
	return n


func wanted_units() -> int:
	var w := _wanted().size()
	if w == 0: return 0
	var extra := 0 if Heat.island == &"" else EXTRA[clampi(int(Db.ISLANDS[Heat.island].police), 0, 5)]
	return mini(int((UNITS[Heat.level] + extra) * (1.0 + 0.4 * (w - 1))), MAX_UNITS)


func _staff(dt: float) -> void:
	_spawn_t -= dt
	if _spawn_t > 0.0: return
	if Heat.state == Heat.State.PURSUIT:
		_spawn_t = 0.4
		if count() >= wanted_units(): return
		if _reinforce(): _spawn_t = EVERY[Heat.level]
	elif Heat.state == Heat.State.CLEAR and not boss.quiet:
		_spawn_t = 1.5
		var need := 0
		for v in boss.viewers:
			if v.nav: need += PATROLS[clampi(int(Db.ISLANDS[v.island].police), 0, 5)]
		if count() >= mini(need, 5): return
		var v := boss.next_focus()
		if v == null or int(Db.ISLANDS[v.island].police) == 0: return
		var spot := boss.find_spot(v, 130.0, 320.0, 24.0, 6, 0.3)
		if not spot.is_empty(): spawn(&"cruiser", v.island, v.nav, spot.hop, spot.s, 10.0).start(Hunter.Job.PATROL)


## One more unit, out of sight and where it is useful: ahead for those who block, off to the side for the rest.
func _reinforce() -> bool:
	var s: Suspect = null
	var fewest := 99
	for o in _wanted():
		var n := 0
		for h in units:
			if h.target == o: n += 1
		if n < fewest: fewest = n; s = o
	if s == null or s.dark: return false
	var v := boss.viewer_of(s.peer)
	if v == null or v.nav == null: return false
	var lv := Heat.level
	var look := style(s.island)
	var have := {}
	var heavies := 0
	for h in units:
		if h.target == s and h.alive():
			have[h.role] = int(have.get(h.role, 0)) + 1
			if h.car.build.id == &"bastion": heavies += 1
	var role := Hunter.Role.CHASER
	if lv >= 4 - int(look.heavies) and heavies < (lv - 2) + int(look.heavies): role = Hunter.Role.RAMMER
	elif lv >= 2 and int(have.get(Hunter.Role.BLOCKER, 0)) < 1 + lv / 4 and int(have.get(Hunter.Role.CHASER, 0)) > 0: role = Hunter.Role.BLOCKER
	elif lv >= 2 and int(have.get(Hunter.Role.FLANKER, 0)) < 1 + lv / 3 and int(have.get(Hunter.Role.CHASER, 0)) > 0: role = Hunter.Role.FLANKER
	var spot := {}
	var rolling := 18.0
	if role == Hunter.Role.BLOCKER or role == Hunter.Role.RAMMER:
		for d: float in [230.0, 290.0, 350.0]:
			var p := s.nav.along(s.ahead, s.s, d) if not s.ahead.is_empty() else {}
			if p.is_empty() or v.pos.distance_to(p.pos) < 130.0 or boss.taken(p.pos, 14.0): continue
			if v.pos.distance_to(p.pos) < 300.0 and not boss.hidden(p.pos): continue
			spot = p
			if role == Hunter.Role.RAMMER: spot = {hop = int(p.hop) ^ 1, s = s.nav.length(p.hop) - float(p.s), pos = p.pos}
			break
	if spot.is_empty():
		spot = boss.find_spot(v, 120.0 if role == Hunter.Role.CHASER else 150.0, 290.0, 16.0, 8, 0.75)
		if spot.is_empty(): return false
		# Facing the right way saves a U-turn.
		if s.nav.dir_at(spot.hop, spot.s).dot(s.pos - (spot.pos as Vector3)) < 0.0:
			spot = {hop = int(spot.hop) ^ 1, s = s.nav.length(spot.hop) - float(spot.s), pos = spot.pos}
	var h := spawn(&"bastion" if role == Hunter.Role.RAMMER else &"cruiser", s.island, s.nav, spot.hop, spot.s, rolling)
	h.role = role
	h.target = s
	h.start(Hunter.Job.HUNT)
	return true


func spawn(id: StringName, island: StringName, nav: RoadNav, hop: int, s: float, rolling: float, xform: Transform3D = Transform3D.IDENTITY) -> Hunter:
	var look := style(island)
	var b := Db.default_car_build(id)
	b.paint = look.paint; b.paint2 = look.paint2; b.neon_on = false; b.tint = 0.75
	# Later units are better prepared. The driving stays honest: same physics, stock parts from the shop.
	b.upgrades.engine = clampi(int(look.engine) + (1 if Heat.level >= 4 else 0) + (1 if Heat.level >= 5 else 0), 0, 3)
	b.upgrades.tires = clampi(int(look.tires) + (1 if Heat.level >= 4 else 0), 0, 3)
	if id == &"cruiser" and Heat.level >= 4: b.gadget = &"emp"
	_numbers += 1
	var h := _make(b, nav, hop, s, rolling, Tuning.FACTION_LAW, "%s %d" % ["Bastion" if id == &"bastion" else "Unit", _numbers % 40 + 1], xform)
	h.number = _numbers % 40 + 1
	return h


func _make(b: Dictionary, nav: RoadNav, hop: int, s: float, rolling: float, faction: StringName, title: String, xform: Transform3D = Transform3D.IDENTITY) -> Hunter:
	var t := xform if xform != Transform3D.IDENTITY else GroundDirector.on_road(nav, hop, s, nav.lane_offset(hop))
	var c: Car = Entities.spawn(&"car", {id = b.id, build = b, faction = faction, ai = &"police", name = title, xform = t})
	c.linear_velocity = -c.global_basis.z * rolling
	var h := Hunter.new(self, c, nav)
	c.hit_something.connect(_on_hit.bind(h))
	c.wrecked.connect(_on_wrecked.bind(h))
	units.append(h)
	stats.spawned += 1
	return h


## Takes away what is no longer any use, once nobody can see it go.
func _reap(dt: float) -> void:
	var patrols := 0
	for i in range(units.size() - 1, -1, -1):
		var h := units[i]
		if not is_instance_valid(h.car):
			h.retire(); units.remove_at(i)
			continue
		if h.job == Hunter.Job.ESCORT and h.alive(): continue
		var pos := h.car.global_position
		var v := boss.nearest_viewer(pos)
		var d := INF if v == null else v.pos.distance_to(pos)
		boss.set_lod(h.car, d, 120.0)
		var done := false
		if h.car.dead:
			h.dead_for += dt
			done = h.dead_for > 9.0 and (d > 60.0 or h.dead_for > 40.0)
		elif h.drive.lost or h.car.global_position.y < Game.world.islands.values()[0].global_position.y - 1400.0: done = true
		else:
			match h.job:
				Hunter.Job.HUNT:
					h.idle = h.idle + dt if h.dist > 330.0 and not h.sees else maxf(h.idle - dt, 0.0)
					done = h.idle > 5.0
				Hunter.Job.LEAVE:
					patrols += 1
					if h.car.global_position.distance_squared_to(v.pos if v else Vector3.INF) < 250.0 * 250.0 and patrols <= 1: h.start(Hunter.Job.PATROL)
					done = true
				Hunter.Job.PATROL: done = d > 420.0
				Hunter.Job.SEARCH: done = d > 420.0
		if done and (d > 380.0 or boss.hidden(pos)):
			h.retire(); units.remove_at(i)
			Entities.despawn(h.car.entity_id)


# ------------------------------------------------------------------ contact
func _on_hit(impulse: float, other: Node, h: Hunter) -> void:
	var o := other as Car
	if o == null or o.owner_peer == 0 or h.gang or impulse < 6000.0: return
	var now := boss.time
	if now - h.hit_at < 2.0: return
	# Whose fault was it? Only what the crew drives into us counts.
	var to := (h.car.global_position - o.global_position).normalized()
	var theirs := o.velocity().dot(to)
	if theirs < 8.0 or theirs < -h.car.linear_velocity.dot(to): return
	h.hit_at = now
	h.struck += 1
	if Heat.level == 0:
		boss.chatter.crime(&"ramming", _by_peer.get(o.owner_peer))
		Heat.add(1.05 - minf(Heat.progress, 0.9), &"ramming", h.car.global_position)
	else: Heat.add(0.06, &"ramming", h.car.global_position)


func _on_wrecked(_killer: int, h: Hunter) -> void:
	h.car.siren = false
	if h.gang: return
	stats.wrecked += 1
	# Only if the crew had a hand in it; they do hit walls on their own.
	if h.struck > 0 or h.car.global_position.distance_to(Heat.last_seen) < 60.0:
		Heat.add(0.22, &"wrecked", h.car.global_position)
	boss.chatter.say(&"wrecked", h.target, {n = h.number, heavy = h.car.build.id == &"bastion"})


# ------------------------------------------------------------------ arrests
func _arrests(dt: float, now: float) -> void:
	for s in suspects:
		if s.lawless: continue
		var near := 0
		if Heat.level > 0:
			for h in units:
				if h.alive() and not h.gang and h.job != Hunter.Job.PATROL and not h.car.disabled() and h.car.global_position.distance_to(s.car.global_position) < BUST_RANGE + (2.0 if h.car.build.id == &"bastion" else 0.0): near += 1
		s.close = near
		var sp := s.car.velocity().length()
		var before := s.bust
		if near > 0 and sp < BUST_SPEED and not s.dark:
			s.bust += dt / [9.0, 6.5, 4.6, 3.8, 3.4][mini(near, 4)]
		else:
			s.bust = maxf(s.bust - dt * (0.9 if sp > 7.0 or near == 0 else 0.25), 0.0)
		if before < 0.35 and s.bust >= 0.35: boss.chatter.say(&"boxed", s)
		if s.bust >= 1.0:
			arrest(s)
			continue
		s.sent -= dt
		if s.sent <= 0.0 and (s.bust > 0.0 or before > 0.0):
			s.sent = 0.1
			Heat.set_bust(s.peer, s.bust)
	_wrecks(now)


## A crew car wrecked with the law standing around it counts as an arrest.
func _wrecks(_now: float) -> void:
	for p: int in _by_peer.keys():
		var s: Suspect = _by_peer[p]
		if not is_instance_valid(s.car): _by_peer.erase(p)


func arrest(s: Suspect) -> void:
	s.out = true
	s.bust = 0.0
	stats.busts += 1
	suspects.erase(s)
	boss.chatter.say(&"busted", s)
	Heat.arrest(s.peer)
	for h in units:
		if h.target == s: h.target = null
	if _wanted().is_empty(): Heat.clear.call_deferred()


# ------------------------------------------------------------------ being forgotten
func _cooling() -> void:
	var slowest := INF
	for s in _wanted():
		s.sheltered = false
		for t: Transform3D in Game.world.island(s.island).places(&"hideout"):
			if t.origin.distance_squared_to(s.car.global_position) < 15.0 * 15.0: s.sheltered = true
		var f := (4.0 if s.dark else 1.8 if s.sheltered else 1.0) * (2.2 if s.jammed else 1.0)
		slowest = minf(slowest, f)
	Heat.cooling = 1.0 if slowest == INF else slowest


## A player held still in a hideout. Works only if nobody watched them drive in.
func go_dark(peer: int) -> void:
	var s: Suspect = _by_peer.get(peer)
	if s == null or Heat.state == Heat.State.CLEAR: return
	if boss.time - s.seen_at < 1.5:
		Heat.to_all(&"dark", [peer, false, true])
		return
	s.dark = true; s.dark_at = s.car.global_position
	Heat.to_all(&"dark", [peer, true])


# ------------------------------------------------------------------ roadblocks, EMP, pirates: see below
func _roadblocks(_dt: float) -> void: pass
func _emp(_dt: float) -> void: pass
func _gang(_dt: float, _now: float) -> void: pass


func clear() -> void:
	for h in units:
		h.retire()
		if is_instance_valid(h.car): Entities.despawn(h.car.entity_id)
	units.clear(); suspects.clear(); _by_peer.clear()
