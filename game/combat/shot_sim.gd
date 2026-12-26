class_name ShotSim
extends RefCounted
## Moves every live shot and finds what it hits. Runs on every peer; `mine` marks the shots this peer decides for.
##
## Built around "when could something next happen to this shot?". A straight shot's path is known at birth, so the
## world is ray-tested once, and targets are only looked at again when the closest of them could possibly be in the
## way (`due`). In between a bolt costs one comparison per tick; the GPU moves the picture. Contact is swept in the
## target's own moving frame, so nothing tunnels whatever the closing speed.

enum Mode { STRAIGHT, GUIDED, BEAM, SEED, WELL, MINE }
enum End { HIT, WORLD, EXPIRED, SHOT_DOWN, DECOYED }

const HORIZON := 8.0 / 60.0         ## s: how far ahead one look at the targets is good for
const AGILITY := 120.0              ## m/s^2: hardest a target is assumed to dodge within that time
const WORLD_MASK := Tuning.LAYER_WORLD | Tuning.LAYER_PROPS
const LOCK_CONE := -0.17            ## cos: a missile that has overshot this far off its nose gives up
const DECOY_CHANCE := 0.85
const MISSILE_HULL := 2.2           ## m: how close a bullet must pass to pop a missile

## A Db row with everything the inner loop needs as typed fields.
class Weapon:
	var id: StringName; var kind: StringName; var missile := false; var mode := Mode.STRAIGHT
	var dmg := 0.0; var count := 1; var speed := 0.0; var life := 1.0; var spread := 0.0; var turn := 0.0; var seek := 14.0 ## how sharply it corrects, 1/s; the lag is what a hard break turn exploits
	var radius := 0.0; var reach := 0.0; var splits := 0; var shield_mult := 1.0; var hull_mult := 1.0
	var color := Color.WHITE; var linear := Color.WHITE; var sound: StringName
	var style := 0; var width := 0.3; var length := 6.0; var head := 0.8; var pad := 0.7 ## looks, then hit forgiveness in m
	var body := 0.0; var trail := -1; var trail_width := 1.0; var trail_life := 1.0; var trail_step := 9.0

class Shot:
	var w: Weapon; var uid := 0; var mine := false; var mode := Mode.STRAIGHT; var shooter := 0; var faction := -1
	var born := 0.0; var ends := 0.0; var due := 0.0; var world_due := 0.0; var traced := false
	var org: Vector3; var pos: Vector3; var vel: Vector3; var dir: Vector3; var normal: Vector3; var speed := 0.0
	var dmg := 0.0; var target := 0; var decoy: Vector3; var decoyed := false; var flare_seen := 0.0; var lost := 0.0
	var phase := 0.0; var split_at := INF; var grounded := false; var live := false; var pulse_at := 0.0; var inherit: Vector3
	var aim: Vector3; var smoking := false; var slot := -1; var body := -1; var ribbon := -1; var last: Vector3; var last_dir: Vector3; var last_t := 0.0; var dist := 0.0

class Target:
	var id := 0; var node: Node3D; var pos: Vector3; var vel: Vector3; var now: Transform3D; var before: Transform3D
	var radius := 1.0; var bounds: AABB; var boxes: Array[AABB] = []; var faction := -1; var fresh := true; var precise := false
	var inv_now: Transform3D; var inv_before: Transform3D; var inv_tick := -1

	func local(tick: int) -> void:
		if inv_tick != tick:
			inv_tick = tick
			inv_now = now.affine_inverse(); inv_before = before.affine_inverse()

	## Metres from p to the nearest part of the hull (0 inside).
	func distance_to(p: Vector3) -> float:
		var q := now.affine_inverse() * p
		var best := INF
		for b in boxes:
			best = minf(best, q.distance_to(q.clamp(b.position, b.end)))
		return best

var clock := 0.0
var live: Array[Shot] = []
var fx: CombatFx
var net: Node                       ## Combat: carries what this peer decides to the others
var weapons: Dictionary = {}        ## StringName -> Weapon
var targets: Array[Target] = []
var ray := PhysicsRayQueryParameters3D.new()
var made := 0                       ## Shot objects ever created; stays flat once the pool is warm
var _spare: Array[Shot] = []
var _by_uid: Dictionary = {}        ## missiles, seeds and mines: things peers talk about by name
var _records: Dictionary = {}       ## entity id -> Target
var _factions: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _tick := 0
var _dt := 1.0 / 60.0
# coarse data for the hot loop, entities first, then shootable missiles
var _t_pos := PackedVector3Array(); var _t_vel := PackedVector3Array(); var _t_rad := PackedFloat32Array()
var _t_speed := PackedFloat32Array(); var _t_fac := PackedInt32Array(); var _t_missiles: Array[Shot] = []
var _hit_at: Vector3; var _hit_normal: Vector3; var _hit_i := -1
var _bill: Dictionary = {}          ## target id -> Array of damage infos, sent once per tick


func _init(effects: CombatFx, combat: Node) -> void:
	fx = effects
	net = combat
	for id: StringName in Db.GUNS: weapons[id] = _weapon(id, Db.GUNS[id], false)
	for id: StringName in Db.MISSILES: weapons[id] = _weapon(id, Db.MISSILES[id], true)


