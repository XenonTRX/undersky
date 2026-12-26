class_name ShipCameraRig
## PLACEHOLDER: owned by the flight work.

static func _goal(s: Ship) -> Transform3D:
	var t := s.get_global_transform_interpolated() if s.is_inside_tree() else s.global_transform
	var l: float = s.stats.length
	return t * Transform3D(Basis.IDENTITY, Vector3(0, l * 0.35, l * 1.45))


static func snap(cam: ChaseCamera, s: Ship) -> void:
	cam.global_transform = _goal(s)


static func update(cam: ChaseCamera, s: Ship, delta: float) -> void:
	var g := _goal(s)
	cam.global_basis = cam.global_basis.orthonormalized().slerp(g.basis.orthonormalized(), 1.0 - exp(-7.0 * delta))
	cam.global_position = g.origin
