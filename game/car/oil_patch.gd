class_name OilPatch
extends Node3D
## A slick on the road. Lives the same length of time on every peer; each peer greases the cars it simulates.

const LIFE := 14.0
const RADIUS := 4.4
const GRACE := 0.7                  ## s before the car that dropped it can slip on it
var owner_id := 0
var _age := 0.0
var _mat: ShaderMaterial
var _seen := {}


static func drop(c: Car, pos: Vector3) -> void:
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 2.0, pos + Vector3.DOWN * 6.0, Tuning.LAYER_WORLD)
	var hit := c.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var o := OilPatch.new()
	o.owner_id = c.entity_id
	c.get_parent().add_child(o)
	var n: Vector3 = hit.normal
	var side := c.global_basis.x.slide(n).normalized()
	o.global_transform = Transform3D(Basis(side, n, side.cross(n)), hit.position + n * 0.035)
	o.reset_physics_interpolation()


func _ready() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2.ONE * RADIUS * 2.4
	mi.mesh = pm
	_mat = ShaderMaterial.new(); _mat.shader = preload("res://game/car/oil.gdshader")
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _physics_process(delta: float) -> void:
	_age += delta
	_mat.set_shader_parameter(&"grow", smoothstep(0.0, 0.35, _age) * smoothstep(LIFE, LIFE - 2.0, _age))
	if _age > LIFE:
		queue_free()
		return
	for c: Car in get_tree().get_nodes_in_group(&"cars"):
		if c.global_position.distance_squared_to(global_position) > RADIUS * RADIUS or (c.entity_id == owner_id and _age < GRACE):
			continue
		if not c.is_multiplayer_authority() or c.grounded == 0:
			continue
		c.oiled_until = Car.now() + (0.55 if c.owner_peer != 0 else 1.5)
		if not _seen.has(c.entity_id) and c.speed() > 7.0:
			_seen[c.entity_id] = true
			var spin := signf(c.angular_velocity.y + c.input.steer * -0.2 + 0.01)
			c.angular_velocity += Vector3.UP * spin * (0.8 if c.owner_peer != 0 else 3.2)
			if c.owner_peer == 0:
				c._rattle = 1.0