func _weapon(id: StringName, d: Dictionary, missile: bool) -> Weapon:
	var w := Weapon.new()
	w.id = id; w.kind = d.kind; w.missile = missile
	w.dmg = d.dmg; w.count = int(d.get("count", 1)); w.speed = d.speed; w.life = d.life
	w.spread = deg_to_rad(float(d.get("spread", 0.0))); w.turn = deg_to_rad(float(d.get("turn", 0.0)))
	w.radius = float(d.get("radius", 0.0)); w.reach = float(d.get("range", w.speed * w.life)); w.splits = int(d.get("split", 0))
	w.shield_mult = float(d.get("shield_mult", 1.0)); w.hull_mult = float(d.get("hull_mult", 1.0))
	w.color = d.color; w.linear = w.color.srgb_to_linear()
	w.sound = StringName(("missile_%s" if missile else "gun_%s") % id)
	match w.kind:
		&"bolt": _look(w, CombatFx.Shot.PULSE, 0.4, 16.0, 3.4)
		&"slug": _look(w, CombatFx.Shot.SLUG, 0.28, 30.0, 2.4)
		&"pellets": _look(w, CombatFx.Shot.PELLET, 0.28, 9.0, 2.2); w.pad = 0.9
		&"beam": _look(w, CombatFx.Shot.LANCE, 0.42, w.reach, 5.0); w.mode = Mode.BEAM; w.pad = 0.5
		&"prism": _look(w, CombatFx.Shot.GLASS, 0.5, 20.0, 3.4)
		&"gravity": _look(w, CombatFx.Shot.UNDERTOW, 1.2, 14.0, 6.5); w.mode = Mode.SEED; w.pad = 30.0
		&"homing", &"disruptor", &"swarm":
			w.mode = Mode.GUIDED
			if missile:
				var small := w.kind == &"swarm"
				_look(w, CombatFx.Shot.FLAME, 0.34 if small else 0.5, 4.0 if small else 7.0, 2.4 if small else 3.8)
				w.body = 2.0 if small else 3.4; w.pad = w.radius * 0.4
				w.trail = CombatFx.Trail.STATIC if w.kind == &"disruptor" else CombatFx.Trail.SMOKE
				w.trail_width = 0.6 if small else 1.0; w.trail_life = 2.0 if small else 3.4
				w.seek = 2.0 if small else (7.0 if w.kind == &"disruptor" else 2.0)
				if w.kind == &"disruptor": w.trail_life = 0.8; w.trail_width = 1.1
			else:
				_look(w, CombatFx.Shot.SINGER, 0.35, 7.0, 3.6)
				w.trail = CombatFx.Trail.SONG; w.trail_width = 1.1; w.trail_life = 0.75; w.trail_step = 8.0; w.pad = 1.4
		&"mine": _look(w, CombatFx.Shot.SEED, 0.5, 0.0, 7.0); w.mode = Mode.MINE; w.body = 2.4
	return w


func _look(w: Weapon, style: int, width: float, length: float, head: float) -> void:
	w.style = style; w.width = width; w.length = length; w.head = head


func faction_index(f: Variant) -> int:
	if f == null or StringName(f) == &"": return -2 # nobody's: hurts and is hurt by everyone
	var k := StringName(f)
	if not _factions.has(k): _factions[k] = _factions.size()
	return _factions[k]


func clear() -> void:
	for s in live:
		s.live = false
		_spare.append(s)
	live.clear()
	targets.clear()
	_by_uid.clear()
	_records.clear()
	_bill.clear()
	_t_missiles.clear()


func rebase() -> void:
	clock = 0.0


# ------------------------------------------------------------------ birth
## Every peer runs this with the same arguments; uid seeds the scatter so all of them see the same shot.
func spawn(w: Weapon, shooter: Node3D, muzzle: Vector3, dir: Vector3, inherit: Vector3, target: int, uid: int) -> void:
	_rng.seed = uid
	dir = dir.normalized()
	var mine: bool = shooter.get_multiplayer_authority() == Net.my_id()
	var fac := faction_index(shooter.get(&"faction"))
	fx.muzzle(w.id, muzzle, dir, inherit, w.color)
	fx.sound(w.sound, muzzle, 0.0, 1.0, 0.035)
	for i in w.count:
		var s := _take()
		s.w = w; s.uid = uid + i; s.mine = mine; s.mode = w.mode; s.shooter = shooter.entity_id; s.faction = fac
		s.born = clock; s.ends = clock + w.life; s.due = 0.0; s.dmg = w.dmg; s.target = target; s.inherit = inherit
		s.org = muzzle; s.pos = muzzle; s.speed = w.speed; s.phase = _rng.randf() * TAU
		s.aim = dir
		s.dir = _scatter(dir, w.spread)
		s.vel = s.dir * w.speed + inherit
		match w.mode:
			Mode.STRAIGHT:
				if w.splits > 0: s.split_at = clock + 0.24
				_draw_straight(s)
			Mode.GUIDED, Mode.SEED:
				s.slot = fx.shots.take()
				if w.missile:
					# Kicked off the rail, then the motor catches. Racks fan out before they converge.
					var side := _any_side(dir).rotated(dir, TAU * i / maxf(w.count, 1.0) + s.phase * 0.2)
					s.dir = (dir + side * (0.24 if w.count > 1 else 0.0)).normalized()
					s.speed = maxf(inherit.dot(dir), 0.0) + 35.0
					s.vel = s.dir * s.speed
					s.body = fx.bodies.take()
				elif w.mode == Mode.GUIDED:
					s.speed = w.speed + maxf(inherit.dot(dir), 0.0)
					s.vel = s.dir * s.speed
				if w.mode == Mode.SEED: s.ends = clock + 1.5
				_by_uid[s.uid] = s
			Mode.MINE:
				s.vel = inherit * 0.55 - dir * w.speed
				s.slot = fx.shots.take(); s.body = fx.mines.take()
				_by_uid[s.uid] = s
		live.append(s)


