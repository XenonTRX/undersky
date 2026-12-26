extends Node
## Weapons fire. The shooter's authority calls fire(); every peer simulates and shows the shot; only the shooter's
## authority charges for hits (Entities.damage), and only a missile's owner decides where it goes off.
##
## What targets receive (take_damage info):
##   {amount, source, pos, type, dir, shield_mult, hull_mult}
##   amount is before multipliers. shield_mult/hull_mult say how the weapon treats each layer (missing = 1): use
##   Combat.split_damage(info, shield) -> Vector2(shield lost, hull lost). type is the weapon id; &"disruptor"
##   additionally knocks a ship out of cruise. Shoves are applied here, straight to the body's velocity.
## Friendly fire: nobody can hurt their own faction, so crew cannot hurt crew. Shots pass through friends.
##
## Pieces: ShotSim moves shots and finds hits, CombatFx shows things, FxPool draws them.

var sim: ShotSim
var effects: CombatFx
var _count := 0


func _ready() -> void:
	effects = CombatFx.new()
	effects.name = "Fx"
	add_child(effects)
	sim = ShotSim.new(effects, self)
	Events.entity_destroyed.connect(_on_destroyed)
	Events.entity_despawned.connect(func(id: int) -> void: sim.forget(id))


func _physics_process(delta: float) -> void:
	if Entities.by_id.is_empty() and not sim.live.is_empty(): # the session ended mid-fight
		sim.clear(); effects.clear()
	sim.tick(delta)
	effects.tick(sim.clock)
	if sim.live.is_empty() and sim.clock > 60.0 and effects.idle():
		effects.clear()
		_rewind()


## Shaders keep time in 32-bit floats; starting over whenever the sky is quiet keeps them sharp all evening.
func _rewind() -> void:
	sim.rebase()
	effects.clock = 0.0
	effects._last_put = 0.0


# ------------------------------------------------------------------ firing
## muzzle and dir are in world space; the shot inherits the shooter's velocity. target_id is used by homing
## weapons (0 = none; relic orbs then pick whatever hostile is nearest the nose).
func fire(shooter: Node3D, weapon_id: StringName, muzzle: Vector3, dir: Vector3, target_id: int = 0) -> void:
	var w: ShotSim.Weapon = sim.weapons.get(weapon_id)
	if w == null or dir.length_squared() < 0.0001:
		return
	if w.turn > 0.0:
		target_id = _worth_chasing(shooter, w, muzzle, dir.normalized(), target_id)
	var uid := (Net.my_id() << 20) | (_count & 0xfffff)
	_count += w.count
	if w.missile or w.mode == ShotSim.Mode.SEED:
		_rpc_launch.rpc(shooter.entity_id, weapon_id, muzzle, dir, shooter.velocity(), target_id, uid)
	else:
		_rpc_fire.rpc(shooter.entity_id, weapon_id, muzzle, dir, shooter.velocity(), target_id, uid)


func _worth_chasing(shooter: Node3D, w: ShotSim.Weapon, muzzle: Vector3, dir: Vector3, target_id: int) -> int:
	var t := Entities.get_entity(target_id)
	if t and t.get(&"faction") != shooter.get(&"faction"):
		return target_id
	if w.missile:
		return 0
	var best := 0
	var score := 0.94 # about 20 degrees off the nose
	for e: Variant in Entities.by_id.values():
		if is_instance_valid(e) and e != shooter and e.has_method(&"take_damage") and Tuning.hostile(shooter.faction, e.get(&"faction"), Heat.level):
			var rel: Vector3 = e.global_position - muzzle
			var c := rel.normalized().dot(dir)
			if c > score and rel.length() < w.reach:
				score = c; best = e.entity_id
	return best


@rpc("any_peer", "unreliable", "call_local", 2)
func _rpc_fire(shooter_id: int, weapon_id: StringName, muzzle: Vector3, dir: Vector3, inherit: Vector3, target_id: int, uid: int) -> void:
	_spawn(shooter_id, weapon_id, muzzle, dir, inherit, target_id, uid)


