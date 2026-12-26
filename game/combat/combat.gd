extends Node
## Weapons fire. The shooter's authority calls fire(); every peer shows it; only the shooter's authority
## tests hits and calls Entities.damage(). PLACEHOLDER hitscan body, the signatures are the contract.

## hardpoint is the muzzle in world space. target_id is used by homing weapons (0 = none).
func fire(shooter: Node3D, weapon_id: StringName, muzzle: Vector3, dir: Vector3, target_id: int = 0) -> void:
	_rpc_fire.rpc(shooter.entity_id, weapon_id, muzzle, dir, shooter.velocity(), target_id, randi())


@rpc("any_peer", "unreliable", "call_local", 2)
func _rpc_fire(shooter_id: int, weapon_id: StringName, muzzle: Vector3, dir: Vector3, _inherit: Vector3, _target_id: int, _seed_value: int) -> void:
	var shooter := Entities.get_entity(shooter_id)
	if shooter == null or shooter.get_multiplayer_authority() != Net.my_id():
		return
	var w: Dictionary = Db.GUNS.get(weapon_id, Db.MISSILES.get(weapon_id, {}))
	var q := PhysicsRayQueryParameters3D.create(muzzle, muzzle + dir * 1000.0, Tuning.LAYER_WORLD | Tuning.LAYER_SHIPS | Tuning.LAYER_CARS, [shooter.get_rid()])
	var hit := shooter.get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.collider.get("entity_id"):
		Entities.damage(hit.collider.entity_id, {amount = w.get("dmg", 10.0), source = shooter_id, pos = hit.position, type = weapon_id, dir = dir})


## Area effect centred on pos: damages and shoves entities. Call on ONE peer only.
func explode(pos: Vector3, radius: float, amount: float, source_id: int, type: StringName = &"blast") -> void:
	for e: Node3D in Entities.by_id.values():
		if is_instance_valid(e) and e.entity_id != source_id:
			var d := e.global_position.distance_to(pos)
			if d < radius:
				Entities.damage(e.entity_id, {amount = amount * (1.0 - d / radius), source = source_id, pos = pos, type = type, dir = pos.direction_to(e.global_position)})
	fx.rpc(&"explosion", pos, radius)


## Cosmetic effect on every peer: explosion | spark | shield_hit | emp | smoke ...
@rpc("any_peer", "unreliable", "call_local", 2)
func fx(_effect: StringName, _pos: Vector3, _scale: float = 1.0) -> void:
	pass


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