func _take() -> Shot:
	var s: Shot
	if _spare.is_empty():
		s = Shot.new()
		made += 1
	else:
		s = _spare.pop_back()
	s.live = true; s.traced = false; s.decoyed = false; s.flare_seen = 0.0; s.lost = 0.0; s.split_at = INF; s.grounded = false
	s.smoking = false; s.slot = -1; s.body = -1; s.ribbon = -1; s.world_due = 0.0; s.dist = 0.0; s.pulse_at = 0.0
	return s


func _scatter(dir: Vector3, spread: float) -> Vector3:
	if spread <= 0.0:
		return dir
	return (dir + _any_side(dir).rotated(dir, _rng.randf() * TAU) * tan(spread) * sqrt(_rng.randf())).normalized()


static func _any_side(dir: Vector3) -> Vector3:
	return dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()


func _draw_straight(s: Shot) -> void:
	var w := s.w
	s.slot = fx.shots.take()
	if s.slot >= 0:
		fx.shots.write(s.slot, s.org, s.vel, Vector3(w.width, w.style, w.head), s.dir * w.length, w.linear, Color(s.born, w.life + 0.05, s.phase, 1.0))


# ------------------------------------------------------------------ the tick
func tick(dt: float) -> void:
	_dt = dt
	clock += dt
	_tick += 1
	if live.is_empty():
		return
	_refresh_targets()
	var i := 0
	while i < live.size():
		var s := live[i]
		if not s.live: pass # ended by somebody else since last tick
		elif s.mode == Mode.STRAIGHT:
			if clock >= s.due or clock >= s.ends or clock >= s.split_at:
				_step_straight(s)
		elif s.mode == Mode.GUIDED or s.mode == Mode.SEED: _step_guided(s)
		elif s.mode == Mode.WELL: _step_well(s)
		elif s.mode == Mode.MINE: _step_mine(s)
		else: _step_beam(s)
		if s.live:
			i += 1
		else:
			live[i] = live[-1]
			live.pop_back()
			_spare.append(s)
	if not _bill.is_empty():
		_send_bill()


func _refresh_targets() -> void:
	var n := 0
	targets.clear()
	_t_missiles.clear()
	for id: int in Entities.by_id:
		var e: Variant = Entities.by_id[id]
		if not is_instance_valid(e):
			continue
		var t: Target = _records.get(id)
		if t == null or t.node != e:
			t = _record(id, e)
			_records[id] = t
		if t.faction == -1: # not something you can shoot
			continue
		if (e is Ship and e.state == Ship.State.DEAD) or (e is Car and e.dead):
			continue
		t.before = t.now
		t.now = t.node.global_transform
		if t.fresh or t.before.origin.distance_squared_to(t.now.origin) > 400.0: # teleported: don't sweep across the map
			t.fresh = false
			t.before = t.now
		t.pos = t.now * t.bounds.get_center()
		t.vel = t.node.velocity() if t.node.has_method(&"velocity") else (t.now.origin - t.before.origin) / _dt
		targets.append(t)
	n = targets.size()
	for s in live:
		if s.body >= 0 and s.mode != Mode.WELL: _t_missiles.append(s)
	var all := n + _t_missiles.size()
	_t_pos.resize(all); _t_vel.resize(all); _t_rad.resize(all); _t_speed.resize(all); _t_fac.resize(all)
	for k in n:
		var t := targets[k]
		_t_pos[k] = t.pos; _t_vel[k] = t.vel; _t_rad[k] = t.radius; _t_speed[k] = t.vel.length(); _t_fac[k] = t.faction
	for k in _t_missiles.size():
		var s := _t_missiles[k]
		_t_pos[n + k] = s.pos; _t_vel[n + k] = s.vel; _t_rad[n + k] = MISSILE_HULL; _t_speed[n + k] = s.vel.length(); _t_fac[n + k] = s.faction


func _record(id: int, e: Node3D) -> Target:
	var t := Target.new()
	t.id = id; t.node = e
	if not e.has_method(&"take_damage"):
		return t
	t.faction = faction_index(e.get(&"faction"))
	var inv := e.global_transform.affine_inverse()
	for cs: CollisionShape3D in e.find_children("*", "CollisionShape3D", true, false):
		if cs.disabled or cs.shape == null or (cs.get_parent() is Area3D):
			continue
		var box := inv * cs.global_transform * _shape_box(cs.shape)
		t.boxes.append(box)
		if box.size.length() > 45.0 and (cs.shape is ConvexPolygonShape3D or cs.shape is ConcavePolygonShape3D):
			t.precise = true # a big hull's box is mostly air: ask the physics engine instead
	if t.boxes.is_empty():
		var l := 8.0
		var st: Variant = e.get(&"stats")
		if st is Dictionary: l = float(st.get("length", 4.3))
		t.boxes.append(AABB(Vector3(-0.3, -0.12, -0.45) * l, Vector3(0.6, 0.24, 0.9) * l))
	t.bounds = t.boxes[0]
	for b in t.boxes: t.bounds = t.bounds.merge(b)
	t.radius = t.bounds.size.length() * 0.5
	return t


static func _shape_box(sh: Shape3D) -> AABB:
	if sh is BoxShape3D: return AABB(sh.size * -0.5, sh.size)
	if sh is SphereShape3D: return AABB(Vector3.ONE * -sh.radius, Vector3.ONE * sh.radius * 2.0)
	if sh is CapsuleShape3D or sh is CylinderShape3D: return AABB(Vector3(-sh.radius, -sh.height * 0.5, -sh.radius), Vector3(sh.radius * 2.0, sh.height, sh.radius * 2.0))
	return sh.get_debug_mesh().get_aabb()


func record_of(id: int) -> Target:
	var e := Entities.get_entity(id)
	if e == null:
		return null
	var t: Target = _records.get(id)
	if t == null or t.node != e:
		t = _record(id, e)
		_records[id] = t
	t.now = e.global_transform
	return t