## Missiles are few and matter, so they must arrive.
@rpc("any_peer", "reliable", "call_local", 2)
func _rpc_launch(shooter_id: int, weapon_id: StringName, muzzle: Vector3, dir: Vector3, inherit: Vector3, target_id: int, uid: int) -> void:
	_spawn(shooter_id, weapon_id, muzzle, dir, inherit, target_id, uid)


func _spawn(shooter_id: int, weapon_id: StringName, muzzle: Vector3, dir: Vector3, inherit: Vector3, target_id: int, uid: int) -> void:
	var shooter := Entities.get_entity(shooter_id)
	var w: ShotSim.Weapon = sim.weapons.get(weapon_id)
	if shooter and w:
		sim.spawn(w, shooter, muzzle, dir, inherit, target_id, uid)


# ------------------------------------------------------------------ what a missile's owner tells everyone
func finish_shot(uid: int, at: Vector3, why: int) -> void: _rpc_finish.rpc(uid, at, why)
func decoy_shot(uid: int, at: Vector3) -> void: _rpc_decoy.rpc(uid, at)
func open_well(uid: int, at: Vector3) -> void: _rpc_well.rpc(uid, at)
func show_chain(path: PackedVector3Array) -> void: _rpc_chain.rpc(path)


@rpc("any_peer", "reliable", "call_local", 2)
func _rpc_finish(uid: int, at: Vector3, why: int) -> void: sim.finish(uid, at, why)

@rpc("any_peer", "reliable", "call_local", 2)
func _rpc_decoy(uid: int, at: Vector3) -> void: sim.decoy(uid, at)

@rpc("any_peer", "reliable", "call_local", 2)
func _rpc_well(uid: int, at: Vector3) -> void: sim.become_well(uid, at)

@rpc("any_peer", "reliable", "call_local", 2)
func _rpc_chain(path: PackedVector3Array) -> void:
	if not path.is_empty(): sim.show_chain(path, sim.weapons[&"stormseed"])


# ------------------------------------------------------------------ blasts and shoves
## Area effect centred on pos: damages and shoves entities, full strength at the centre fading to nothing at
## radius. Distance is to the hull, not the middle. The source and its faction are spared. Call on ONE peer only.
func explode(pos: Vector3, radius: float, amount: float, source_id: int, type: StringName = &"blast") -> void:
	var src := Entities.get_entity(source_id)
	var friends: Variant = src.get(&"faction") if src else null
	for id: int in Entities.by_id.keys():
		var t := sim.record_of(id)
		if t == null or t.faction == -1 or id == source_id or (friends != null and t.node.get(&"faction") == friends):
			continue
		var d := t.distance_to(pos)
		if d < radius:
			var k := 1.0 - d / radius
			var away := pos.direction_to(t.now * t.bounds.get_center())
			Entities.damage(id, {amount = amount * k, source = source_id, pos = pos, type = type, dir = away})
			shove(id, away * minf(amount * 0.08, 30.0) * k)
	fx.rpc(&"explosion", pos, maxf(radius, 3.1))


## Changes a body's velocity on whichever peer simulates it.
func shove(entity_id: int, dv: Vector3) -> void:
	var e := Entities.get_entity(entity_id)
	if e == null or dv.length_squared() < 0.25:
		return
	if e.get_multiplayer_authority() == Net.my_id(): _rpc_shove(entity_id, dv)
	else: _rpc_shove.rpc_id(e.get_multiplayer_authority(), entity_id, dv)


@rpc("any_peer", "reliable", "call_remote", 2)
func _rpc_shove(entity_id: int, dv: Vector3) -> void:
	var b := Entities.get_entity(entity_id) as RigidBody3D
	if b and b.is_multiplayer_authority() and not b.freeze:
		var heavy := 1.0
		if b is Ship: heavy = clampf(14.0 / float(b.stats.length), 0.12, 1.2) # freighters barely notice
		b.linear_velocity += dv * heavy


