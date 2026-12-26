class_name ShipWeapons
extends RefCounted
## Trigger discipline for one ship: per-hardpoint refire, energy, ammo, gimbal limits and convergence.
## Runs on the authority only; Combat.fire() shows the shot to everyone.

const MISSILE_GAP := 0.28 ## s between hardpoints so a full rack ripples instead of leaving as one lump

var ship: Ship
var guns: Array = []      ## {id, next, refire, cost, cos_arc, at:Transform3D}
var racks: Array = []     ## {id, next, refire, at:Transform3D}
var _firing := false
var _rack_next := 0.0


func _init(s: Ship) -> void:
	ship = s
	var gun_at := ship.fx.hardpoints("gun_", ship.build.get("guns", []).size())
	var k := 0
	for id: StringName in ship.build.get("guns", []):
		if Db.GUNS.has(id):
			var d: Dictionary = Db.GUNS[id]
			guns.append({id = id, next = 0.0, refire = float(d.refire), cost = float(d.energy), cos_arc = cos(deg_to_rad(d.get("arc", ShipFlight.GIMBAL))), at = gun_at[k]})
		k += 1
	var rack_at := ship.fx.hardpoints("missile_", ship.build.get("missiles", []).size())
	k = 0
	for id: StringName in ship.build.get("missiles", []):
		if Db.MISSILES.has(id):
			racks.append({id = id, slot = k, next = 0.0, refire = float(Db.MISSILES[id].refire), at = rack_at[k]})
		k += 1


func released() -> void:
	_firing = false


func tick(t: float, blocked: bool) -> void:
	if blocked:
		_firing = false
		return
	var i := ship.input
	var xf := ship.global_transform * ship.fx.transform # the model banks more than the body; fire from what you see
	var fwd := -ship.global_basis.z
	if i.fire:
		if not _firing: # stagger the hardpoints so the guns hammer in turn
			for k in guns.size():
				guns[k].next = maxf(guns[k].next, t + float(guns[k].refire) * k / guns.size())
		for g: Dictionary in guns:
			if t < g.next or ship.energy < g.cost:
				continue
			ship.energy -= g.cost
			g.next = maxf(g.next, t - 0.02) + g.refire # keep the remainder, or 60 Hz rounds every gun down
			var muzzle: Vector3 = xf * g.at.origin
			Combat.fire(ship, g.id, muzzle, aim(muzzle, i.aim_point, fwd, g.cos_arc), i.target_id)
	_firing = i.fire
	if i.missile and t >= _rack_next:
		for r: Dictionary in racks:
			if t < r.next or ship.ammo[r.slot] <= 0:
				continue
			ship.ammo[r.slot] -= 1
			r.next = t + r.refire
			_rack_next = t + MISSILE_GAP
			var muzzle: Vector3 = xf * r.at.origin
			Combat.fire(ship, r.id, muzzle, aim(muzzle, i.aim_point, fwd, 0.94), i.target_id)
			break


## Direction from a muzzle to the aim point, held to the cone the mount can reach.
static func aim(muzzle: Vector3, point: Vector3, fwd: Vector3, cos_arc: float) -> Vector3:
	var d := point - muzzle
	if d.length_squared() < 400.0: # nothing sensible to converge on
		return fwd
	d = d.normalized()
	var along := d.dot(fwd)
	if along >= cos_arc:
		return d
	var side := d - fwd * along
	if side.length_squared() < 0.000001:
		return fwd
	return fwd * cos_arc + side.normalized() * sqrt(1.0 - cos_arc * cos_arc)