func forget(id: int) -> void:
	_records.erase(id)


# ------------------------------------------------------------------ contact
## Tests the last stretch a->b of a shot against every target and decides when to look again.
## True on contact: _hit_at, _hit_normal, _hit_i (index into the coarse arrays) say with what.
func _scan(s: Shot, a: Vector3, b: Vector3, pad: float, a_time: float) -> bool:
	var fac := s.faction
	var speed := s.vel.length()
	var soonest := HORIZON
	var found := 2.0
	var step := a.distance_to(b)
	var n := _t_pos.size()
	var ships := targets.size()
	for i in n:
		if _t_fac[i] == fac:
			continue # crews, gangs and patrols never hit their own
		var rel := _t_pos[i] - b
		var reach := _t_rad[i] + pad
		var far := reach + (speed + _t_speed[i]) * HORIZON + step
		var d2 := rel.length_squared()
		if d2 > far * far:
			continue
		var rv := _t_vel[i] - s.vel
		var v2 := maxf(rv.length_squared(), 1.0)
		var gap := sqrt(d2) - reach
		var tc := clampf(-rel.dot(rv) / v2, 0.0, HORIZON)
		if (rel + rv * tc).length() - reach < 0.5 + 0.5 * AGILITY * tc * tc:
			soonest = minf(soonest, maxf(gap - 0.5, 0.0) / (sqrt(v2) + AGILITY * HORIZON))
		if gap > step + 6.0:
			continue
		var f := _sweep(targets[i], a, b, pad, a_time) if i < ships else _pass(_t_missiles[i - ships], a, b)
		if f < found:
			found = f; _hit_i = i
			_hit_at = a.lerp(b, f)
			if i < ships: _hit_normal = targets[i].now.basis.orthonormalized() * _local_normal
			else: _hit_normal = -s.dir
	s.due = clock + maxf(soonest, _dt) - 0.0001
	return found <= 1.0


var _local_normal: Vector3

## Fraction along a->b where the segment enters the target, 2 for a miss. Both ends are taken into the target's
## frame at their own moment, which is what makes a head-on 1000 m/s pass as safe as a parked one.
func _sweep(t: Target, a: Vector3, b: Vector3, pad: float, a_time: float) -> float:
	t.local(_tick)
	var k := clampf((clock - a_time) / _dt, 0.0, 1.0)
	var la := t.inv_before * a if k > 0.99 else (t.inv_now * a).lerp(t.inv_before * a, k)
	var lb := t.inv_now * b
	if t.precise:
		return _ask_physics(t, t.now * la, b, pad)
	var d := lb - la
	var best := 2.0
	for box in t.boxes:
		var lo := box.position - Vector3(pad, pad, pad)
		var hi := box.end + Vector3(pad, pad, pad)
		var t0 := 0.0
		var t1 := 1.0
		var axis := -1
		for x in 3:
			if absf(d[x]) < 0.0001:
				if la[x] < lo[x] or la[x] > hi[x]: t1 = -1.0; break
				continue
			var u := (lo[x] - la[x]) / d[x]
			var v := (hi[x] - la[x]) / d[x]
			if u > v:
				var w := u; u = v; v = w
			if u > t0: t0 = u; axis = x
			t1 = minf(t1, v)
			if t0 > t1: break
		if t0 <= t1 and t0 < best:
			best = t0
			_local_normal = Vector3.ZERO
			if axis >= 0: _local_normal[axis] = -signf(d[axis])
			else: _local_normal = -d.normalized()
	return best


func _ask_physics(t: Target, a: Vector3, b: Vector3, pad: float) -> float:
	ray.from = a - (b - a).normalized() * pad
	ray.to = b + (b - a).normalized() * pad
	ray.collision_mask = 0xffffffff & ~WORLD_MASK
	var hit := t.node.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or (hit.collider != t.node and not t.node.is_ancestor_of(hit.collider)):
		return 2.0
	_local_normal = t.now.basis.orthonormalized().inverse() * (hit.normal as Vector3)
	return clampf(a.distance_to(hit.position) / maxf(a.distance_to(b), 0.001), 0.0, 1.0)


## Bullet against missile: closest approach within the tick.
func _pass(m: Shot, a: Vector3, b: Vector3) -> float:
	if not m.live:
		return 2.0
	var ma := m.pos - m.vel * _dt
	var rel := a - ma
	var rv := (b - a) - m.vel * _dt
	var k := clampf(-rel.dot(rv) / maxf(rv.length_squared(), 0.0001), 0.0, 1.0)
	return k if (rel + rv * k).length() < MISSILE_HULL else 2.0


func _space() -> PhysicsDirectSpaceState3D:
	return fx.get_viewport().find_world_3d().direct_space_state


# ------------------------------------------------------------------ straight shots
func _step_straight(s: Shot) -> void:
	if not s.traced:
		s.traced = true
		ray.from = s.org
		ray.to = s.org + s.vel * s.w.life
		ray.collision_mask = WORLD_MASK
		var hit := _space().intersect_ray(ray)
		if not hit.is_empty():
			s.grounded = true
			s.normal = hit.normal
			s.ends = s.born + s.w.life * s.org.distance_to(hit.position) / maxf(s.org.distance_to(ray.to), 0.001)
	var t1 := minf(clock, s.ends)
	var t0 := clampf(clock - _dt, s.born, t1)
	var b := s.org + s.vel * (t1 - s.born)
	if _scan(s, s.org + s.vel * (t0 - s.born), b, s.w.pad, t0):
		_strike(s)
		return
	if clock >= s.ends:
		if s.grounded:
			fx.impact(s.w.id, b, s.normal, Vector3.ZERO, s.w.color)
			fx.sound(&"hull_hit", b, -8.0, 0.8, 0.06)
		_end(s)
	elif clock >= s.split_at:
		_split(s, b)