## How a hit is shared out: x comes off the shield, y off the hull (or armor: pass shield 0).
static func split_damage(info: Dictionary, shield: float) -> Vector2:
	var amount: float = info.amount
	var sm := maxf(float(info.get("shield_mult", 1.0)), 0.01)
	var absorbed := minf(maxf(shield, 0.0), amount * sm)
	return Vector2(absorbed, (amount - absorbed / sm) * float(info.get("hull_mult", 1.0)))


# ------------------------------------------------------------------ effects
## Cosmetic effect and its sound, here only, or everywhere with Combat.fx.rpc(...).
##   explosion, big_explosion, emp: scale is the radius in metres; up to 3 it multiplies a default (8, 34, 16 m)
##   spark, shield_hit, hull_hit, smoke, water, pickup, warp, flare: scale multiplies a sensible size
@rpc("any_peer", "unreliable", "call_local", 2)
func fx(effect: StringName, pos: Vector3, scale: float = 1.0) -> void:
	effects.play(effect, pos, scale)


func _on_destroyed(id: int, _killer: int) -> void:
	var e := Entities.get_entity(id)
	if e == null:
		return
	var v: Vector3 = e.velocity() if e.has_method(&"velocity") else Vector3.ZERO
	var at := e.global_position
	var b := e.global_basis.orthonormalized()
	var build: Variant = e.get(&"build")
	var paint: Color = build.get("paint", Color(0.5, 0.5, 0.56)) if build is Dictionary else Color(0.5, 0.5, 0.56)
	if e is Ship:
		var l: float = e.stats.length
		var size := Vector3(l * 0.7, l * 0.22, l)
		if l > 40.0:
			effects.big_explosion(at, l * 0.42, b.z * l, v)
			effects.wreck(at, b, size, v, paint, 42)
		else:
			effects.blast(at, l * 0.95, v)
			effects.sound(&"ship_explode", at, 5.0, clampf(1.25 - l * 0.02, 0.7, 1.2), 0.02)
			effects.wreck(at, b, size, v, paint, 16)
	elif e is Car:
		var ground := -1e5
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 12.0, Tuning.LAYER_WORLD)
		var hit := (e as Car).get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty(): ground = hit.position.y
		effects.blast(at + Vector3.UP * 0.8, 5.5, v * 0.4, CombatFx.WARM, false)
		effects.sound(&"car_explode", at, 4.0, 1.0, 0.02)
		effects.wreck(at + Vector3.UP * 0.5, b, Vector3(1.9, 1.2, 4.3), v * 0.6, paint, 14, ground)


# ------------------------------------------------------------------ warnings for cockpits
## How many live missiles are chasing this entity right now (decoyed ones no longer count).
func missiles_tracking(entity_id: int) -> int: return sim.tracking(entity_id)


## Those missiles, nearest first: [{pos, distance, eta, weapon, uid}]. For the HUD's warning and threat arrows.
func incoming(entity_id: int, distance: float = INF) -> Array: return sim.incoming(entity_id, distance)


## Where to aim so a shot of this speed meets a moving target.
static func lead(from: Vector3, from_vel: Vector3, target_pos: Vector3, target_vel: Vector3, shot_speed: float) -> Vector3:
	var rel := target_pos - from
	var v := target_vel - from_vel
	var a := v.length_squared() - shot_speed * shot_speed
	var b := 2.0 * rel.dot(v)
	var c := rel.length_squared()
	var t := -1.0
	if absf(a) < 0.001:
		t = -c / b if absf(b) > 0.001 else 0.0
	else:
		var disc := b * b - 4.0 * a * c
		if disc >= 0.0:
			var s := sqrt(disc)
			var t1 := (-b - s) / (2.0 * a); var t2 := (-b + s) / (2.0 * a)
			t = minf(t1, t2) if minf(t1, t2) > 0.0 else maxf(t1, t2)
	return target_pos + v * maxf(t, 0.0)
