class_name HudEye
extends RefCounted
## The camera as the HUD sees it this frame: world points to canvas points, on or off the edge.

var xf := Transform3D.IDENTITY
var inv := Transform3D.IDENTITY
var size := Vector2(1600, 900)
var centre := Vector2(800, 450)
var focal := 600.0


func look(cam: Camera3D, canvas: Vector2) -> void:
	set_view(cam.global_transform, cam.fov, canvas)


func set_view(view: Transform3D, fov: float, canvas: Vector2) -> void:
	xf = view
	inv = view.affine_inverse()
	size = canvas
	centre = canvas * 0.5
	focal = canvas.y * 0.5 / tan(deg_to_rad(fov) * 0.5)


func ahead(pos: Vector3) -> bool: return (inv * pos).z < -0.2


## Only meaningful for points ahead of the camera.
func at(pos: Vector3) -> Vector2:
	var p := inv * pos
	return centre + Vector2(p.x, -p.y) * (focal / maxf(-p.z, 0.2))


func on_screen(pos: Vector3, margin: float = 24.0) -> bool:
	return ahead(pos) and Rect2(Vector2.ZERO, size).grow(-margin).has_point(at(pos))


## Unit direction on screen in which to turn to face pos.
func bearing(pos: Vector3) -> Vector2:
	var p := inv * pos
	var d := Vector2(p.x, -p.y)
	return Vector2.DOWN if d.length_squared() < 0.0001 else d.normalized()


## Where an off-screen pointer for pos goes: on an oval round the centre that stays clear of the panels.
func rim(pos: Vector3, grow: float = 0.0) -> Vector2:
	var d := bearing(pos)
	return centre + d * Vector2(size.y * 0.49 + grow, size.y * 0.335 + grow)


## Angle between the view axis and pos, radians.
func off_axis(pos: Vector3) -> float:
	return (-xf.basis.z).angle_to(pos - xf.origin)