func _strike(s: Shot) -> void:
	if _hit_i >= targets.size():
		var m := _t_missiles[_hit_i - targets.size()]
		fx.impact(s.w.id, _hit_at, _hit_normal, m.vel, s.w.color)
		if s.mine: net.finish_shot(m.uid, m.pos, End.SHOT_DOWN)
	else:
		_hit(s, targets[_hit_i], _hit_at, _hit_normal)
	_end(s)


## Show a gun hit on every peer; charge for it only on the shooter's.
func _hit(s: Shot, t: Target, at: Vector3, normal: Vector3) -> void:
	var sh: Variant = t.node.get(&"shield")
	if sh != null and float(sh) > 1.0:
		fx.shield_hit(t.node, t.bounds, at, sqrt(s.dmg / 18.0), s.w.color.lerp(Color(0.3, 0.75, 1.0), 0.45))
		fx.glow(CombatFx.Glow.SOFT, at, 0.8, 2.2, 0.12, s.w.color, 1.0, t.vel)
		fx.sound(&"shield_hit", at, -2.0, 1.0, 0.06)
	else:
		fx.impact(s.w.id, at, normal, t.vel, s.w.color)
		fx.sound(&"hull_hit", at, 0.0, 1.0, 0.05)
	if s.mine:
		charge(t.id, s, s.dmg, at, s.dir)


## Damage is collected per tick so eight pellets are one message.
func charge(id: int, s: Shot, amount: float, at: Vector3, dir: Vector3) -> void:
	var list: Array = _bill.get(id, [])
	if list.is_empty():
		_bill[id] = list
	for info: Dictionary in list:
		if info.type == s.w.id and info.source == s.shooter:
			info.amount += amount
			return
	list.append({amount = amount, source = s.shooter, pos = at, type = s.w.id, dir = dir, shield_mult = s.w.shield_mult, hull_mult = s.w.hull_mult})


func _send_bill() -> void:
	for id: int in _bill:
		for info: Dictionary in _bill[id]:
			Entities.damage(id, info)
	_bill.clear()


func _end(s: Shot) -> void:
	s.live = false
	fx.shots.release(s.slot)
	if s.body >= 0:
		(fx.mines if s.w.mode == Mode.MINE else fx.bodies).release(s.body)
	s.slot = -1; s.body = -1
	_by_uid.erase(s.uid)


# ------------------------------------------------------------------ glasswind
var _shard: Weapon

## The bolt comes apart into coloured shards that lean toward whatever is in front of them.
func _split(s: Shot, at: Vector3) -> void:
	if _shard == null:
		_shard = Weapon.new()
		_shard.id = s.w.id; _shard.kind = &"shard"; _shard.mode = Mode.GUIDED; _shard.speed = s.w.speed * 0.9; _shard.life = 0.95
		_shard.turn = deg_to_rad(75.0); _shard.radius = 0.0; _shard.pad = 1.0; _shard.sound = s.w.sound
		_look(_shard, CombatFx.Shot.SHARD, 0.32, 16.0, 2.6)
	_rng.seed = s.uid + 77
	var prey := acquire(s.faction, at, s.dir, 520.0, 0.93)
	fx.glow(CombatFx.Glow.SPARKLE, at, 2.5, 5.5, 0.3, s.w.color, 1.6)
	fx.glow(CombatFx.Glow.RING, at, 0.5, 5.0, 0.3, Color(1.0, 0.6, 0.85), 1.0, Vector3.ZERO, s.dir)
	fx.sound(s.w.sound, at, -8.0, 1.7, 0.05)
	var side := _any_side(s.dir).rotated(s.dir, s.phase)
	for i in s.w.splits:
		var c := _take()
		c.w = _shard; c.uid = s.uid; c.mine = s.mine; c.mode = Mode.GUIDED; c.shooter = s.shooter; c.faction = s.faction
		c.born = clock; c.ends = clock + _shard.life; c.due = 0.0; c.dmg = s.w.dmg * 0.6; c.target = prey
		c.dir = (s.dir + side.rotated(s.dir, TAU * i / s.w.splits) * 0.09).normalized()
		c.speed = _shard.speed; c.vel = c.dir * c.speed; c.pos = at; c.org = at; c.phase = i
		c.slot = fx.shots.take()
		live.append(c)
	_end(s)


const SHARD_TINTS: Array[Color] = [Color(1.0, 0.3, 0.24), Color(1.0, 0.72, 0.16), Color(0.16, 1.0, 0.55), Color(0.3, 0.35, 1.0)]


## Best target inside a cone, by angle first. 0 if none. Uses the same hostility rules as everything else.
func acquire(faction: int, from: Vector3, dir: Vector3, reach: float, cos_cone: float) -> int:
	var best := 0
	var score := 0.0
	for t in targets:
		if t.faction == faction:
			continue
		var rel := t.pos - from
		var d := rel.length()
		if d > reach or d < 1.0:
			continue
		var c := rel.dot(dir) / d
		if c > cos_cone and c - d / reach * 0.1 > score:
			score = c - d / reach * 0.1; best = t.id
	return best


