class_name CarGadgets
## What each Db.GADGETS entry does. args() runs once on the owner, fire() on every peer: each peer applies the
## result only to cars it simulates, so nobody has to trust anybody else's picture of the scene.

const EMP_RADIUS := 28.0
const EMP_TIME := 4.5
const RAM_RANGE := 15.0
const RAM_CONE := 0.72              ## cosine of the half angle
const RAM_PUNCH := 19.0             ## m/s given to a car of the same mass
const RAM_DAMAGE := 45.0
const JAM_TIME := 12.0


static func args(c: Car, id: StringName) -> Array:
	return [id, c.global_position, -c.global_basis.z]


static func fire(c: Car, a: Array) -> void:
	var id: StringName = a[0]
	var pos: Vector3 = a[1]
	var dir: Vector3 = a[2]
	Sfx.play_at(id, pos + Vector3.UP, 4.0)
	match id:
		&"emp": _emp(c, pos)
		&"oil": OilPatch.drop(c, pos - dir * 3.6)
		&"ram": _ram(c, pos, dir)
		&"jammer":
			c.jammer_until = Car.now() + JAM_TIME
			Shockwave.burst(c, pos + Vector3.UP * 1.4, 9.0, Color("7dffb0"), 0.8)


static func _emp(c: Car, pos: Vector3) -> void:
	Shockwave.burst(c, pos + Vector3.UP * 0.6, EMP_RADIUS, Color("6fd0ff"), 0.55)
	for o: Car in c.get_tree().get_nodes_in_group(&"cars"):
		if o != c and Tuning.hostile(c.faction, o.faction, Heat.level) and o.global_position.distance_to(pos) < EMP_RADIUS:
			o.disabled_until = Car.now() + EMP_TIME


static func _ram(c: Car, pos: Vector3, dir: Vector3) -> void:
	Shockwave.cone(c, pos + Vector3.UP * 0.7 + dir * 2.0, dir, RAM_RANGE, Color("ffb45a"))
	if c.fx: c.fx.kick(0.5)
	for o: Car in c.get_tree().get_nodes_in_group(&"cars"):
		if o == c or o.faction == c.faction:
			continue
		var to := o.global_position - pos
		var d := to.length()
		if d > RAM_RANGE or (d > 3.0 and to.normalized().dot(dir) < RAM_CONE):
			continue
		var push := RAM_PUNCH * clampf(sqrt(1300.0 / o.mass), 0.45, 1.25) * lerpf(1.0, 0.55, d / RAM_RANGE)
		var way := (dir * 0.75 + to.normalized() * 0.25).normalized()
		var side := c.global_basis.x * signf(to.dot(c.global_basis.x) + 0.01)
		# Aim off-centre so targets spin instead of just sliding away.
		o._apply_shove(way * push + Vector3.UP * 4.2, o.global_position - side * 1.1)
		if c.is_multiplayer_authority():
			Entities.damage(o.entity_id, {amount = RAM_DAMAGE, source = c.entity_id, pos = o.global_position, type = &"ram", dir = way})
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new(); ball.radius = RAM_RANGE * 0.45
	q.shape = ball; q.transform = Transform3D(Basis.IDENTITY, pos + dir * RAM_RANGE * 0.5); q.collision_mask = Tuning.LAYER_PROPS
	for h: Dictionary in c.get_world_3d().direct_space_state.intersect_shape(q, 24):
		var b := h.collider as RigidBody3D
		if b and not b.freeze:
			b.apply_central_impulse((dir * RAM_PUNCH + Vector3.UP * 5.0) * b.mass)
