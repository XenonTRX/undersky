class_name CreatureBody
extends Node3D
## One species' brain and looks. think() runs on the authority only, pose() on every peer.

var creature: Creature
var linger := 2.0 ## s between dying and leaving the world


func think(_delta: float) -> void: pass
func pose(_delta: float) -> void: pass
func net_write() -> Variant: return 0
func net_read(_s: Variant) -> void: pass
func on_event(_event_name: StringName, _args: Array) -> void: pass
func die() -> void: visible = false


## Returns the damage actually taken.
func hit(info: Dictionary) -> float: return float(info.amount)


func sphere(radius: float) -> CollisionShape3D:
	var s := SphereShape3D.new()
	s.radius = radius
	var cs := CollisionShape3D.new()
	cs.shape = s
	creature.add_child.call_deferred(cs) # we are called from _ready, while the creature is still busy adding us
	return cs


## Small things are not walls: ships fly through them, shots still hit them. Call often; new ships keep turning up.
func yield_to_ships() -> void:
	for s: Node3D in Entities.all_of(&"ship"):
		creature.add_collision_exception_with(s)


## Crewed ships in the air within reach, nearest first: Array of [Ship, distance].
static func prey(from: Vector3, reach: float) -> Array:
	var out: Array = []
	for s: Node3D in Entities.all_of(&"ship"):
		if s.owner_peer > 0 and s.state != Ship.State.DEAD and s.state != Ship.State.LANDED:
			var d := s.global_position.distance_to(from)
			if d < reach:
				out.append([s, d])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	return out