# ------------------------------------------------------------------ sunlance
func _step_beam(s: Shot) -> void:
	var far := s.org + s.dir * s.w.reach
	if not s.traced:
		s.traced = true
		ray.from = s.org; ray.to = far; ray.collision_mask = WORLD_MASK
		var hit := _space().intersect_ray(ray)
		if not hit.is_empty():
			far = hit.position; s.grounded = true; s.normal = hit.normal
		var best := 2.0
		var who: Target = null
		var n := Vector3.ZERO
		for t in targets:
			if t.faction == s.faction or (t.pos - s.org).cross(s.dir).length() > t.radius + 1.0:
				continue
			var f := _sweep(t, s.org, far, s.w.pad, clock)
			if f < best:
				best = f; who = t; n = t.now.basis.orthonormalized() * _local_normal
		for m in _t_missiles: # a beam is a fine way to clear the air
			if m.faction != s.faction and (m.pos - s.org).dot(s.dir) > 0.0 and (m.pos - s.org).cross(s.dir).length() < MISSILE_HULL * 1.5 \
					and m.pos.distance_to(s.org) < s.org.distance_to(far) * minf(best, 1.0) and s.mine:
				net.finish_shot(m.uid, m.pos, End.SHOT_DOWN)
		if who:
			far = s.org.lerp(far, best)
			_hit(s, who, far, n)
			if s.mine: net.shove(who.id, s.dir * 5.0)
			fx.glow(CombatFx.Glow.FLARE, far, 5.0, 12.0, 0.3, s.w.color, 1.0, who.vel)
		elif s.grounded:
			fx.impact(s.w.id, far, s.normal, Vector3.ZERO, s.w.color)
		s.slot = fx.shots.take()
		if s.slot >= 0:
			fx.shots.write(s.slot, s.org, s.inherit, Vector3(s.w.width, s.w.style, s.w.head), far - s.org, s.w.linear, Color(s.born, s.w.life, s.born, 0.0))
	if clock >= s.ends:
		_end(s)


# ------------------------------------------------------------------ missiles, orbs, shards
func _step_guided(s: Shot) -> void:
	var w := s.w
	var age := clock - s.born
	var from := s.pos
	if w.missile:
		s.speed = move_toward(s.speed, w.speed, (0.0 if age < 0.14 else 420.0) * _dt)
	var t: Target = null
	if s.target != 0:
		t = _records.get(s.target)
		if t == null or not is_instance_valid(t.node) or not Entities.by_id.has(s.target): s.target = 0; t = null
	if t and w.missile and s.mine: _check_flares(s, t)
	if (t or s.decoyed or w.count > 1) and w.turn > 0.0 and age > (0.22 if w.missile else 0.05):
		var want: Vector3
		if s.decoyed:
			s.decoy.y -= 6.0 * _dt
			want = s.decoy - s.pos
		elif t == null:
			want = s.aim # a rack with no lock closes back up along the sight line
		else:
			var aim := Combat.lead(s.pos, Vector3.ZERO, t.pos, t.vel, maxf(s.speed, 1.0))
			want = aim - s.pos
			if w.count > 1: # racks corkscrew in, straightening as they close
				var far := clampf((want.length() - 60.0) / 300.0, 0.0, 1.0)
				want += _any_side(s.dir).rotated(s.dir, age * 3.4 + s.phase) * want.length() * 0.09 * far
			if w.missile:
				s.lost = s.lost + _dt if (t.pos - s.pos).normalized().dot(s.dir) < LOCK_CONE else 0.0
				if s.lost > 0.35: s.target = 0
		var angle := s.dir.angle_to(want)
		if angle > 0.0005:
			var axis := s.dir.cross(want)
			if axis.length_squared() > 1e-8:
				s.dir = s.dir.rotated(axis.normalized(), minf(angle * minf(w.seek * _dt, 1.0), w.turn * _dt)).normalized()
	s.vel = s.dir * s.speed + (s.inherit * exp(-age * 2.0) if w.mode == Mode.SEED else Vector3.ZERO)
	s.pos += s.vel * _dt
	if clock >= s.world_due:
		s.world_due = clock + 5.0 * _dt
		ray.from = from; ray.to = from + s.vel * _dt * 7.0; ray.collision_mask = WORLD_MASK
		var hit := _space().intersect_ray(ray)
		s.grounded = not hit.is_empty()
		if s.grounded: s.normal = hit.normal; s.org = hit.position
	var landed := s.grounded and (s.org - s.pos).dot(s.vel) <= 0.0
	if landed: s.pos = s.org # so nothing just behind the wall counts as touched
	# Peers only watch each other's missiles; their owner says when they go off.
	var owned := s.mine or (not w.missile and w.mode != Mode.SEED)
	if owned and clock >= s.due and _scan(s, from, s.pos, w.pad, clock - _dt):
		if w.missile and _hit_i < targets.size():
			_warhead(s, targets[_hit_i], _hit_at)
			return
		if w.mode == Mode.SEED and _hit_i < targets.size():
			net.open_well(s.uid, _hit_at)
			return
		if not w.missile and w.mode != Mode.SEED:
			_strike(s)
			return
	if landed:
		if not owned:
			return # gone into the scenery here; its owner's verdict is on the way
		if w.missile:
			_warhead(s, null, s.org + s.normal * 0.5)
		elif w.mode == Mode.SEED:
			net.open_well(s.uid, s.org + s.normal * 8.0)
		else:
			fx.impact(w.id, s.org, s.normal, Vector3.ZERO, w.color)
			_end(s)
		return
	if s.decoyed and s.mine and s.pos.distance_to(s.decoy) < 9.0:
		net.finish_shot(s.uid, s.pos, End.DECOYED)
		return
	if clock >= s.ends:
		if w.mode == Mode.SEED and s.mine: net.open_well(s.uid, s.pos)
		elif w.missile and s.mine: net.finish_shot(s.uid, s.pos, End.EXPIRED)
		elif not w.missile and w.mode != Mode.SEED: _end(s)
		elif clock > s.ends + 1.0: _end(s) # the owner's word never came
		return
	_draw_guided(s, from)


