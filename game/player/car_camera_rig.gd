class_name CarCameraRig
## PLACEHOLDER: owned by the driving work.

static func _goal(c: Car) -> Transform3D:
	var t := c.get_global_transform_interpolated() if c.is_inside_tree() else c.global_transform
	var f := -t.basis.z
	var pos := t.origin - Vector3(f.x, 0, f.z).normalized() * 6.8 + Vector3.UP * 2.6
	return Transform3D(Basis.looking_at(t.origin + Vector3.UP * 1.1 - pos), pos)


static func snap(cam: ChaseCamera, c: Car) -> void:
	cam.global_transform = _goal(c)


static func update(cam: ChaseCamera, c: Car, delta: float) -> void:
	var g := _goal(c)
	cam.global_basis = cam.global_basis.orthonormalized().slerp(g.basis.orthonormalized(), 1.0 - exp(-7.0 * delta))
	cam.global_position = cam.global_position.lerp(g.origin, 1.0 - exp(-12.0 * delta))
