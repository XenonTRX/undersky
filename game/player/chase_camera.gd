class_name ChaseCamera
extends Camera3D
## Follows whatever vehicle the player is in. Framing lives in the two rigs so flight and driving feel
## can evolve separately: ShipCameraRig and CarCameraRig, each with update(cam, subject, delta) and snap(cam, subject).

var subject: Node3D
var trauma := 0.0 ## 0..1, decays; rigs turn it into shake


func _ready() -> void:
	top_level = true
	far = 30000.0
	near = 0.15
	fov = Settings.get_v(&"fov")
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func follow(e: Node3D) -> void:
	subject = e
	if e is Car: CarCameraRig.snap(self, e)
	elif e is Ship: ShipCameraRig.snap(self, e)


func shake(amount: float) -> void:
	trauma = minf(trauma + amount * float(Settings.get_v(&"shake")), 1.0)


func _process(delta: float) -> void:
	trauma = maxf(trauma - delta * 1.4, 0.0)
	if subject == null or not is_instance_valid(subject):
		return
	if subject is Car: CarCameraRig.update(self, subject, delta)
	elif subject is Ship: ShipCameraRig.update(self, subject, delta)