func _draw_guided(s: Shot, from: Vector3) -> void:
	var w := s.w
	var back := s.pos
	if s.body >= 0:
		var up := _any_side(s.dir).rotated(s.dir, s.phase + (clock - s.born) * 4.0)
		var b := Basis(up.cross(s.dir), up, -s.dir)
		fx.bodies.write(s.body, s.pos, b.x * w.body, b.y * w.body, b.z * w.body, w.linear, Color(s.vel.x, s.vel.y, s.vel.z, clock))
		back = s.pos - s.dir * w.body * 0.5
	if s.slot >= 0:
		var lit := 1.0 if not w.missile else smoothstep(0.08, 0.2, clock - s.born)
		var tint := SHARD_TINTS[int(s.phase) % 4].srgb_to_linear() if w.kind == &"shard" else w.linear
		var run := s.dir * minf(w.length, (clock - s.born) * s.speed)
		fx.shots.write(s.slot, back, s.vel, Vector3(w.width * lit, w.style, w.head * lit), run, tint, Color(clock, 0.1, s.born - s.phase, 0.0))
	if w.trail >= 0 and (not w.missile or clock - s.born > 0.1):
		if not s.smoking:
			s.smoking = true
			s.last = back; s.last_dir = s.dir; s.last_t = clock; s.dist = s.phase * 100.0
		s.ribbon = fx.trail(s.ribbon, w.trail, s.last, back, s.last_dir, s.dir, s.last_t, clock, w.trail_life, s.dist, w.linear, w.trail_width)
		var d := s.last.distance_to(back)
		if d > w.trail_step:
			s.last = back; s.last_dir = s.dir; s.last_t = clock; s.dist += d; s.ribbon = -1


func _check_flares(s: Shot, t: Target) -> void:
	var until: Variant = t.node.get(&"flare_until")
	if until == null or float(until) <= Time.get_ticks_msec() / 1000.0 or float(until) == s.flare_seen:
		return
	if s.pos.distance_squared_to(t.pos) > 1000.0 * 1000.0:
		return
	s.flare_seen = float(until) # one roll of the dice per release
	_rng.seed = s.uid + int(s.flare_seen * 100.0)
	if _rng.randf() < DECOY_CHANCE:
		var away := t.vel.normalized() if t.vel.length() > 5.0 else -t.now.basis.z
		net.decoy_shot(s.uid, t.pos - away * (t.radius + 14.0) + Vector3(_rng.randf_range(-18, 18), -10.0, _rng.randf_range(-18, 18)))


## Direct hit for full damage, everyone else in the blast for less the further out they are.
func _warhead(s: Shot, direct: Target, at: Vector3) -> void:
	for t in targets:
		if t.faction == s.faction:
			continue
		var share := 1.0
		if t != direct:
			var d := t.distance_to(at)
			if d >= s.w.radius: continue
			share = 0.7 * (1.0 - d / s.w.radius)
		charge(t.id, s, s.dmg * share, at, at.direction_to(t.pos))
		if s.w.kind != &"disruptor": net.shove(t.id, (at.direction_to(t.pos) + s.dir * 0.5) * s.dmg * share * 0.05)
	net.finish_shot(s.uid, at, End.HIT)


## Every peer, when a missile's owner says how it ended.
func finish(uid: int, at: Vector3, why: int) -> void:
	var s: Shot = _by_uid.get(uid)
	if s == null or not s.live:
		return
	var w := s.w
	if s.ribbon >= 0: # let the smoke reach the blast
		fx.trail(s.ribbon, w.trail, s.last, at, s.last_dir, s.dir, s.last_t, clock, w.trail_life, s.dist, w.linear, w.trail_width)
	match why:
		End.EXPIRED, End.DECOYED:
			fx.glow(CombatFx.Glow.SOFT, at, 1.0, 5.0, 0.2, w.color, 1.2)
			fx.puff(at, 1.2, 0.6, 2.4, 1.0, 0.8, CombatFx.SOOT, 0.7)
			fx.sound(&"explosion", at, -8.0, 1.5, 0.08)
		_:
			if w.kind == &"mine":
				if s.mine: _discharge(s, at)
			elif w.kind == &"disruptor":
				if why == End.HIT: fx.emp(at, w.radius * 0.6, s.vel * 0.05)
				else: fx.emp(at, 5.0)
			else:
				fx.explosion(at, w.radius * (1.0 if w.count == 1 else 0.85) * (1.0 if why != End.SHOT_DOWN else 0.6), Vector3.ZERO, w.color.lerp(CombatFx.WARM, 0.5))
	_end(s) # the tick loop returns it to the pool


func decoy(uid: int, at: Vector3) -> void:
	var s: Shot = _by_uid.get(uid)
	if s:
		s.decoyed = true; s.decoy = at; s.target = 0


# ------------------------------------------------------------------ undertow
func become_well(uid: int, at: Vector3) -> void:
	var s: Shot = _by_uid.get(uid)
	if s == null:
		return
	fx.shots.release(s.slot)
	s.slot = -1
	s.mode = Mode.WELL; s.pos = at; s.vel = Vector3.ZERO; s.ends = clock + s.w.life; s.pulse_at = clock + 0.25
	fx.open_well(at, s.w.radius, s.w.life, s.w.color)
	fx.sound(s.w.sound, at, 4.0, 0.6, 0.0)


func _step_well(s: Shot) -> void:
	var r := s.w.radius
	var hurt := s.mine and clock >= s.pulse_at
	if hurt: s.pulse_at += 0.25
	for t in targets:
		if t.faction == s.faction:
			continue
		var rel := s.pos - t.pos
		var d := rel.length()
		if d > r + t.radius * 0.5:
			continue
		var close := clampf(1.0 - d / r, 0.0, 1.0)
		if hurt: charge(t.id, s, s.dmg * 0.25 * (0.5 + close), t.pos, rel / maxf(d, 0.01))
		if t.node is RigidBody3D and not t.node.freeze and t.node.is_multiplayer_authority():
			drag(t.node, rel, d, close, _dt)
	if clock >= s.ends:
		fx.close_well(s.pos, r, s.w.color)
		fx.sound(&"explosion", s.pos, 2.0, 0.7, 0.05)
		if s.mine:
			for t in targets:
				var rel := t.pos - s.pos
				if t.faction != s.faction and rel.length() < r * 0.6:
					charge(t.id, s, s.dmg * 0.75, t.pos, rel.normalized())
					net.shove(t.id, rel.normalized() * 22.0)
		_end(s)


## Inward pull that beats any engine, a sideways component so victims orbit rather than hang, and enough damping
## near the middle that they are held instead of slingshot out.
static func drag(b: RigidBody3D, rel: Vector3, d: float, close: float, dt: float) -> void:
	var pull := rel / maxf(d, 0.01)
	var v := b.linear_velocity
	v += pull * lerpf(95.0, 210.0, close) * minf(d / 12.0, 1.0) * dt
	v += pull.cross(Vector3.UP) * 45.0 * close * dt
	v -= v * close * close * 2.4 * dt
	b.linear_velocity = v
	b.angular_velocity += Vector3(sin(d * 0.3), cos(d * 0.2), sin(d * 0.17)) * close * 2.0 * dt


# ------------------------------------------------------------------ stormseed
func _step_mine(s: Shot) -> void:
	s.vel *= exp(-2.4 * _dt)
	s.pos += s.vel * _dt
	var age := clock - s.born
	var spin := Basis(Vector3(0.3, 1.0, 0.2).normalized(), s.phase + age * 1.1)
	var size := s.w.body * minf(age * 5.0, 1.0)
	var armed := age > 0.9
	fx.mines.write(s.body, s.pos, spin.x * size, spin.y * size, spin.z * size, s.w.linear, Color(s.vel.x, s.vel.y, s.vel.z, clock))
	if s.slot >= 0:
		fx.shots.write(s.slot, s.pos, s.vel, Vector3(0.0, s.w.style, s.w.head * (1.0 if armed else 0.45)), Vector3.FORWARD * 0.01, s.w.linear, Color(clock, 0.1, s.born, 0.0))
	if armed and clock >= s.pulse_at: # little arcs feel around for something to jump to
		s.pulse_at = clock + 0.16
		_rng.seed = s.uid + _tick
		var o := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()
		fx.bolt(s.pos + o * 1.6, s.pos + o.rotated(Vector3.UP, 1.4) * _rng.randf_range(2.5, 5.5), 0.03, 0.14, s.w.color, 0.5)
	if not s.mine:
		if clock > s.ends + 1.0: _end(s)
		return
	if armed:
		for t in targets:
			if t.faction != s.faction and t.pos.distance_to(s.pos) - t.radius < s.w.radius * 0.36:
				net.finish_shot(s.uid, s.pos, End.HIT)
				return
	if clock >= s.ends:
		net.finish_shot(s.uid, s.pos, End.HIT)


## Owner only: works out where the lightning goes, bills it, and tells everyone what it looked like.
func _discharge(s: Shot, at: Vector3) -> void:
	var path := PackedVector3Array([at])
	var left: Array[Target] = targets.filter(func(t: Target) -> bool: return t.faction != s.faction)
	var from := at
	var share := 1.0
	var reach := s.w.radius
	while path.size() < 7:
		var best: Target = null
		var best_d := reach
		for t in left:
			var d := t.pos.distance_to(from) - t.radius * 0.5
			if d < best_d: best_d = d; best = t
		if best == null:
			break
		left.erase(best)
		charge(best.id, s, s.dmg * share, best.pos, from.direction_to(best.pos))
		net.shove(best.id, at.direction_to(best.pos) * 14.0 * share)
		from = best.pos
		path.append(from)
		share *= 0.72
		reach = s.w.radius * 0.65
	net.show_chain(path)


func show_chain(path: PackedVector3Array, w: Weapon) -> void:
	var at := path[0]
	fx.blast(at, 13.0, Vector3.ZERO, w.color, false)
	fx.shell(at, 4.0, w.radius * 0.5, 0.6, 1, w.color, 1.3)
	fx.glow(CombatFx.Glow.ARC, at, 6.0, w.radius * 0.6, 0.6, w.color, 1.3, Vector3.ZERO, Vector3.UP)
	fx.sound(&"explosion", at, 5.0, 0.8, 0.05)
	fx.chain(path, w.color)
	for i in 6:
		_rng.seed = _tick + i
		fx.bolt(at, at + Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized() * w.radius * _rng.randf_range(0.2, 0.4), 0.3, 0.4, w.color)


# ------------------------------------------------------------------ questions
func tracking(entity_id: int) -> int:
	var n := 0
	for s in live:
		if s.target == entity_id and s.w.missile and s.live: n += 1
	return n


func incoming(entity_id: int, within: float) -> Array:
	var out := []
	var e := Entities.get_entity(entity_id)
	if e == null:
		return out
	for s in live:
		if s.target == entity_id and s.w.missile and s.live:
			var d := s.pos.distance_to(e.global_position)
			if d <= within:
				out.append({pos = s.pos, distance = d, eta = d / maxf(s.speed, 1.0), weapon = s.w.id, uid = s.uid})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distance < b.distance)
	return out
